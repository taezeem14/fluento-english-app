import 'package:audioplayers/audioplayers.dart';
import 'package:fluento/core/audio/audio_contracts.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';

/// Offline-first [SfxService] backed by `audioplayers` and bundled CC0 chimes.
///
/// Lazily constructs its [AudioPlayer] only when [enabled] is `true` and
/// [play] is invoked, catching platform / missing-plugin exceptions gracefully
/// so headless tests, desktop, and web never crash.
class AudioPlayersSfxService implements SfxService {
  AudioPlayersSfxService({
    AudioPlayer? player,
    AudioPlayer Function()? playerFactory,
    bool enabled = true,
    AppLogger? logger,
  }) : _player = player,
       _playerFactory = playerFactory ?? AudioPlayer.new,
       _enabled = enabled,
       _logger = logger;

  /// Asset path mapping (relative to `assets/` used by [AssetSource]) for
  /// every bundled CC0 WAV chime.
  static const Map<SfxType, String> assetPaths = <SfxType, String>{
    SfxType.tap: 'audio/sfx/tap.wav',
    SfxType.correct: 'audio/sfx/correct.wav',
    SfxType.wrong: 'audio/sfx/wrong.wav',
    SfxType.celebrate: 'audio/sfx/celebrate.wav',
    SfxType.levelUp: 'audio/sfx/level_up.wav',
  };

  /// Returns the bundled asset path for [type].
  static String assetPathFor(SfxType type) => switch (type) {
    SfxType.tap => 'audio/sfx/tap.wav',
    SfxType.correct => 'audio/sfx/correct.wav',
    SfxType.wrong => 'audio/sfx/wrong.wav',
    SfxType.celebrate => 'audio/sfx/celebrate.wav',
    SfxType.levelUp => 'audio/sfx/level_up.wav',
  };

  AudioPlayer? _player;
  final AudioPlayer Function() _playerFactory;
  final AppLogger? _logger;
  bool _enabled;
  bool _disposed = false;
  bool _pluginUnavailable = false;

  @override
  bool get enabled => _enabled;

  @override
  set enabled(bool value) {
    _enabled = value;
  }

  @override
  Future<void> play(SfxType type) async {
    if (!_enabled || _disposed || _pluginUnavailable) {
      return;
    }

    final assetPath = assetPathFor(type);
    try {
      final player = _player ??= _playerFactory();
      await player.stop();
      await player.play(AssetSource(assetPath));
    } on MissingPluginException catch (error) {
      _pluginUnavailable = true;
      _player = null;
      _logger?.warning(
        'SFX playback skipped for $assetPath: plugin unavailable',
        tag: 'SFX',
        error: error,
      );
    } on PlatformException catch (error) {
      _logger?.warning(
        'SFX playback failed for $assetPath',
        tag: 'SFX',
        error: error,
      );
    } on Object catch (error) {
      _logger?.warning(
        'SFX playback failed unexpectedly for $assetPath',
        tag: 'SFX',
        error: error,
      );
    }
  }

  /// Releases the underlying [AudioPlayer] if it was created.
  Future<void> dispose() async {
    _disposed = true;
    final player = _player;
    _player = null;
    if (player == null) {
      return;
    }
    try {
      await player.dispose();
    } on MissingPluginException {
      // Ignore missing plugin implementations in tests or headless hosts.
    } on PlatformException {
      // Ignore platform teardown failures.
    } on Object {
      // AudioPlayer.dispose may fail if native initialization never completed.
    }
  }
}

/// No-op [SfxService] for headless tests and sound-muted fallbacks.
///
/// Records every played [SfxType] in [played] while [enabled] is `true`.
class NoopSfxService implements SfxService {
  NoopSfxService({bool enabled = true}) : _enabled = enabled;

  bool _enabled;
  final List<SfxType> _played = <SfxType>[];

  /// Ordered list of sound effects played while [enabled] was `true`.
  List<SfxType> get played => List<SfxType>.unmodifiable(_played);

  @override
  bool get enabled => _enabled;

  @override
  set enabled(bool value) {
    _enabled = value;
  }

  @override
  Future<void> play(SfxType type) async {
    if (!_enabled) {
      return;
    }
    _played.add(type);
  }

  /// Clears all recorded sound effect plays.
  void clear() {
    _played.clear();
  }
}
