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

  /// Raíz donde viven las BD de cada tenant: $TENANTS_ROOT/<tenant>/seguridad.fdb
  static String get tenantsRoot =>
      Platform.environment['TENANTS_ROOT'] ?? '/var/lib/firebird/vs_conta/databases';

  /// Plantilla de seguridad (para el CLI de creación de tenants, hito 5).
  static String get securityTemplate =>
      Platform.environment['SECURITY_TEMPLATE'] ?? '/var/lib/firebird/vs_conta/modelos/seguridad_master.fdb';

  /// Plantilla de contabilidad (para el CRUD de empresas, hito 4).
  static String get businessTemplate =>
      Platform.environment['BUSINESS_TEMPLATE'] ?? '/var/lib/firebird/vs_conta/modelos/conta_master.fdb';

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

  /// Hito 2: vigencia del refresh token en días (una fila por usuario en REFRESH_TOKENS; el hash SHA-256 en RFT_TOKENH, el token completo solo vive en el cliente). Configurable con REFRESH_TOKEN_DIAS.
  static int get refreshTokenDias =>
      int.tryParse(Platform.environment['REFRESH_TOKEN_DIAS'] ?? '') ?? 30;

}