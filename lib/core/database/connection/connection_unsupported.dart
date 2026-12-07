import 'package:drift/drift.dart';

/// Fallback connection stub for platforms without native SQLite file I/O.
QueryExecutor openDefaultConnection({String fileName = 'fluento.sqlite'}) {
  throw UnsupportedError(
    'Default native SQLite connection ($fileName) is not supported on this '
    'platform without a custom QueryExecutor.',
  );
}
