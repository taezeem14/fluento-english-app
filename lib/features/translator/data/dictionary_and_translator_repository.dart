import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/daos/profile_dao.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/errors/result.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:fluento/features/translator/domain/offline_translation_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// Callback returning `true` when device network connectivity is available.
typedef ConnectivityChecker = Future<bool> Function();

/// Summary of the offline dictionary & sentence pack indexed in SQLite.
final class OfflinePackStats extends Equatable {
  const OfflinePackStats({
    required this.vocabCount,
    required this.sentenceCount,
  });

  final int vocabCount;
  final int sentenceCount;

  @override
  List<Object?> get props => [vocabCount, sentenceCount];
}

/// Optional platform-channel hook for on-device ML Kit neural translation.
///
/// Implementations can wrap `google_mlkit_translation` on Android/iOS without
/// forcing native binary bloat onto Web, Desktop, or headless test targets.
abstract interface class OnDeviceMlKitTranslatorAdapter {
  /// Returns `true` when the offline neural model for [sourceLang] ->
  /// [targetLang] is already downloaded on this device.
  Future<bool> isModelDownloaded({
    required String sourceLang,
    required String targetLang,
  });

  /// Attempts to translate [text] using an already-downloaded on-device model.
  /// Returns `null` when unavailable or unsupported for the language pair.
  Future<String?> translateText({
    required String text,
    required String sourceLang,
    required String targetLang,
  });
}

/// Default no-op [OnDeviceMlKitTranslatorAdapter] for 100% SQLite-backed
/// offline builds.
///
/// Hook point: replace this implementation via
/// [mlKitTranslatorAdapterProvider] when integrating `google_mlkit_translation`
/// on Android/iOS.
class LocalOnlyMlKitAdapter implements OnDeviceMlKitTranslatorAdapter {
  const LocalOnlyMlKitAdapter();

  @override
  Future<bool> isModelDownloaded({
    required String sourceLang,
    required String targetLang,
  }) async {
    return false;
  }

  @override
  Future<String?> translateText({
    required String text,
    required String sourceLang,
    required String targetLang,
  }) async {
    return null;
  }
}

/// Provides the active [OnDeviceMlKitTranslatorAdapter] (defaults to
/// [LocalOnlyMlKitAdapter]).
final Provider<OnDeviceMlKitTranslatorAdapter> mlKitTranslatorAdapterProvider =
    Provider<OnDeviceMlKitTranslatorAdapter>((ref) {
      return const LocalOnlyMlKitAdapter();
    });

/// Provides the offline-first [DictionaryAndTranslatorRepository].
final Provider<DictionaryAndTranslatorRepository>
dictionaryAndTranslatorRepositoryProvider =
    Provider<DictionaryAndTranslatorRepository>((ref) {
      return DictionaryAndTranslatorRepository(
        contentDao: ref.watch(contentDaoProvider),
        profileDao: ref.watch(profileDaoProvider),
        mlKitAdapter: ref.watch(mlKitTranslatorAdapterProvider),
        logger: ref.watch(appLoggerProvider),
      );
    });

/// Provides counts of locally indexed vocabulary items and parallel sentences.
final FutureProvider<OfflinePackStats> offlinePackStatsProvider =
    FutureProvider<OfflinePackStats>((ref) {
      return ref
          .watch(dictionaryAndTranslatorRepositoryProvider)
          .getOfflinePackStats();
    });

/// Repository coordinating 100% offline SQLite translation, local dictionary
/// lookup, optional ML Kit adapter hook, and strictly opt-in cached online
/// English dictionary enrichment (`AppSettings`).
class DictionaryAndTranslatorRepository {
  DictionaryAndTranslatorRepository({
    required ContentDao contentDao,
    required ProfileDao profileDao,
    OnDeviceMlKitTranslatorAdapter mlKitAdapter = const LocalOnlyMlKitAdapter(),
    AppLogger? logger,
    ConnectivityChecker? connectivityChecker,
  }) : _contentDao = contentDao,
       _profileDao = profileDao,
       _mlKitAdapter = mlKitAdapter,
       _logger = logger,
       _connectivityChecker = connectivityChecker ?? _defaultConnectivityCheck;

  /// Strict timeout applied to optional online dictionary requests.
  static const Duration onlineLookupTimeout = Duration(seconds: 6);

  /// Prefix used for caching online dictionary JSON entries in [AppSettings].
  static const String dictCachePrefix = 'dict_cache_';

  /// [AppSettings] key persisting the user's opt-in online dictionary toggle.
  static const String onlineLookupEnabledSettingKey =
      'online_dictionary_enabled';

  final ContentDao _contentDao;
  final ProfileDao _profileDao;
  final OnDeviceMlKitTranslatorAdapter _mlKitAdapter;
  final AppLogger? _logger;
  final ConnectivityChecker _connectivityChecker;

  OfflineTranslationEngine? _cachedEngine;
  Future<OfflineTranslationEngine>? _pendingIndexLoad;

  /// Builds the deterministic [AppSettings] cache key for [word].
  static String cacheKeyForWord(String word) =>
      '$dictCachePrefix${word.trim().toLowerCase()}';

  /// Clears the memoized in-memory index so newly seeded packs are reloaded on
  /// the next offline query.
  void invalidateIndex() {
    _cachedEngine = null;
    _pendingIndexLoad = null;
  }

  /// Returns counts of indexed offline vocabulary and parallel sentences.
  Future<OfflinePackStats> getOfflinePackStats() async {
    final engine = await _getOrBuildEngine();
    return OfflinePackStats(
      vocabCount: engine.vocabCount,
      sentenceCount: engine.sentenceCount,
    );
  }

  /// Reads whether the learner has opted into online dictionary lookups.
  Future<bool> isOnlineLookupOptedIn() async {
    try {
      final raw = await _profileDao.getSetting(onlineLookupEnabledSettingKey);
      return raw == 'true';
    } on Object {
      return false;
    }
  }

  /// Persists the learner's opt-in online dictionary preference.
  Future<void> setOnlineLookupOptedIn(bool enabled) async {
    await _profileDao.setSetting(
      onlineLookupEnabledSettingKey,
      enabled ? 'true' : 'false',
    );
  }

  /// Translates [query] 100% offline using SQLite [VocabItems] + [Sentences]
  /// via [OfflineTranslationEngine], falling back to the optional
  /// [OnDeviceMlKitTranslatorAdapter] hook only if an on-device neural model is
  /// installed and SQLite produced no exact sentence match.
  Future<Result<List<TranslationMatch>>> translateOffline({
    required String query,
    required String sourceLang,
    required String targetLang,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const Success<List<TranslationMatch>>(<TranslationMatch>[]);
    }

    try {
      final engine = await _getOrBuildEngine();
      final matches = engine.translate(
        query: trimmed,
        sourceLang: sourceLang,
        targetLang: targetLang,
      );

      final hasHighConfidenceMatch = matches.any(
        (m) =>
            m.matchKind == TranslationMatchKind.exactSentence ||
            m.matchKind == TranslationMatchKind.vocabExact,
      );

      if (!hasHighConfidenceMatch &&
          await _mlKitAdapter.isModelDownloaded(
            sourceLang: sourceLang,
            targetLang: targetLang,
          )) {
        final neuralText = await _mlKitAdapter.translateText(
          text: trimmed,
          sourceLang: sourceLang,
          targetLang: targetLang,
        );
        if (neuralText != null && neuralText.trim().isNotEmpty) {
          final merged = <TranslationMatch>[
            TranslationMatch(
              sourceText: trimmed,
              translatedText: neuralText.trim(),
              sourceLang: OfflineTranslationEngine.normalizeLangCode(
                sourceLang,
              ),
              targetLang: OfflineTranslationEngine.normalizeLangCode(
                targetLang,
              ),
              confidence: 0.92,
              matchKind: TranslationMatchKind.phraseGloss,
            ),
            ...matches,
          ];
          return Success<List<TranslationMatch>>(merged);
        }
      }

      return Success<List<TranslationMatch>>(matches);
    } on Object catch (error, stackTrace) {
      _logger?.error(
        'Offline translation failed',
        tag: 'TRANSLATOR',
        error: error,
        stackTrace: stackTrace,
      );
      return Err<List<TranslationMatch>>(
        DatabaseFailure(
          message: 'Could not query the local offline translation pack.',
          cause: error,
        ),
      );
    }
  }

  /// Searches local SQLite [VocabItems] and [Sentences] 100% offline.
  Future<Result<List<LocalDictionaryEntry>>> lookupLocalDictionary(
    String word, {
    String preferredLang = 'ur',
    int limit = 20,
  }) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) {
      return const Success<List<LocalDictionaryEntry>>(
        <LocalDictionaryEntry>[],
      );
    }

    try {
      final engine = await _getOrBuildEngine();
      final entries = engine.lookupDictionary(
        trimmed,
        preferredLang: preferredLang,
        limit: limit,
      );
      return Success<List<LocalDictionaryEntry>>(entries);
    } on Object catch (error, stackTrace) {
      _logger?.error(
        'Local dictionary lookup failed',
        tag: 'DICTIONARY',
        error: error,
        stackTrace: stackTrace,
      );
      return Err<List<LocalDictionaryEntry>>(
        DatabaseFailure(
          message: 'Could not read the local SQLite dictionary.',
          cause: error,
        ),
      );
    }
  }

  /// Returns a previously cached [OnlineDictionaryEntry] from [AppSettings]
  /// without touching the network, or `null` if none is cached.
  Future<OnlineDictionaryEntry?> getCachedOnlineDefinition(String word) async {
    final normalizedWord = word.trim().toLowerCase();
    if (normalizedWord.isEmpty) {
      return null;
    }
    return _readFromCache(cacheKeyForWord(normalizedWord));
  }

  /// Looks up extra English definitions in [AppSettings] cache FIRST (works
  /// 100% offline once cached), and only calls
  /// `https://api.dictionaryapi.dev/api/v2/entries/en/{word}` when
  /// [onlineEnabled] is `true` AND device connectivity is available, with a
  /// strict 6-second timeout.
  Future<Result<OnlineDictionaryEntry>> lookupOnlineDictionaryCached(
    String word, {
    http.Client? client,
    bool onlineEnabled = false,
  }) async {
    final normalizedWord = word.trim().toLowerCase();
    if (normalizedWord.isEmpty) {
      return const Err<OnlineDictionaryEntry>(
        ValidationFailure(
          message: 'Enter a single English word to look up definitions.',
          code: 'empty_word',
        ),
      );
    }

    final cacheKey = cacheKeyForWord(normalizedWord);
    final cached = await _readFromCache(cacheKey);
    if (cached != null) {
      return Success<OnlineDictionaryEntry>(cached);
    }

    if (!onlineEnabled) {
      return const Err<OnlineDictionaryEntry>(
        NetworkFailure(
          message:
              'Online dictionary lookup is off. Enable it to fetch extra '
              'definitions and save them offline.',
          code: 'online_disabled',
        ),
      );
    }

    final hasConnectivity = await _hasConnectivity();
    if (!hasConnectivity) {
      return const Err<OnlineDictionaryEntry>(
        NetworkFailure(
          message:
              'You appear to be offline. Local SQLite definitions remain '
              'available.',
          code: 'offline',
        ),
      );
    }

    final ownsClient = client == null;
    final activeClient = client ?? http.Client();
    try {
      final uri = Uri.https(
        'api.dictionaryapi.dev',
        '/api/v2/entries/en/${Uri.encodeComponent(normalizedWord)}',
      );
      final response = await activeClient
          .get(
            uri,
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(onlineLookupTimeout);

      if (response.statusCode == 404) {
        return Err<OnlineDictionaryEntry>(
          ContentFailure(
            message: 'No extra online definition found for "$normalizedWord".',
            code: 'not_found',
          ),
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return Err<OnlineDictionaryEntry>(
          NetworkFailure(
            message: 'Dictionary service returned HTTP ${response.statusCode}.',
            code: 'http_${response.statusCode}',
          ),
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List<Object?> || decoded.isEmpty) {
        return Err<OnlineDictionaryEntry>(
          ContentFailure(
            message: 'Unexpected response format for "$normalizedWord".',
            code: 'invalid_payload',
          ),
        );
      }

      final entry = OnlineDictionaryEntry.fromDictionaryApiJson(
        decoded,
        fallbackWord: normalizedWord,
      );
      if (entry.definitions.isEmpty) {
        return Err<OnlineDictionaryEntry>(
          ContentFailure(
            message: 'No definitions were returned for "$normalizedWord".',
            code: 'empty_definitions',
          ),
        );
      }

      await _profileDao.setSetting(cacheKey, jsonEncode(entry.toJson()));
      return Success<OnlineDictionaryEntry>(entry);
    } on TimeoutException catch (error) {
      _logger?.warning(
        'Online dictionary lookup timed out for "$normalizedWord"',
        tag: 'DICTIONARY',
        error: error,
      );
      return const Err<OnlineDictionaryEntry>(
        NetworkFailure(
          message: 'Online dictionary request timed out after 6 seconds.',
          code: 'timeout',
        ),
      );
    } on SocketException catch (error) {
      _logger?.warning(
        'Offline/socket error during dictionary lookup for "$normalizedWord"',
        tag: 'DICTIONARY',
        error: error,
      );
      return const Err<OnlineDictionaryEntry>(
        NetworkFailure(
          message: 'Network unavailable. Using offline SQLite dictionary.',
          code: 'socket_error',
        ),
      );
    } on http.ClientException catch (error) {
      _logger?.warning(
        'HTTP client error during dictionary lookup for "$normalizedWord"',
        tag: 'DICTIONARY',
        error: error,
      );
      return const Err<OnlineDictionaryEntry>(
        NetworkFailure(
          message: 'Could not reach the online dictionary service.',
          code: 'client_error',
        ),
      );
    } on FormatException catch (error) {
      _logger?.warning(
        'Invalid JSON from online dictionary for "$normalizedWord"',
        tag: 'DICTIONARY',
        error: error,
      );
      return const Err<OnlineDictionaryEntry>(
        ContentFailure(
          message: 'Received unreadable dictionary data.',
          code: 'format_error',
        ),
      );
    } on Object catch (error) {
      _logger?.warning(
        'Unexpected error during online dictionary lookup',
        tag: 'DICTIONARY',
        error: error,
      );
      return Err<OnlineDictionaryEntry>(
        UnknownFailure(
          message: 'Online dictionary lookup failed.',
          cause: error,
        ),
      );
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
  }

  Future<OfflineTranslationEngine> _getOrBuildEngine() {
    final cached = _cachedEngine;
    if (cached != null) {
      return Future<OfflineTranslationEngine>.value(cached);
    }
    final pending = _pendingIndexLoad;
    if (pending != null) {
      return pending;
    }

    final future = _loadEngineFromDatabase();
    _pendingIndexLoad = future;
    return future;
  }

  Future<OfflineTranslationEngine> _loadEngineFromDatabase() async {
    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _contentDao.getVocabItems(),
        _contentDao.getAllSentences(),
      ]);
      final vocabRows = results[0] as List<VocabItem>;
      final sentenceRows = results[1] as List<Sentence>;

      final vocabEntries = vocabRows.map(_toOfflineVocabEntry).toList();
      final sentenceEntries = sentenceRows
          .map(_toOfflineSentenceEntry)
          .toList();

      final engine = OfflineTranslationEngine(
        vocab: vocabEntries,
        sentences: sentenceEntries,
      );
      _cachedEngine = engine;
      return engine;
    } finally {
      _pendingIndexLoad = null;
    }
  }

  Future<OnlineDictionaryEntry?> _readFromCache(String cacheKey) async {
    try {
      final raw = await _profileDao.getSetting(cacheKey);
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return null;
      }
      final typed = <String, Object?>{
        for (final entry in decoded.entries) entry.key.toString(): entry.value,
      };
      final entry = OnlineDictionaryEntry.fromJson(typed, fromCache: true);
      if (entry.word.isEmpty && entry.definitions.isEmpty) {
        return null;
      }
      return entry;
    } on Object {
      return null;
    }
  }

  Future<bool> _hasConnectivity() async {
    try {
      return await _connectivityChecker();
    } on MissingPluginException {
      // Headless unit test environments without platform channel bindings let
      // the injected/mock HTTP client handle transport directly.
      return true;
    } on PlatformException {
      return false;
    } on Object {
      return false;
    }
  }

  static Future<bool> _defaultConnectivityCheck() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  static OfflineVocabEntry _toOfflineVocabEntry(VocabItem item) {
    final parsedExamples = OfflineTranslationEngine.parseExampleIdsJson(
      item.exampleIdsJson,
    );
    return OfflineVocabEntry(
      id: item.id,
      word: item.word,
      pos: item.pos,
      phonetic: item.phonetic,
      translations: OfflineTranslationEngine.parseTranslationsJson(
        item.translationsJson,
      ),
      inlineExamples: parsedExamples.inlineExamples,
      exampleSentenceIds: parsedExamples.sentenceIds,
      cefr: item.cefr,
      frequencyRank: item.frequencyRank,
      emoji: item.imageAsset,
    );
  }

  static OfflineSentenceEntry _toOfflineSentenceEntry(Sentence sentence) {
    return OfflineSentenceEntry(
      id: sentence.id,
      english: sentence.english,
      translations: OfflineTranslationEngine.parseTranslationsJson(
        sentence.translationsJson,
      ),
      difficulty: sentence.difficulty,
      audioHint: sentence.audioHint,
    );
  }
}
