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
/// Hito 3c — la migración es best-effort: un fallo (master ilegible,
/// gbak roto, script con error) queda en el journal y el login SIGUE
/// con la estructura vigente. Lección del 2026-12-11: un master con
/// permisos malos dejó a TODOS los usuarios con 500; eso no puede
/// volver a pasar. Solo la query de usuario y el grabado de tokens
/// siguen siendo error de infra que el login no puede sortear.
class MigradorEsquema {

  /// Fábrica de conexiones, la misma que usa FirebirdAuthService.
  final FirebirdService Function(String sDbPath) crearDb;

  /// Ruta de conexión al modelo, ya prefijada (igual que la del tenant).
  final String rutaMaster;

  MigradorEsquema({required this.crearDb, required this.rutaMaster});

  /// Migraciones en curso por ruta de BD (cola que serializa por ruta).
  final Map<String, Future<void>> _enCurso = {};

  /// Punto de entrada desde el login: deja el tenant al día SI PUEDE.
  /// Corre DESPUÉS de la query de usuario y de verificar la contraseña
  /// (ver FirebirdAuthService.login): llegar acá ya demuestra que la BD
  /// abre y autentica con la estructura vigente — migrar es mejora, no
  /// requisito del login. Hito 3c: cualquier fallo queda en el journal
  /// y el login continúa; nunca más un 500 que deje a todos fuera.
  Future<void> sincronizarTenant(String sRutaTenant) =>
      _conCerrotejo(sRutaTenant, () async {
        // 1. Scripts disponibles (fuente de verdad: el repo, vía git pull).
        final List<ScriptMigracion> lstScripts = _cargarScripts();
        if (lstScripts.isEmpty) return;

        // 2. El modelo se sincroniza con los mismos scripts: así nunca
        //    queda atrás, y los tenants nuevos sembrados desde él nacen
        //    al día. Con su propio cerrojo: dos tenants logueando a la
        //    vez no deben migrar el modelo en paralelo.
        //    Best-effort (hito 3c): el modelo solo hace falta para
        //    sembrar tenants nuevos; que esté roto no puede frenar el
        //    login de los ya existentes.
        try {
          await _conCerrotejo(
              rutaMaster, () => _aplicarPendientes(rutaMaster, lstScripts));
        } catch (oError) {
          print('[MIGRACION] WARNING: el modelo no se pudo sincronizar '
              '($rutaMaster); el login continúa. error=$oError');
        }

        // 3. El tenant. Mismo criterio: el fallo queda en el journal y
        //    el login sigue con la estructura vigente; la próxima sesión
        //    vuelve a intentar. Las rutas que necesiten la estructura
        //    nueva fallarán ellas solas — no la puerta de entrada.
        try {
          await _aplicarPendientes(sRutaTenant, lstScripts);
        } catch (oError) {
          print('[MIGRACION] WARNING: $sRutaTenant quedó sin migrar; el '
              'login continúa con la estructura vigente. error=$oError');
        }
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

    // Migración completa: retener solo los respaldos más recientes de
    // esta BD (los .fbk pesan lo mismo que la BD; sin límite, cada
    // migración suma una copia entera para siempre).
    await _purgarRespaldos('seguridad_${_nombreDesdeRuta(sRuta)}_', 3);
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

    // Antes de lanzar gbak: si muere adentro, el journal igual muestra
    // qué BD y hacia dónde iba (el "respaldo previo" de abajo solo
    // aparece si gbak termina bien).
    print('[MIGRACION] respaldando $sRuta → $sDestino');

    final ProcessResult oResultado;
    try {
      oResultado = await Process.run(
        Config.gbakPath,
        ['-b', sRuta, sDestino],
        environment: {
          'ISC_USER': Config.fbUser,
          'ISC_PASSWORD': Config.fbPassword,
        },
      );
    } on ProcessException catch (oError) {
      // gbak inexistente/ejecutable ≠ "solicitud inválida": es infra.
      // Sin esto subería como ProcessException y la ruta respondería
      // 400 con diagnóstico falso.
      throw FirebirdException(
        'gbak no se pudo ejecutar (${Config.gbakPath}): $oError',
      );
    }
    if (oResultado.exitCode != 0) {
      // El .fbk quedó a medio escribir: no sirve como respaldo y es una
      // trampa en una restauración de emergencia. Fuera.
      try { File(sDestino).deleteSync(); } catch (_) {}
      throw FirebirdException(
        'gbak falló (exit ${oResultado.exitCode})\n'
        'BD: $sRuta\n'
        'DESTINO: $sDestino\n'
        'STDERR: ${oResultado.stderr}',
      );
    }
    print('[MIGRACION] respaldo previo: $sDestino');
  }

  /// Deja como máximo [nMantener] respaldos de la BD indicada (por
  /// prefijo de nombre, p.ej. "seguridad_cluny_") en Config.backupDir.
  /// Los .fbk pesan como la BD completa: sin esto, cada migración suma
  /// una copia entera para siempre. Borra siempre los más viejos.
  static Future<void> _purgarRespaldos(String sPrefijo, int nMantener) async {
    final Directory oDir = Directory(Config.backupDir);
    if (!oDir.existsSync()) return;
    final List<File> lstFbk = oDir
        .listSync()
        .whereType<File>()
        .where((File o) =>
            o.uri.pathSegments.last.startsWith(sPrefijo) &&
            o.uri.pathSegments.last.endsWith('.fbk'))
        .toList();
    if (lstFbk.length <= nMantener) return;
    lstFbk.sort((File a, File b) =>
        b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (int i = nMantener; i < lstFbk.length; i++) {
      try { lstFbk[i].deleteSync(); } catch (_) {}
    }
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
