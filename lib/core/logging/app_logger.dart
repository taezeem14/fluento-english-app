import 'dart:io';

import 'package:path/path.dart' as p;

/// Severity levels emitted by [AppLogger].
enum LogLevel {
  info('INFO'),
  warning('WARN'),
  error('ERROR');

  const LogLevel(this.label);

  /// Short uppercase label written to each log entry.
  final String label;
}

/// Rolling local logger with an in-memory ring buffer and optional file sink.
///
/// Automatically redacts sensitive credentials (Gemini/Google keys, Groq keys,
/// Bearer tokens, and API key query/header values) before storing or writing.
class AppLogger {
  AppLogger({
    Directory? logDirectory,
    this.maxFileBytes = defaultMaxFileBytes,
    this.maxMemoryEntries = defaultMaxMemoryEntries,
    DateTime Function()? clock,
  }) : assert(maxFileBytes > 0, 'maxFileBytes must be positive'),
       assert(maxMemoryEntries > 0, 'maxMemoryEntries must be positive'),
       _logFile = logDirectory == null
           ? null
           : File(p.join(logDirectory.path, logFileName)),
       _clock = clock ?? DateTime.now;

  /// Default maximum size of `fluento.log` before rolling truncation (256 KB).
  static const int defaultMaxFileBytes = 256 * 1024;

  /// Default maximum number of log lines kept in memory.
  static const int defaultMaxMemoryEntries = 500;

  /// Filename used when a log directory is configured.
  static const String logFileName = 'fluento.log';

  static final RegExp _googleKeyPattern = RegExp(r'AIza[0-9A-Za-z_\-]{6,}');
  static final RegExp _groqKeyPattern = RegExp(r'gsk_[0-9A-Za-z_\-]{6,}');
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[0-9A-Za-z\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _apiKeyParamPattern = RegExp(
    r'''(api[_-]?key|x-api-key|access_token|auth_token)\s*([:=])\s*[^\s&,'"\}\]]+''',
    caseSensitive: false,
  );

  /// Maximum size in bytes of the rolling log file.
  final int maxFileBytes;

  /// Maximum number of log entries retained in the in-memory buffer.
  final int maxMemoryEntries;

  final File? _logFile;
  final DateTime Function() _clock;
  final List<String> _buffer = <String>[];

  /// The backing log file, or `null` in headless / memory-only mode.
  File? get logFile => _logFile;

  /// Unmodifiable view of the in-memory log entries.
  List<String> get entries => List<String>.unmodifiable(_buffer);

  /// Redacts known sensitive credential patterns from [input].
  static String redact(String input) {
    var sanitized = input.replaceAll(_googleKeyPattern, '[REDACTED_KEY]');
    sanitized = sanitized.replaceAll(_groqKeyPattern, '[REDACTED_KEY]');
    sanitized = sanitized.replaceAll(_bearerPattern, 'Bearer [REDACTED]');
    sanitized = sanitized.replaceAllMapped(
      _apiKeyParamPattern,
      (match) => '${match.group(1)}${match.group(2)}[REDACTED]',
    );
    return sanitized;
  }

  /// Logs an informational message.
  void info(String message, {String tag = 'APP'}) {
    _log(LogLevel.info, tag, message);
  }

  /// Logs a warning message with an optional [error].
  void warning(String message, {String tag = 'APP', Object? error}) {
    final fullMessage = error == null ? message : '$message | error: $error';
    _log(LogLevel.warning, tag, fullMessage);
  }

  /// Logs an error message with optional [error] and [stackTrace].
  void error(
    String message, {
    String tag = 'APP',
    Object? error,
    StackTrace? stackTrace,
  }) {
    final buffer = StringBuffer(message);
    if (error != null) {
      buffer.write(' | error: $error');
    }
    if (stackTrace != null) {
      buffer.write('\n$stackTrace');
    }
    _log(LogLevel.error, tag, buffer.toString());
  }

  /// Reads the complete log contents from disk if configured, or memory.
  Future<String> readAll() async {
    final file = _logFile;
    if (file != null && file.existsSync()) {
      try {
        return await file.readAsString();
      } on FileSystemException {
        return _buffer.join('\n');
      }
    }
    return _buffer.join('\n');
  }

  /// Clears both the in-memory buffer and the backing log file if present.
  Future<void> clear() async {
    _buffer.clear();
    final file = _logFile;
    if (file != null && file.existsSync()) {
      try {
        await file.writeAsString('', flush: true);
      } on FileSystemException {
        // Ignore I/O failures when clearing logs in restricted environments.
      }
    }
  }

  void _log(LogLevel level, String tag, String rawMessage) {
    final timestamp = _clock().toUtc().toIso8601String();
    final sanitizedMessage = redact(rawMessage);
    final sanitizedTag = redact(tag);
    final entry =
        '[$timestamp] [${level.label}] [$sanitizedTag] '
        '$sanitizedMessage';

    _buffer.add(entry);
    if (_buffer.length > maxMemoryEntries) {
      _buffer.removeRange(0, _buffer.length - maxMemoryEntries);
    }

    _appendToFile(entry);
  }

  void _appendToFile(String entry) {
    final file = _logFile;
    if (file == null) {
      return;
    }
    try {
      final parent = file.parent;
      if (!parent.existsSync()) {
        parent.createSync(recursive: true);
      }
      file.writeAsStringSync('$entry\n', mode: FileMode.append, flush: true);
      _truncateIfNeeded(file);
    } on FileSystemException {
      // Never crash the app if local disk logging fails.
    }
  }

  void _truncateIfNeeded(File file) {
    final currentLength = file.lengthSync();
    if (currentLength <= maxFileBytes) {
      return;
    }

    final bytes = file.readAsBytesSync();
    // Retain the newest 75% of maxFileBytes so truncation is amortized.
    final targetKeepBytes = (maxFileBytes * 3) ~/ 4;
    var startOffset = bytes.length - targetKeepBytes;
    if (startOffset < 0) {
      startOffset = 0;
    }

    // Advance to the next newline so we do not keep a partial leading line.
    while (startOffset < bytes.length && bytes[startOffset] != 0x0A) {
      startOffset++;
    }
    if (startOffset < bytes.length && bytes[startOffset] == 0x0A) {
      startOffset++;
    }

    final trimmed = startOffset >= bytes.length
        ? bytes.sublist(bytes.length - maxFileBytes)
        : bytes.sublist(startOffset);
    file.writeAsBytesSync(trimmed, flush: true);
  }
}
