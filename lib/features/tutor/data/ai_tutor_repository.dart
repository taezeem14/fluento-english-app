import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:fluento/core/config/feature_flags.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/errors/result.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/features/tutor/domain/mistake_diff_engine.dart';
import 'package:fluento/features/tutor/domain/roleplay_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Callback returning `true` when device network connectivity is available.
typedef TutorConnectivityChecker = Future<bool> Function();

/// Active AI tutor execution tier.
enum TutorTier {
  tier1Offline,
  tier2ByokGemini,
  tier2ByokGroq,
  tier3OnDeviceScaffold,
}

/// Supported Bring-Your-Own-Key (BYOK) cloud LLM providers.
enum TutorProviderKind { gemini, groq }

/// A single lightweight conversation turn passed as context to Tier 2 BYOK.
final class TutorChatTurn extends Equatable {
  const TutorChatTurn({required this.isUser, required this.text});

  final bool isUser;
  final String text;

  @override
  List<Object?> get props => <Object?>[isUser, text];
}

/// Hardware-backed secure storage contract for BYOK API keys.
///
/// Keys must NEVER be written to SQLite (`AppSettings`), backups, or logs.
abstract interface class SecureKeyStorage {
  /// Reads the stored API key for [provider], or `null` if unset.
  Future<String?> readKey(TutorProviderKind provider);

  /// Saves [apiKey] securely on-device for [provider].
  Future<void> writeKey(TutorProviderKind provider, String apiKey);

  /// Deletes the stored API key for [provider].
  Future<void> deleteKey(TutorProviderKind provider);

  /// Returns `true` when a non-empty key is stored for [provider].
  Future<bool> hasKey(TutorProviderKind provider);
}

/// Production [SecureKeyStorage] backed by `flutter_secure_storage`.
///
/// Gracefully handles missing-plugin or platform exceptions in headless tests
/// or unsupported desktop targets without crashing.
class FlutterSecureKeyStorage implements SecureKeyStorage {
  FlutterSecureKeyStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const String _geminiKeyName = 'fluento_byok_gemini_api_key';
  static const String _groqKeyName = 'fluento_byok_groq_api_key';

  final FlutterSecureStorage _storage;

  static String _storageKeyFor(TutorProviderKind provider) {
    switch (provider) {
      case TutorProviderKind.gemini:
        return _geminiKeyName;
      case TutorProviderKind.groq:
        return _groqKeyName;
    }
  }

  @override
  Future<String?> readKey(TutorProviderKind provider) async {
    try {
      final raw = await _storage.read(key: _storageKeyFor(provider));
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> writeKey(TutorProviderKind provider, String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await deleteKey(provider);
      return;
    }
    try {
      await _storage.write(key: _storageKeyFor(provider), value: trimmed);
    } on MissingPluginException {
      // Ignore in headless test environments lacking secure storage plugin.
    } on PlatformException {
      // Ignore if platform keystore is unavailable.
    }
  }

  @override
  Future<void> deleteKey(TutorProviderKind provider) async {
    try {
      await _storage.delete(key: _storageKeyFor(provider));
    } on MissingPluginException {
      // Ignore in headless test environments lacking secure storage plugin.
    } on PlatformException {
      // Ignore if platform keystore is unavailable.
    }
  }

  @override
  Future<bool> hasKey(TutorProviderKind provider) async {
    final key = await readKey(provider);
    return key != null && key.isNotEmpty;
  }
}

/// In-memory [SecureKeyStorage] used in unit and widget tests.
class InMemoryKeyStorage implements SecureKeyStorage {
  InMemoryKeyStorage({Map<TutorProviderKind, String>? initialKeys}) {
    if (initialKeys != null) {
      for (final entry in initialKeys.entries) {
        final trimmed = entry.value.trim();
        if (trimmed.isNotEmpty) {
          _keys[entry.key] = trimmed;
        }
      }
    }
  }

  final Map<TutorProviderKind, String> _keys = <TutorProviderKind, String>{};

  @override
  Future<String?> readKey(TutorProviderKind provider) async {
    final value = _keys[provider]?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  @override
  Future<void> writeKey(TutorProviderKind provider, String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      _keys.remove(provider);
      return;
    }
    _keys[provider] = trimmed;
  }

  @override
  Future<void> deleteKey(TutorProviderKind provider) async {
    _keys.remove(provider);
  }

  @override
  Future<bool> hasKey(TutorProviderKind provider) async {
    final value = await readKey(provider);
    return value != null && value.isNotEmpty;
  }
}

/// Stretch-goal Tier 3 on-device local LLM adapter scaffold.
///
/// Guarded behind [FeatureFlags.aiTutorTier3OnDeviceLlm] so native GGUF /
/// MediaPipe runtime binaries are never bundled by default. Implementations can
/// be injected via [onDeviceLlmAdapterProvider] in future builds.
abstract interface class OnDeviceLlmAdapter {
  /// Returns `true` when an on-device model is downloaded and ready.
  Future<bool> isAvailable();

  /// Generates a concise English-coaching response completely on-device.
  Future<String?> generateReply({
    required String prompt,
    required String nativeLang,
    String? contextSummary,
  });
}

/// Default Tier 3 scaffold implementation returning unavailable (`false`).
class NoopOnDeviceLlmAdapter implements OnDeviceLlmAdapter {
  const NoopOnDeviceLlmAdapter();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<String?> generateReply({
    required String prompt,
    required String nativeLang,
    String? contextSummary,
  }) async => null;
}

/// Structured reply returned by [AiTutorRepository].
final class AiTutorReply extends Equatable {
  const AiTutorReply({
    required this.textEn,
    required this.textUr,
    required this.tierUsed,
    this.correction,
    this.fellBackToOffline = false,
    this.fallbackReason,
  });

  /// Primary coaching reply in English.
  final String textEn;

  /// Accompanying Urdu (Nastaliq) translation or coaching note.
  final String textUr;

  /// Optional offline mistake diff analysis attached to this reply.
  final MistakeDiffResult? correction;

  /// Actual tier that produced this reply.
  final TutorTier tierUsed;

  /// `true` when a Tier 2/3 request seamlessly fell back to Tier 1 offline.
  final bool fellBackToOffline;

  /// Human-friendly explanation when [fellBackToOffline] is `true`.
  final String? fallbackReason;

  @override
  List<Object?> get props => <Object?>[
    textEn,
    textUr,
    correction,
    tierUsed,
    fellBackToOffline,
    fallbackReason,
  ];
}

/// Coordinates Tier 1 offline guidebook/diff coaching, Tier 2 BYOK Gemini/Groq
/// HTTPS tutoring with rate limiting and retry/fallback, and the Tier 3
/// on-device LLM scaffold.
class AiTutorRepository {
  AiTutorRepository({
    required ContentDao contentDao,
    required SecureKeyStorage keyStorage,
    http.Client? httpClient,
    TutorConnectivityChecker? connectivityChecker,
    OnDeviceLlmAdapter onDeviceLlmAdapter = const NoopOnDeviceLlmAdapter(),
    FeatureFlags featureFlags = const FeatureFlags(),
    AppLogger? logger,
    DateTime Function()? clock,
    Future<void> Function(Duration)? delay,
    Duration minCooldown = defaultMinCooldown,
    int maxRequestsPerMinute = defaultMaxRequestsPerMinute,
    Duration requestTimeout = defaultRequestTimeout,
    Duration initialBackoff = defaultInitialBackoff,
    int maxRetries = defaultMaxRetries,
  }) : _contentDao = contentDao,
       _keyStorage = keyStorage,
       _httpClient = httpClient,
       _connectivityChecker = connectivityChecker ?? _defaultConnectivityCheck,
       _onDeviceLlmAdapter = onDeviceLlmAdapter,
       _featureFlags = featureFlags,
       _logger = logger,
       _clock = clock ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed,
       _minCooldown = minCooldown,
       _maxRequestsPerMinute = maxRequestsPerMinute,
       _requestTimeout = requestTimeout,
       _initialBackoff = initialBackoff,
       _maxRetries = maxRetries;

  /// Minimum interval enforced between consecutive Tier 2 BYOK cloud requests.
  static const Duration defaultMinCooldown = Duration(milliseconds: 1500);

  /// Maximum Tier 2 cloud requests allowed within a rolling 60-second window.
  static const int defaultMaxRequestsPerMinute = 20;

  /// Timeout applied per Tier 2 HTTPS request attempt.
  static const Duration defaultRequestTimeout = Duration(seconds: 10);

  /// Base backoff duration before retrying HTTP 429 / 5xx / transient errors.
  static const Duration defaultInitialBackoff = Duration(milliseconds: 500);

  /// Maximum retry attempts after an initial failure (`2` retries = 3 tries).
  static const int defaultMaxRetries = 2;

  /// Learner-safe system instruction sent to Tier 2 BYOK providers.
  static const String learnerSafeSystemPrompt =
      'You are Bolt, a warm, patient English tutor for Urdu speakers '
      '(CEFR A1-B2). Keep replies concise, encouraging, and strictly focused '
      'on learning English grammar, vocabulary, pronunciation, and natural '
      'conversation. Include a short Urdu (Nastaliq) translation or note when '
      'helpful. Format your reply with "EN: <English coaching>" followed by '
      '"UR: <Urdu Nastaliq summary>". Politely decline off-topic or unsafe '
      'requests and steer back to English practice.';

  final ContentDao _contentDao;
  final SecureKeyStorage _keyStorage;
  final http.Client? _httpClient;
  final TutorConnectivityChecker _connectivityChecker;
  final OnDeviceLlmAdapter _onDeviceLlmAdapter;
  final FeatureFlags _featureFlags;
  final AppLogger? _logger;
  final DateTime Function() _clock;
  final Future<void> Function(Duration) _delay;
  final Duration _minCooldown;
  final int _maxRequestsPerMinute;
  final Duration _requestTimeout;
  final Duration _initialBackoff;
  final int _maxRetries;

  final Queue<DateTime> _recentRequests = Queue<DateTime>();
  DateTime? _lastRequestAt;

  static final RegExp _expectedAttemptPattern = RegExp(
    r'(?:expected|target)\s*:\s*(.+?)\s*(?:\||\n)\s*attempt\s*:\s*(.+)$',
    caseSensitive: false,
    dotAll: true,
  );

  /// Exposes [SecureKeyStorage] for UI key-management flows.
  SecureKeyStorage get keyStorage => _keyStorage;

  /// Exposes active [FeatureFlags].
  FeatureFlags get featureFlags => _featureFlags;

  /// Tier 1: 100% offline rule-based + SQLite guidebook + Mistake Diff tutor.
  Future<AiTutorReply> replyOffline({
    required String userMessage,
    String nativeLang = 'ur',
    String? currentUnitId,
  }) async {
    final trimmed = userMessage.trim();
    if (trimmed.isEmpty) {
      return const AiTutorReply(
        textEn:
            'Hi! Ask me a grammar question, tap a quick prompt, or compare an '
            'English sentence with Mistake Diff.',
        textUr:
            'سلام! مجھ سے گرامر کا کوئی سوال پوچھیں، فوری بٹن دبائیں، یا اپنے جملے کا موازنہ کریں۔',
        tierUsed: TutorTier.tier1Offline,
      );
    }

    // 1. Explicit "Expected: ... | Attempt: ..." comparison request.
    final pairMatch = _expectedAttemptPattern.firstMatch(trimmed);
    if (pairMatch != null) {
      final expected = (pairMatch.group(1) ?? '').trim();
      final attempt = (pairMatch.group(2) ?? '').trim();
      final diff = MistakeDiffEngine.analyze(
        expected: expected,
        attempt: attempt,
        nativeLang: nativeLang,
      );
      return AiTutorReply(
        textEn: diff.summaryEn,
        textUr: diff.summaryUr,
        correction: diff,
        tierUsed: TutorTier.tier1Offline,
      );
    }

    final lower = trimmed.toLowerCase();

    // 2. Common inline learner mistakes ("I is ...", "did not went", etc.).
    final autoCorrection = _detectCommonInlineMistake(
      trimmed,
      nativeLang: nativeLang,
    );
    if (autoCorrection != null) {
      return AiTutorReply(
        textEn: autoCorrection.summaryEn,
        textUr: autoCorrection.summaryUr,
        correction: autoCorrection,
        tierUsed: TutorTier.tier1Offline,
      );
    }

    // 3. Explicit "explain my mistake" prompt.
    if (lower.contains('explain my mistake') ||
        lower.contains('check my sentence') ||
        lower.contains('mistake')) {
      return const AiTutorReply(
        textEn:
            'I would love to check your sentence! Tap "Explain Mistake Diff" '
            'above, or send:\nExpected: I am a student | Attempt: I is student\n'
            'Tip: Watch out for SVO word order, missing "a/an/the", and '
            'matching "I am / he is / they are".',
        textUr:
            'میں آپ کے جملے کی جانچ خوشی سے کروں گا! اوپر "Explain Mistake Diff" '
            'دبائیں یا اس طرح لکھیں:\nExpected: I am a student | Attempt: I is student\n'
            'اہم نکتہ: انگریزی میں ترتیب SVO ہوتی ہے اور "a/an/the" کا خیال رکھیں۔',
        tierUsed: TutorTier.tier1Offline,
      );
    }

    // 4. Urdu-specific help request.
    if (lower.contains('help me in urdu') || lower.contains('اردو')) {
      return const AiTutorReply(
        textEn:
            'Of course! Remember three golden rules for Urdu-to-English:\n'
            '1) Put the verb right after the subject ("I drink tea", not "I tea drink").\n'
            '2) Always include "am/is/are" ("I am ready").\n'
            '3) Use "a/an" before singular countable nouns ("a cup of tea").',
        textUr:
            'ضرور! اردو سے انگریزی سیکھتے وقت تین سنہری اصول یاد رکھیں:\n'
            '1) فعل کو فاعل کے فوراً بعد رکھیں ("I drink tea" نہ کہ "I tea drink")۔\n'
            '2) "am/is/are" لازمی لگائیں ("I am ready")۔\n'
            '3) واحد اسم سے پہلے "a" یا "an" لگائیں ("a cup of tea")۔',
        tierUsed: TutorTier.tier1Offline,
      );
    }

    // 5. Match against bundled SQLite unit guidebooks & vocabulary.
    final guidebookReply = await _answerFromGuidebooks(
      lowerQuery: lower,
      rawQuery: trimmed,
      nativeLang: nativeLang,
      currentUnitId: currentUnitId,
    );
    if (guidebookReply != null) {
      return guidebookReply;
    }

    // 6. Vocabulary lookup fallback in SQLite.
    final vocabReply = await _answerFromVocabulary(
      trimmed,
      nativeLang: nativeLang,
    );
    if (vocabReply != null) {
      return vocabReply;
    }

    // 7. Encouraging default offline coaching reply.
    return const AiTutorReply(
      textEn:
          'Great question! Practice building short Subject + Verb + Object '
          'sentences (e.g., "She reads a book every morning"). Try asking '
          'about is/am/are, past tense, future plans, or use Mistake Diff!',
      textUr:
          'بہت اچھا سوال! چھوٹے Subject + Verb + Object جملے بنانے کی مشق کریں '
          '(جیسے "She reads a book every morning")۔ آپ is/am/are، ماضی یا '
          'Mistake Diff کے بارے میں بھی پوچھ سکتے ہیں۔',
      tierUsed: TutorTier.tier1Offline,
    );
  }

  /// Tier 2: Direct BYOK HTTPS request to Gemini or Groq with rate limiting,
  /// exponential backoff retries, and seamless fallback to Tier 1 offline.
  Future<AiTutorReply> replyWithByok({
    required String userMessage,
    required TutorProviderKind provider,
    String nativeLang = 'ur',
    List<TutorChatTurn> history = const <TutorChatTurn>[],
    String? currentUnitId,
  }) async {
    if (!_featureFlags.aiTutorTier2Byok) {
      return _fallbackOffline(
        userMessage: userMessage,
        nativeLang: nativeLang,
        currentUnitId: currentUnitId,
        reason: 'BYOK cloud tutor is disabled; answered offline.',
      );
    }

    final apiKey = await _keyStorage.readKey(provider);
    if (apiKey == null || apiKey.trim().isEmpty) {
      return _fallbackOffline(
        userMessage: userMessage,
        nativeLang: nativeLang,
        currentUnitId: currentUnitId,
        reason: 'No ${provider.name} API key saved; answered offline.',
      );
    }

    final isOnline = await _hasConnectivity();
    if (!isOnline) {
      return _fallbackOffline(
        userMessage: userMessage,
        nativeLang: nativeLang,
        currentUnitId: currentUnitId,
        reason: 'Device is offline; answered with Tier 1 offline tutor.',
      );
    }

    final rateLimitReason = _checkAndRecordRateLimit();
    if (rateLimitReason != null) {
      return _fallbackOffline(
        userMessage: userMessage,
        nativeLang: nativeLang,
        currentUnitId: currentUnitId,
        reason: rateLimitReason,
      );
    }

    final ownsClient = _httpClient == null;
    final client = _httpClient ?? http.Client();
    final tierUsed = provider == TutorProviderKind.gemini
        ? TutorTier.tier2ByokGemini
        : TutorTier.tier2ByokGroq;

    try {
      String? lastFailureReason;

      for (var attempt = 0; attempt <= _maxRetries; attempt++) {
        if (attempt > 0) {
          final backoff = Duration(
            milliseconds: _initialBackoff.inMilliseconds * (1 << (attempt - 1)),
          );
          await _delay(backoff);
        }

        try {
          final response = await _dispatchByokRequest(
            client: client,
            provider: provider,
            apiKey: apiKey,
            userMessage: userMessage,
            history: history,
          ).timeout(_requestTimeout);

          if (response.statusCode >= 200 && response.statusCode < 300) {
            final parsedText = _extractResponseText(provider, response.body);
            if (parsedText != null && parsedText.isNotEmpty) {
              _logger?.info(
                'Tier 2 BYOK reply succeeded (provider=${provider.name}, '
                'attempt=${attempt + 1})',
                tag: 'AI_TUTOR',
              );
              final split = _splitBilingualReply(parsedText);
              return AiTutorReply(
                textEn: split.english,
                textUr: split.urdu,
                tierUsed: tierUsed,
              );
            }
            lastFailureReason =
                'Received an empty reply from ${provider.name}; answered offline.';
            break;
          }

          if (response.statusCode == 429 || response.statusCode >= 500) {
            lastFailureReason =
                'Cloud tutor returned HTTP ${response.statusCode}; answered offline.';
            _logger?.warning(
              'Tier 2 BYOK transient failure '
              '(provider=${provider.name}, status=${response.statusCode}, '
              'attempt=${attempt + 1})',
              tag: 'AI_TUTOR',
            );
            continue;
          }

          // Non-retryable 4xx (e.g. 401/403 invalid key). Never log key!
          lastFailureReason =
              response.statusCode == 401 || response.statusCode == 403
              ? 'API key was rejected by ${provider.name} (HTTP ${response.statusCode}); answered offline.'
              : 'Cloud tutor error (HTTP ${response.statusCode}); answered offline.';
          _logger?.warning(
            'Tier 2 BYOK non-retryable failure '
            '(provider=${provider.name}, status=${response.statusCode})',
            tag: 'AI_TUTOR',
          );
          break;
        } on TimeoutException {
          lastFailureReason =
              'Cloud tutor timed out after ${_requestTimeout.inSeconds}s; answered offline.';
          _logger?.warning(
            'Tier 2 BYOK timeout '
            '(provider=${provider.name}, attempt=${attempt + 1})',
            tag: 'AI_TUTOR',
          );
        } on SocketException {
          lastFailureReason =
              'Network connection dropped; answered with Tier 1 offline tutor.';
          _logger?.warning(
            'Tier 2 BYOK socket error '
            '(provider=${provider.name}, attempt=${attempt + 1})',
            tag: 'AI_TUTOR',
          );
        } on http.ClientException {
          lastFailureReason =
              'Network request failed; answered with Tier 1 offline tutor.';
          _logger?.warning(
            'Tier 2 BYOK client error '
            '(provider=${provider.name}, attempt=${attempt + 1})',
            tag: 'AI_TUTOR',
          );
        } on FormatException {
          lastFailureReason =
              'Cloud tutor sent unreadable data; answered offline.';
          _logger?.warning(
            'Tier 2 BYOK format error (provider=${provider.name})',
            tag: 'AI_TUTOR',
          );
          break;
        }
      }

      return _fallbackOffline(
        userMessage: userMessage,
        nativeLang: nativeLang,
        currentUnitId: currentUnitId,
        reason:
            lastFailureReason ?? 'Cloud tutor unavailable; answered offline.',
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  /// Tier 3 stretch scaffold: uses [OnDeviceLlmAdapter] when enabled by
  /// [FeatureFlags.aiTutorTier3OnDeviceLlm] and ready on-device.
  Future<AiTutorReply> replyWithTier3Scaffold({
    required String userMessage,
    String nativeLang = 'ur',
    String? currentUnitId,
  }) async {
    if (_featureFlags.aiTutorTier3OnDeviceLlm &&
        await _onDeviceLlmAdapter.isAvailable()) {
      final raw = await _onDeviceLlmAdapter.generateReply(
        prompt: userMessage,
        nativeLang: nativeLang,
      );
      if (raw != null && raw.trim().isNotEmpty) {
        final split = _splitBilingualReply(raw.trim());
        return AiTutorReply(
          textEn: split.english,
          textUr: split.urdu,
          tierUsed: TutorTier.tier3OnDeviceScaffold,
        );
      }
    }
    return _fallbackOffline(
      userMessage: userMessage,
      nativeLang: nativeLang,
      currentUnitId: currentUnitId,
      reason: 'On-device LLM model is not active; answered offline.',
    );
  }

  Future<AiTutorReply> _fallbackOffline({
    required String userMessage,
    required String nativeLang,
    required String? currentUnitId,
    required String reason,
  }) async {
    final offline = await replyOffline(
      userMessage: userMessage,
      nativeLang: nativeLang,
      currentUnitId: currentUnitId,
    );
    return AiTutorReply(
      textEn: offline.textEn,
      textUr: offline.textUr,
      correction: offline.correction,
      tierUsed: TutorTier.tier1Offline,
      fellBackToOffline: true,
      fallbackReason: reason,
    );
  }

  String? _checkAndRecordRateLimit() {
    final now = _clock();
    final last = _lastRequestAt;
    if (last != null && now.difference(last) < _minCooldown) {
      return 'Please wait a moment between cloud messages; answered offline.';
    }
    final cutoff = now.subtract(const Duration(minutes: 1));
    while (_recentRequests.isNotEmpty &&
        _recentRequests.first.isBefore(cutoff)) {
      _recentRequests.removeFirst();
    }
    if (_recentRequests.length >= _maxRequestsPerMinute) {
      return 'Minute request limit reached; answered offline.';
    }
    _lastRequestAt = now;
    _recentRequests.addLast(now);
    return null;
  }

  Future<http.Response> _dispatchByokRequest({
    required http.Client client,
    required TutorProviderKind provider,
    required String apiKey,
    required String userMessage,
    required List<TutorChatTurn> history,
  }) {
    switch (provider) {
      case TutorProviderKind.gemini:
        final uri = Uri.https(
          'generativelanguage.googleapis.com',
          '/v1beta/models/gemini-2.0-flash:generateContent',
        );
        final contents = <Map<String, Object?>>[
          for (final turn in history.take(8))
            <String, Object?>{
              'role': turn.isUser ? 'user' : 'model',
              'parts': <Map<String, String>>[
                <String, String>{'text': turn.text},
              ],
            },
          <String, Object?>{
            'role': 'user',
            'parts': <Map<String, String>>[
              <String, String>{'text': userMessage},
            ],
          },
        ];
        return client.post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode(<String, Object?>{
            'systemInstruction': <String, Object?>{
              'parts': <Map<String, String>>[
                <String, String>{'text': learnerSafeSystemPrompt},
              ],
            },
            'contents': contents,
            'generationConfig': const <String, Object?>{
              'temperature': 0.4,
              'maxOutputTokens': 400,
            },
          }),
        );
      case TutorProviderKind.groq:
        final uri = Uri.https('api.groq.com', '/openai/v1/chat/completions');
        final messages = <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content': learnerSafeSystemPrompt,
          },
          for (final turn in history.take(8))
            <String, String>{
              'role': turn.isUser ? 'user' : 'assistant',
              'content': turn.text,
            },
          <String, String>{'role': 'user', 'content': userMessage},
        ];
        return client.post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode(<String, Object?>{
            'model': 'llama-3.3-70b-versatile',
            'messages': messages,
            'temperature': 0.4,
            'max_tokens': 400,
          }),
        );
    }
  }

  static String? _extractResponseText(
    TutorProviderKind provider,
    String responseBody,
  ) {
    final decoded = jsonDecode(responseBody);
    if (decoded is! Map<Object?, Object?>) {
      return null;
    }
    switch (provider) {
      case TutorProviderKind.gemini:
        final candidates = decoded['candidates'];
        if (candidates is! List<Object?> || candidates.isEmpty) {
          return null;
        }
        final first = candidates.first;
        if (first is! Map<Object?, Object?>) {
          return null;
        }
        final content = first['content'];
        if (content is! Map<Object?, Object?>) {
          return null;
        }
        final parts = content['parts'];
        if (parts is! List<Object?> || parts.isEmpty) {
          return null;
        }
        final part = parts.first;
        if (part is Map<Object?, Object?> && part['text'] is String) {
          return (part['text']! as String).trim();
        }
        return null;
      case TutorProviderKind.groq:
        final choices = decoded['choices'];
        if (choices is! List<Object?> || choices.isEmpty) {
          return null;
        }
        final first = choices.first;
        if (first is! Map<Object?, Object?>) {
          return null;
        }
        final message = first['message'];
        if (message is Map<Object?, Object?> && message['content'] is String) {
          return (message['content']! as String).trim();
        }
        return null;
    }
  }

  static ({String english, String urdu}) _splitBilingualReply(String raw) {
    final enMatch = RegExp(
      r'EN\s*:\s*(.+?)(?=\n\s*UR\s*:|$)',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(raw);
    final urMatch = RegExp(
      r'UR\s*:\s*(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(raw);

    if (enMatch != null) {
      final enText = (enMatch.group(1) ?? '').trim();
      final urText = (urMatch?.group(1) ?? '').trim();
      if (enText.isNotEmpty) {
        return (english: enText, urdu: urText);
      }
    }

    // Fallback: extract any Urdu/Arabic script lines into textUr if present.
    final rtlLinePattern = RegExp(
      r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
    );
    final lines = raw.split('\n');
    final enLines = <String>[];
    final urLines = <String>[];
    for (final line in lines) {
      final cleaned = line.trim();
      if (cleaned.isEmpty) {
        continue;
      }
      if (rtlLinePattern.hasMatch(cleaned)) {
        urLines.add(cleaned);
      } else {
        enLines.add(cleaned);
      }
    }
    if (enLines.isNotEmpty) {
      return (english: enLines.join('\n'), urdu: urLines.join('\n'));
    }
    return (english: raw.trim(), urdu: '');
  }

  MistakeDiffResult? _detectCommonInlineMistake(
    String input, {
    required String nativeLang,
  }) {
    final lower = input.toLowerCase();
    String? suggestedTarget;

    if (RegExp(r'\bi\s+is\b').hasMatch(lower)) {
      suggestedTarget = input.replaceAll(
        RegExp(r'\b(i)\s+is\b', caseSensitive: false),
        'I am',
      );
    } else if (RegExp(r'\b(he|she|it)\s+am\b').hasMatch(lower)) {
      suggestedTarget = input.replaceAllMapped(
        RegExp(r'\b(he|she|it)\s+am\b', caseSensitive: false),
        (m) => '${m.group(1)} is',
      );
    } else if (RegExp(r'\b(you|we|they)\s+(is|am)\b').hasMatch(lower)) {
      suggestedTarget = input.replaceAllMapped(
        RegExp(r'\b(you|we|they)\s+(is|am)\b', caseSensitive: false),
        (m) => '${m.group(1)} are',
      );
    } else if (RegExp(r'\bdid\s+not\s+went\b').hasMatch(lower)) {
      suggestedTarget = input.replaceAll(
        RegExp(r'\bdid\s+not\s+went\b', caseSensitive: false),
        'did not go',
      );
    } else if (RegExp(r'\bdid\s+not\s+took\b').hasMatch(lower)) {
      suggestedTarget = input.replaceAll(
        RegExp(r'\bdid\s+not\s+took\b', caseSensitive: false),
        'did not take',
      );
    }

    if (suggestedTarget == null || suggestedTarget == input) {
      return null;
    }

    return MistakeDiffEngine.analyze(
      expected: suggestedTarget,
      attempt: input,
      nativeLang: nativeLang,
    );
  }

  Future<AiTutorReply?> _answerFromGuidebooks({
    required String lowerQuery,
    required String rawQuery,
    required String nativeLang,
    required String? currentUnitId,
  }) async {
    final units = await _contentDao.getUnits();
    if (units.isEmpty) {
      return _builtinGrammarFallback(lowerQuery);
    }

    Unit? matchedUnit;
    if (lowerQuery.contains('is/am/are') ||
        lowerQuery.contains('to be') ||
        lowerQuery.contains('svo') ||
        lowerQuery.contains('greeting') ||
        lowerQuery.contains('introduce')) {
      matchedUnit = _findUnit(units, 'unit_1');
    } else if (lowerQuery.contains('present simple') ||
        lowerQuery.contains('routine') ||
        lowerQuery.contains('does') ||
        lowerQuery.contains('habit')) {
      matchedUnit = _findUnit(units, 'unit_2');
    } else if (lowerQuery.contains('past') ||
        lowerQuery.contains('did') ||
        lowerQuery.contains('direction') ||
        lowerQuery.contains('comparative')) {
      matchedUnit = _findUnit(units, 'unit_3');
    } else if (lowerQuery.contains('future') ||
        lowerQuery.contains('going to') ||
        lowerQuery.contains('will') ||
        lowerQuery.contains('could') ||
        lowerQuery.contains('would')) {
      matchedUnit = _findUnit(units, 'unit_4');
    } else if (lowerQuery.contains('present perfect') ||
        lowerQuery.contains('conditional') ||
        lowerQuery.contains('should') ||
        lowerQuery.contains('health')) {
      matchedUnit = _findUnit(units, 'unit_5');
    } else if (lowerQuery.contains('interview') ||
        lowerQuery.contains('however') ||
        lowerQuery.contains('star') ||
        lowerQuery.contains('opinion')) {
      matchedUnit = _findUnit(units, 'unit_6');
    } else {
      // Search unit titles & guidebooks by significant keywords.
      final words = rawQuery
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 4)
          .toList();
      for (final unit in units) {
        final haystack = '${unit.titleJson} ${unit.guidebookJson}'
            .toLowerCase();
        if (words.any(haystack.contains)) {
          matchedUnit = unit;
          break;
        }
      }
      if (matchedUnit == null && currentUnitId != null) {
        matchedUnit = _findUnit(units, currentUnitId);
      }
    }

    if (matchedUnit != null) {
      final enGuide = _stripMarkdown(
        L10nMap.resolve(matchedUnit.guidebookJson, 'en'),
      );
      final urGuide = _stripMarkdown(
        L10nMap.resolve(
          matchedUnit.guidebookJson,
          nativeLang == 'en' ? 'ur' : nativeLang,
        ),
      );
      if (enGuide.isNotEmpty) {
        return AiTutorReply(
          textEn: enGuide,
          textUr: urGuide,
          tierUsed: TutorTier.tier1Offline,
        );
      }
    }

    return _builtinGrammarFallback(lowerQuery);
  }

  Future<AiTutorReply?> _answerFromVocabulary(
    String query, {
    required String nativeLang,
  }) async {
    final cleaned = query.replaceAll(RegExp('[?!.,]'), '').trim();
    if (cleaned.isEmpty || cleaned.split(RegExp(r'\s+')).length > 3) {
      return null;
    }
    final vocab = await _contentDao.searchVocabByWord(cleaned, limit: 1);
    if (vocab.isEmpty) {
      return null;
    }
    final item = vocab.first;
    final translation = L10nMap.resolve(
      item.translationsJson,
      nativeLang == 'en' ? 'ur' : nativeLang,
    );
    return AiTutorReply(
      textEn:
          '"${item.word}" (${item.pos}'
          '${item.phonetic.isNotEmpty ? ' ${item.phonetic}' : ''}) means '
          '"$translation". Try using it in a short sentence!',
      textUr:
          'لفظ "${item.word}" (${item.pos}) کا مطلب "$translation" ہے۔ اسے ایک چھوٹے جملے میں استعمال کریں!',
      tierUsed: TutorTier.tier1Offline,
    );
  }

  static Unit? _findUnit(List<Unit> units, String id) {
    for (final unit in units) {
      if (unit.id == id) {
        return unit;
      }
    }
    return null;
  }

  static AiTutorReply? _builtinGrammarFallback(String lowerQuery) {
    if (lowerQuery.contains('is/am/are') || lowerQuery.contains('to be')) {
      return const AiTutorReply(
        textEn:
            'Use "am" with I (I am ready), "is" with he/she/it (She is kind), '
            'and "are" with you/we/they (They are friends).',
        textUr:
            '"I" کے ساتھ "am"، "he/she/it" کے ساتھ "is"، اور "you/we/they" کے ساتھ "are" لگائیں۔',
        tierUsed: TutorTier.tier1Offline,
      );
    }
    if (lowerQuery.contains('past')) {
      return const AiTutorReply(
        textEn:
            'For Past Simple statements use V2 ("I walked", "She went"). In '
            'questions and negatives use "did + base verb" ("Did you go?", '
            '"I did not go", never "did not went").',
        textUr:
            'فعل ماضی میں مثبت جملوں میں دوسری فارم لگائیں ("I walked")۔ سوال اور منفی میں "did + پہلی فارم" آتی ہے ("I did not go")۔',
        tierUsed: TutorTier.tier1Offline,
      );
    }
    return null;
  }

  static String _stripMarkdown(String raw) {
    return raw
        .replaceAll('### ', '')
        .replaceAll('**', '')
        .replaceAll('`', '')
        .trim();
  }

  Future<bool> _hasConnectivity() async {
    try {
      return await _connectivityChecker();
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    } on Exception {
      return false;
    }
  }

  static Future<bool> _defaultConnectivityCheck() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }
}

/// Loads the 6 bundled branching roleplay scenarios from
/// `assets/content/packs/core_en_ur_v1/roleplays.json`.
class RoleplayRepository {
  RoleplayRepository({AssetBundle? bundle, AppLogger? logger})
    : _bundle = bundle ?? rootBundle,
      _logger = logger;

  /// Asset path for bundled roleplay scenarios.
  static const String assetPath =
      'assets/content/packs/core_en_ur_v1/roleplays.json';

  final AssetBundle _bundle;
  final AppLogger? _logger;
  List<RoleplayScenario>? _cached;

  /// Loads and parses all roleplay scenarios, caching them in memory.
  Future<Result<List<RoleplayScenario>>> loadScenarios() async {
    final cached = _cached;
    if (cached != null) {
      return Success<List<RoleplayScenario>>(cached);
    }
    try {
      final rawJson = await _bundle.loadString(assetPath);
      final pack = RoleplayPack.fromJsonString(rawJson);
      _cached = pack.scenarios;
      return Success<List<RoleplayScenario>>(pack.scenarios);
    } on FormatException catch (error) {
      _logger?.warning(
        'Roleplay JSON malformed',
        tag: 'ROLEPLAY',
        error: error,
      );
      return const Err<List<RoleplayScenario>>(
        ContentFailure(
          message: 'Offline roleplay scenarios file is unreadable.',
          code: 'roleplay_json_invalid',
        ),
      );
    } on Object catch (error) {
      _logger?.warning(
        'Unexpected error loading roleplay scenarios',
        tag: 'ROLEPLAY',
        error: error,
      );
      return Err<List<RoleplayScenario>>(
        ContentFailure(
          message: 'Could not load offline roleplay scenarios.',
          code: 'roleplay_asset_missing',
          cause: error,
        ),
      );
    }
  }
}

/// Provides the hardware-backed [SecureKeyStorage].
final Provider<SecureKeyStorage> secureKeyStorageProvider =
    Provider<SecureKeyStorage>((ref) {
      return FlutterSecureKeyStorage();
    });

/// Provides the Tier 3 [OnDeviceLlmAdapter] scaffold.
final Provider<OnDeviceLlmAdapter> onDeviceLlmAdapterProvider =
    Provider<OnDeviceLlmAdapter>((ref) {
      return const NoopOnDeviceLlmAdapter();
    });

/// Provides [FeatureFlags] synchronously (overridden in tests if needed).
final Provider<FeatureFlags> tutorFeatureFlagsProvider = Provider<FeatureFlags>(
  (ref) => const FeatureFlags(),
);

/// Provides the [AiTutorRepository].
final Provider<AiTutorRepository> aiTutorRepositoryProvider =
    Provider<AiTutorRepository>((ref) {
      return AiTutorRepository(
        contentDao: ref.watch(contentDaoProvider),
        keyStorage: ref.watch(secureKeyStorageProvider),
        onDeviceLlmAdapter: ref.watch(onDeviceLlmAdapterProvider),
        featureFlags: ref.watch(tutorFeatureFlagsProvider),
        logger: ref.watch(appLoggerProvider),
      );
    });

/// Provides the [RoleplayRepository].
final Provider<RoleplayRepository> roleplayRepositoryProvider =
    Provider<RoleplayRepository>((ref) {
      return RoleplayRepository(logger: ref.watch(appLoggerProvider));
    });

/// Loads all bundled roleplay scenarios for the Roleplay Scenarios tab.
final FutureProvider<List<RoleplayScenario>> roleplayScenariosProvider =
    FutureProvider<List<RoleplayScenario>>((ref) async {
      final repo = ref.watch(roleplayRepositoryProvider);
      final result = await repo.loadScenarios();
      return result.when(
        success: (scenarios) => scenarios,
        err: (_) => const <RoleplayScenario>[],
      );
    });
