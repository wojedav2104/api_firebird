import 'dart:convert';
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

  /// Raíz de los archivos generados por Marangatú: <raíz>/<tenant>/. La carpeta del tenant la crea el módulo de generación de Marangatú cuando se implemente; CONFIGURACIÓN solo guarda la ruta calculada en CON_CARMAR. Configurable con MARANGATU_ROOT.
  static String get marangatuRoot => Platform.environment['MARANGATU_ROOT'] ?? '/var/lib/firebird/vs_conta/marangatu';

  /// true si el migrador automático de esquema está activo. Default false
  /// (deshabilitado) porque Firebird 2.5 crashea con el DDL masivo de vistas
  /// (§123). Se puede activar por env var MIGRADOR_ACTIVO=true cuando se
  /// reimplemente como CLI separado.
  static bool get migradorActivo =>
      (Platform.environment['MIGRADOR_ACTIVO'] ?? 'false').toLowerCase() == 'true';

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

  /// Hito 3 (migraciones de esquema): carpeta con los scripts numerados
  /// 000N_descripcion.sql. La fuente de verdad de la estructura es esta
  /// carpeta (en git), no el .fdb del modelo.
  static String get migracionesDir =>
      Platform.environment['MIGRACIONES_DIR'] ?? '/opt/apis/migraciones/seguridad';

  /// Respaldo gbak previo a cada migración. La crea deploy.sh si falta.
  static String get backupDir =>
      Platform.environment['BACKUP_DIR'] ?? '/var/lib/firebird/vs_conta/backups';

  static String get gbakPath =>
      Platform.environment['GBAK_PATH'] ?? '/opt/firebird/bin/gbak';

  /// Caché del servidorNro (se lee una sola vez del archivo JSON).
  static int? _servidorNroCache;

  /// Número de servidor único de esta instalación. Se lee de SERVIDOR_CFG
  /// (default: /var/lib/firebird/vs_conta/modelos/config.json) con la
  /// clave "ServidorNro". Se cachea en el primer acceso. Si el archivo
  /// falta, no es JSON, no es un objeto, o "ServidorNro" no es un entero
  /// >= 1, la primera llamada lanza StateError y la operación que la invocó
  /// falla con mensaje claro (fallar rápido, no silencioso).
  static int get servidorNro {
    final int? iCache = _servidorNroCache;
    if (iCache != null) return iCache;

    final String sRuta = Platform.environment['SERVIDOR_CFG'] ??
        '/var/lib/firebird/vs_conta/modelos/config.json';

    final File oArchivo = File(sRuta);
    if (!oArchivo.existsSync()) {
      throw StateError('config.json no encontrado en $sRuta');
    }

    final dynamic oJson;
    try {
      oJson = jsonDecode(oArchivo.readAsStringSync());
    } on FormatException catch (oError) {
      throw StateError('config.json inválido en $sRuta: ${oError.message}');
    }

    if (oJson is! Map) {
      throw StateError('config.json en $sRuta: la raíz debe ser un objeto JSON');
    }

    final dynamic oValor = oJson['ServidorNro'];
    if (oValor is! int || oValor < 1) {
      throw StateError(
        'config.json en $sRuta: "ServidorNro" debe ser un entero >= 1 '
        '(recibido: ${oValor.runtimeType} $oValor)',
      );
    }

    _servidorNroCache = oValor;
    return oValor;
  }

}

