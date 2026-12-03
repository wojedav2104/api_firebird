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

  static String get isqlPath => Platform.environment['ISQL_PATH'] ?? '/opt/firebird/bin/isql';

  /// Raíz de las bases por tenant: <raíz>/<tenant>/seguridad.fdb. Por defecto apunta a la estructura real del VPS; configurable con FB_DATABASES_ROOT por si cambia algún día.
  static String get databasesRoot => Platform.environment['FB_DATABASES_ROOT'] ?? '/var/lib/firebird/vs_conta/databases';

  /// Secreto para firmar los JWT de acceso. Sin valor por defecto a propósito: si falta en el entorno, la API no arranca (mismo criterio que FB_PASSWORD). Se exigen 32 caracteres o más para que HS256 sea criptográficamente
  /// seguro. Se define en el servicio de systemd, nunca en el código.
  static String get jwtSecret {
    final s = Platform.environment['JWT_SECRET'];
    if (s == null || s.length < 32) {
      throw StateError('JWT_SECRET no está definida en el entorno (se requieren 32 caracteres o más)');
    }
    return s;
  }

  static int get port => int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;

}
