import 'dart:io';

import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';

/// Un script de migración numerado: migraciones/seguridad/0003_xxx.sql → versión 3.
class ScriptMigracion {
  final int version;
  final File archivo;
  ScriptMigracion(this.version, this.archivo);
}

/// Sincroniza la estructura de la seguridad.fdb de un tenant con la del
/// seguridad_master.fdb, mediante scripts numerados.
///
/// Contrato:
///   * Los scripts viven en el repo (migraciones/seguridad/000N_*.sql,
///     UTF-8) y son la fuente de verdad de la estructura — no el .fdb
///     del modelo, que también se actualiza aplicándolos.
///   * Cada BD lleva su versión en ESQUEMA_VERSION (una fila, ID=1).
///     0001 crea esa tabla y es el "punto de partida": no cambia nada
///     más, solo deja registrada la estructura actual.
///   * Antes de aplicar nada se respalda la BD con gbak.
///   * Cerrojo en memoria por ruta de BD (tenant y modelo incluidos):
///     dos logins simultáneos no pueden lanzar migraciones en paralelo
///     sobre la misma BD.
///
/// Cualquier fallo sube como FirebirdException → el login lo reporta
/// como 500: es un problema de infraestructura, no de credenciales.
class MigradorEsquema {

  /// Fábrica de conexiones, la misma que usa FirebirdAuthService.
  final FirebirdService Function(String sDbPath) crearDb;

  /// Ruta de conexión al modelo, ya prefijada (igual que la del tenant).
  final String rutaMaster;

  MigradorEsquema({required this.crearDb, required this.rutaMaster});

  /// Migraciones en curso por ruta de BD (cola que serializa por ruta).
  final Map<String, Future<void>> _enCurso = {};

  /// Punto de entrada desde el login: garantiza que el tenant esté al día
  /// antes de que la query de usuario toque la BD. Con la BD al día cuesta
  /// dos SELECT livianos a una tabla de una fila (uno acá, otro en el
  /// modelo). Si algo falla, FirebirdException sube y la ruta responde
  /// 500: infra, no credenciales.
  Future<void> sincronizarTenant(String sRutaTenant) =>
      _conCerrotejo(sRutaTenant, () async {
        // 1. Scripts disponibles (fuente de verdad: el repo, vía git pull).
        final List<ScriptMigracion> lstScripts = _cargarScripts();
        if (lstScripts.isEmpty) return;

        // 2. El modelo se sincroniza con los mismos scripts: así nunca
        //    queda atrás, y los tenants nuevos sembrados desde él nacen
        //    al día. Con su propio cerrojo: dos tenants logueando a la
        //    vez no deben migrar el modelo en paralelo.
        await _conCerrotejo(
            rutaMaster, () => _aplicarPendientes(rutaMaster, lstScripts));

        // 3. El tenant.
        await _aplicarPendientes(sRutaTenant, lstScripts);
      });

  /// Serializa [tarea] por ruta de BD. Un fallo de la migración anterior
  /// no envenena la cola: la siguiente vuelve a intentar.
  Future<void> _conCerrotejo(String sRuta, Future<void> Function() tarea) {
    final Future<void> previa = _enCurso[sRuta] ?? Future<void>.value();
    final Future<void> nueva = previa.catchError((_) {}).then((_) => tarea());
    _enCurso[sRuta] = nueva;
    return nueva;
  }

  /// Lee migraciones/seguridad/ y las ordena por versión. Archivos sin
  /// numeración (README.md, etc.) se ignoran.
  List<ScriptMigracion> _cargarScripts() {
    final Directory oDir = Directory(Config.migracionesDir);
    if (!oDir.existsSync()) return const [];
    final List<ScriptMigracion> lst = oDir
        .listSync()
        .whereType<File>()
        .map((File oArchivo) {
          final String sNombre = oArchivo.uri.pathSegments.last;
          final int? nVersion = int.tryParse(sNombre.split('_').first);
          return (nVersion == null)
              ? null
              : ScriptMigracion(nVersion, oArchivo);
        })
        .whereType<ScriptMigracion>()
        .toList();
    lst.sort((a, b) => a.version.compareTo(b.version));
    return lst;
  }

  /// Aplica a [sRuta] los scripts con versión mayor que la suya.
  Future<void> _aplicarPendientes(
    String sRuta,
    List<ScriptMigracion> lstScripts,
  ) async {
    final FirebirdService oDb = crearDb(sRuta);
    final int nActual = await _leerVersion(oDb);
    final List<ScriptMigracion> lstPendientes =
        lstScripts.where((o) => o.version > nActual).toList();
    if (lstPendientes.isEmpty) return;

    // Respaldo previo: si algo sale mal a mitad de script, se restaura.
    await _respaldar(sRuta);

    for (final ScriptMigracion oScript in lstPendientes) {
      await oDb.ejecutarArchivo(oScript.archivo);
      await oDb.execute(
        'UPDATE ESQUEMA_VERSION '
        "SET VERSION = ${oScript.version}, ACTUALIZADO = CURRENT_TIMESTAMP "
        'WHERE ID = 1',
      );
      print('[MIGRACION] $sRuta → v${oScript.version} '
          '(${oScript.archivo.uri.pathSegments.last})');
    }
  }

  /// Versión registrada en la BD. 0 si aún no tiene la tabla: Firebird
  /// 2.5 no tiene "IF EXISTS", y un error al consultarla solo significa
  /// "todavía está en cero" (el 0001 la crea).
  Future<int> _leerVersion(FirebirdService oDb) async {
    try {
      final List<Map<String, dynamic>> lstFilas = await oDb.query(
        'SELECT VERSION FROM ESQUEMA_VERSION WHERE ID = 1',
      );
      if (lstFilas.isEmpty) return 0;
      return (lstFilas.first['version'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// gbak de la BD antes de migrar. Se conecta igual que isql (con el
  /// prefijo de conexión que ya trae la ruta) y autentica por variables
  /// de entorno, para no exponer la contraseña en la línea de comandos.
  Future<void> _respaldar(String sRuta) async {
    final DateTime dAhora = DateTime.now();
    final String sSello =
        '${dAhora.year}${_d2(dAhora.month)}${_d2(dAhora.day)}'
        '_${_d2(dAhora.hour)}${_d2(dAhora.minute)}${_d2(dAhora.second)}';
    final String sDestino =
        '${Config.backupDir}/seguridad_${_nombreDesdeRuta(sRuta)}_$sSello.fbk';

    final ProcessResult oResultado = await Process.run(
      Config.gbakPath,
      ['-b', sRuta, sDestino],
      environment: {
        'ISC_USER': Config.fbUser,
        'ISC_PASSWORD': Config.fbPassword,
      },
    );
    if (oResultado.exitCode != 0) {
      throw FirebirdException(
        'gbak falló (exit ${oResultado.exitCode})\n'
        'STDERR: ${oResultado.stderr}',
      );
    }
    print('[MIGRACION] respaldo previo: $sDestino');
  }

  /// ".../databases/cluny/seguridad.fdb" → "cluny" (para nombrar el
  /// respaldo); cualquier otra ruta (el modelo) → "master".
  static String _nombreDesdeRuta(String sRuta) {
    final List<String> lstPartes = sRuta.split('/');
    for (int i = 0; i < lstPartes.length - 1; i++) {
      if (lstPartes[i + 1] == 'seguridad.fdb') return lstPartes[i];
    }
    return 'master';
  }

  static String _d2(int n) => n.toString().padLeft(2, '0');
}
