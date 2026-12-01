import 'dart:io';

class Config {
  static String get fbDatabase =>
      Platform.environment['FB_DATABASE'] ??
      '127.0.0.1:/var/lib/firebird/data/miapi.fdb';

  static String get fbUser =>
      Platform.environment['FB_USER'] ?? 'SYSDBA';

  static String get fbPassword {
    final p = Platform.environment['FB_PASSWORD'];
    if (p == null || p.isEmpty) {
      throw StateError('FB_PASSWORD no está definida en el entorno');
    }
    return p;
  }

  static String get isqlPath =>
      Platform.environment['ISQL_PATH'] ?? '/opt/firebird/bin/isql';

  static int get port =>
      int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
}
