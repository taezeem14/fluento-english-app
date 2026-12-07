import 'package:fluento/core/audio/audio_contracts.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// On-device [SpeechService] backed by `speech_to_text`.
///
/// Handles permission denial, missing microphones, and missing plugin
/// implementations gracefully by notifying `onError(true)` without throwing.
class DeviceSpeechService implements SpeechService {
  DeviceSpeechService({
    SpeechToText? speechToText,
    SpeechToText Function()? speechFactory,
    bool preferOnDevice = false,
    AppLogger? logger,
  }) : _speech = speechToText,
       _speechFactory = speechFactory ?? SpeechToText.new,
       _preferOnDevice = preferOnDevice,
       _logger = logger;

  SpeechToText? _speech;
  final SpeechToText Function() _speechFactory;
  final bool _preferOnDevice;
  final AppLogger? _logger;

  bool _initialized = false;
  bool _isListening = false;
  void Function(bool permissionDenied)? _activeErrorCallback;

  @override
  bool get isListening => _isListening || (_speech?.isListening ?? false);

  SpeechToText _ensureSpeech() => _speech ??= _speechFactory();

  @override
  Future<bool> initialize() async {
    if (_initialized && (_speech?.isAvailable ?? false)) {
      return true;
    }
    try {
      final speech = _ensureSpeech();
      final available = await speech.initialize(
        onError: _handleSpeechError,
        onStatus: _handleSpeechStatus,
      );
      _initialized = available;
      return available;
    } on MissingPluginException catch (error) {
      _initialized = false;
      _logger?.warning(
        'Speech recognition unavailable: plugin missing',
        tag: 'SPEECH',
        error: error,
      );
      return false;
    } on PlatformException catch (error) {
      _initialized = false;
      _logger?.warning(
        'Speech recognition initialization failed on platform',
        tag: 'SPEECH',
        error: error,
      );
      return false;
    } on Object catch (error) {
      _initialized = false;
      _logger?.warning(
        'Speech recognition initialization failed unexpectedly',
        tag: 'SPEECH',
        error: error,
      );
      return false;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String partialOrFinalText, bool isFinal) onResult,
    required void Function(bool permissionDenied) onError,
    String localeId = 'en_US',
  }) async {
    _activeErrorCallback = onError;

    if (!_initialized) {
      final ready = await initialize();
      if (!ready) {
        _isListening = false;
        onError(true);
        return;
      }
    }

    try {
      final speech = _ensureSpeech();
      _isListening = true;
      await speech.listen(
        onResult: (result) {
          if (result.finalResult) {
            _isListening = false;
          }
          onResult(result.recognizedWords, result.finalResult);
        },
        localeId: localeId,
        listenOptions: SpeechListenOptions(
          cancelOnError: true,
          onDevice: _preferOnDevice,
        ),
      );
    } on MissingPluginException catch (error) {
      _isListening = false;
      _logger?.warning(
        'Speech listen skipped: plugin missing',
        tag: 'SPEECH',
        error: error,
      );
      onError(true);
    } on PlatformException catch (error) {
      _isListening = false;
      _logger?.warning(
        'Speech listen failed on platform',
        tag: 'SPEECH',
        error: error,
      );
      onError(true);
    } on Object catch (error) {
      _isListening = false;
      _logger?.warning(
        'Speech listen failed unexpectedly',
        tag: 'SPEECH',
        error: error,
      );
      onError(true);
    }
  }

  @override
  Future<void> stopListening() async {
    _isListening = false;
    final speech = _speech;
    if (speech == null) {
      return;
    }
    try {
      await speech.stop();
    } on MissingPluginException {
      // Ignore missing plugin implementations in tests or headless hosts.
    } on PlatformException catch (error) {
      _logger?.warning(
        'Speech stopListening failed on platform',
        tag: 'SPEECH',
        error: error,
      );
    } on Object catch (error) {
      _logger?.warning(
        'Speech stopListening failed unexpectedly',
        tag: 'SPEECH',
        error: error,
      );
    }
  }

  void _handleSpeechError(SpeechRecognitionError error) {
    _isListening = false;
    final msg = error.errorMsg.toLowerCase();
    final isPermissionOrMicError =
        msg.contains('permission') ||
        msg.contains('denied') ||
        msg.contains('disabled') ||
        msg.contains('not_allowed') ||
        msg.contains('audio') ||
        msg.contains('microphone');
    _logger?.warning(
      'Speech recognition error: ${error.errorMsg} '
      '(permanent: ${error.permanent})',
      tag: 'SPEECH',
    );
    _activeErrorCallback?.call(isPermissionOrMicError);
  }

  void _handleSpeechStatus(String status) {
    if (status == SpeechToText.listeningStatus) {
      _isListening = true;
    } else if (status == SpeechToText.notListeningStatus ||
        status == SpeechToText.doneStatus) {
      _isListening = false;
    }
  }
}

/// Deterministic [SpeechService] implementation for unit and widget tests.
///
/// Allows tests to configure availability / permission denial, auto-emit
/// canned transcripts on [startListening], or push results and errors manually
/// via [emitResult] and [emitError].
class FakeSpeechService implements SpeechService {
  FakeSpeechService({
    this.available = true,
    this.permissionDenied = false,
    this.cannedResults = const <String>[],
    this.autoEmitOnStart = false,
  });

  /// Whether [initialize] reports speech recognition as available.
  bool available;

  /// When `true`, [initialize] returns `false` and [startListening] invokes
  /// `onError(true)`.
  bool permissionDenied;

  /// Optional sequence of transcripts emitted when [autoEmitOnStart] is `true`.
  /// All entries except the last are emitted with `isFinal: false`; the last
  /// entry is emitted with `isFinal: true`.
  List<String> cannedResults;

  /// Whether [startListening] immediately emits [cannedResults].
  bool autoEmitOnStart;

  bool _isListening = false;
  int _initializeCalls = 0;
  int _startCalls = 0;
  int _stopCalls = 0;
  String? _lastLocaleId;
  void Function(String partialOrFinalText, bool isFinal)? _activeOnResult;
  void Function(bool permissionDenied)? _activeOnError;

  /// Total number of [initialize] invocations.
  int get initializeCalls => _initializeCalls;

  /// Total number of [startListening] invocations.
  int get startCalls => _startCalls;

  /// Total number of [stopListening] invocations.
  int get stopCalls => _stopCalls;

  /// Most recent `localeId` passed to [startListening].
  String? get lastLocaleId => _lastLocaleId;

  @override
  bool get isListening => _isListening;

  @override
  Future<bool> initialize() async {
    _initializeCalls++;
    return available && !permissionDenied;
  }

  @override
  Future<void> startListening({
    required void Function(String partialOrFinalText, bool isFinal) onResult,
    required void Function(bool permissionDenied) onError,
    String localeId = 'en_US',
  }) async {
    _startCalls++;
    _lastLocaleId = localeId;
    _activeOnResult = onResult;
    _activeOnError = onError;

    if (!available || permissionDenied) {
      _isListening = false;
      onError(true);
      return;
    }

    _isListening = true;
    if (autoEmitOnStart && cannedResults.isNotEmpty) {
      for (var i = 0; i < cannedResults.length; i++) {
        final isFinal = i == cannedResults.length - 1;
        emitResult(cannedResults[i], isFinal: isFinal);
      }
    }
  }

  @override
  Future<void> stopListening() async {
    _stopCalls++;
    _isListening = false;
  }

  /// Manually delivers a partial or final recognition transcript to the active
  /// listener registered via [startListening].
  void emitResult(String text, {bool isFinal = false}) {
    if (isFinal) {
      _isListening = false;
    }
    _activeOnResult?.call(text, isFinal);
  }

  /// Manually delivers an error to the active listener registered via
  /// [startListening].
  void emitError({bool permissionDenied = false}) {
    _isListening = false;
    _activeOnError?.call(permissionDenied);
  }
}
