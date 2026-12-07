import 'package:drift/drift.dart';
import 'package:fluento/core/database/connection/connection_unsupported.dart'
    if (dart.library.io) 'package:fluento/core/database/connection/connection_io.dart'
    as impl;

/// Opens the default platform-appropriate Drift [QueryExecutor].
QueryExecutor openDefaultConnection({String fileName = 'fluento.sqlite'}) {
  return impl.openDefaultConnection(fileName: fileName);
}
