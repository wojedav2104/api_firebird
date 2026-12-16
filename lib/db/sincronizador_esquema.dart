import 'dart:io';

import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';


class SolicitudSincronizacion {
  final String rutaMaestra;
  final String rutaDestino;
  final String prefijoBackup;
  final bool bestEffort;

  const SolicitudSincronizacion({
    required this.rutaMaestra,
    required this.rutaDestino,
    required this.prefijoBackup,
    this.bestEffort = false,
  });
}

/// Motor de sincronización integral de esquemas y datos semilla para Firebird 2.5.9.
/// Orden: Dominios -> Excepciones -> Generadores -> UDFs -> Tablas (sin/con FK)
/// -> FKs/Índices -> Vistas -> Procedimientos almacenados -> Triggers -> Semillas -> VERSION.
class SincronizadorEsquema {
  final FirebirdService Function(String sDbPath) crearDb;

  SincronizadorEsquema({required this.crearDb});

  final Map<String, Future<void>> _enCurso = <String, Future<void>>{};
  final Map<String, String> _versionesAlDia = <String, String>{};

  Future<void> sincronizar(SolicitudSincronizacion oReq) {
    // MIGRADOR DESHABILITADO por flag (§123, §125). Default false: Firebird 2.5
    // crashea al ejecutar ~12 CREATE OR ALTER VIEW en secuencia, y el crash
    // tumba toda la API. Reversible sin recompilar: MIGRADOR_ACTIVO=true en
    // /etc/dart-api/env + systemctl restart dart_api.
    if (!Config.migradorActivo) return Future<void>.value();
    return _conCerrojo(oReq.rutaDestino, () async {
      try {
        final FirebirdService oDbMaster = crearDb(oReq.rutaMaestra);

        final String sVerMaster = await _leerVerNumero(oDbMaster);
        if (sVerMaster.isEmpty) return;

        if (_versionesAlDia[oReq.rutaDestino] == sVerMaster) return;

        final FirebirdService oDbDestino = crearDb(oReq.rutaDestino);
        final String sVerDestino = await _leerVerNumero(oDbDestino);

        if (sVerDestino.isNotEmpty && sVerDestino.compareTo(sVerMaster) >= 0) {
          _versionesAlDia[oReq.rutaDestino] = sVerMaster;
          return;
        }

        final List<String> lstDdl =
            await _construirDdlOrdenado(oDbMaster, oDbDestino);
        final List<_InsercionSemilla> lstSemillas =
            await _construirSemillas(oDbMaster, oDbDestino);

        if (lstDdl.isNotEmpty || lstSemillas.isNotEmpty) {
          await _respaldar(oReq.rutaDestino, oReq.prefijoBackup);

          for (final String sDdl in lstDdl) {
stderr.writeln('[SYNC DDL] $sDdl');
            await oDbDestino.execute(sDdl);
          }

          for (final _InsercionSemilla oSemilla in lstSemillas) {
            await _aplicarInsercionesTolerandoDuplicados(oDbDestino, oSemilla);
          }
        }

        await _guardarVerNumero(oDbDestino, sVerMaster);
        _versionesAlDia[oReq.rutaDestino] = sVerMaster;
      } catch (oError) {
        _versionesAlDia.remove(oReq.rutaDestino);
        stderr.writeln(
          '[SYNC] ERROR en ${oReq.rutaDestino} (maestra=${oReq.rutaMaestra}): $oError',
        );
        if (!oReq.bestEffort) rethrow;
      }
    });
  }

  void invalidarCache(String sRutaDestino) {
    _versionesAlDia.remove(sRutaDestino);
  }

  Future<void> _conCerrojo(
    String sClave,
    Future<void> Function() tarea,
  ) {
    final Future<void> previa = _enCurso[sClave] ?? Future<void>.value();
    final Future<void> actual =
        previa.catchError((Object _) {}).then((_) => tarea());
    _enCurso[sClave] = actual;
    return actual;
  }

  Future<String> _leerVerNumero(FirebirdService oDb) async {
    try {
      final List<Map<String, dynamic>> filas =
          await oDb.query('SELECT FIRST 1 VER_NUMERO FROM VERSION');
      if (filas.isEmpty) return '';
      return (filas.first['ver_numero'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  Future<void> _guardarVerNumero(FirebirdService oDb, String sVersion) async {
    final String sEsc = FirebirdService.escape(sVersion);
    final List<Map<String, dynamic>> filas =
        await oDb.query('SELECT COUNT(*) AS CANT FROM VERSION');
    final int nCant =
        filas.isEmpty ? 0 : ((filas.first['cant'] as num?)?.toInt() ?? 0);
    if (nCant == 0) {
      await oDb.execute('INSERT INTO VERSION (VER_NUMERO) VALUES ($sEsc)');
    } else {
      await oDb.execute('UPDATE VERSION SET VER_NUMERO = $sEsc');
    }
  }

  Future<List<String>> _construirDdlOrdenado(
    FirebirdService oMaster,
    FirebirdService oDestino,
  ) async {
    final List<String> lstDdl = <String>[];

    // 1. Dominios
    final Map<String, _DominioMeta> domMaster = await _leerDominios(oMaster);
    final Set<String> domDest = (await _leerDominios(oDestino)).keys.toSet();
    for (final MapEntry<String, _DominioMeta> entry in domMaster.entries) {
      if (!domDest.contains(entry.key)) {
        lstDdl.add(entry.value.ddlCreate());
      }
    }

    // 2. Excepciones
    final Map<String, String> excMaster = await _leerExcepciones(oMaster);
    final Map<String, String> excDest = await _leerExcepciones(oDestino);
    for (final MapEntry<String, String> entry in excMaster.entries) {
      if (!excDest.containsKey(entry.key)) {
        lstDdl.add(
          'CREATE EXCEPTION ${entry.key} ${FirebirdService.escape(entry.value)}',
        );
      } else if (excDest[entry.key] != entry.value) {
        lstDdl.add(
          'ALTER EXCEPTION ${entry.key} ${FirebirdService.escape(entry.value)}',
        );
      }
    }

    // 3. Generadores
    final Set<String> genMaster = await _leerGeneradores(oMaster);
    final Set<String> genDest = await _leerGeneradores(oDestino);
    for (final String sGen in genMaster.difference(genDest)) {
      lstDdl.add('CREATE GENERATOR $sGen');
    }

    // 4. Funciones externas (UDFs)
    final Map<String, _UdfMeta> udfMaster = await _leerFuncionesExternas(oMaster);
    final Set<String> udfDest = (await _leerFuncionesExternas(oDestino)).keys.toSet();
    for (final MapEntry<String, _UdfMeta> entry in udfMaster.entries) {
      if (!udfDest.contains(entry.key)) {
        final String? sDdl = entry.value.ddlDeclare();
        if (sDdl != null) lstDdl.add(sDdl);
      }
    }

    // 5. Tablas (primero sin FK, luego con FK en orden topológico)
    final Map<String, List<_ColumnaTablaMeta>> tblMaster =
        await _leerColumnasTablas(oMaster);
    final Map<String, List<_ColumnaTablaMeta>> tblDest =
        await _leerColumnasTablas(oDestino);
    final Map<String, List<_FkMeta>> fksMaster = await _leerForeignKeys(oMaster);

    final List<String> tablasFaltantes = tblMaster.keys
        .where((String sTabla) => !tblDest.containsKey(sTabla))
        .toList();

    final List<String> tablasSinFk = tablasFaltantes
        .where(
          (String sTabla) => (fksMaster[sTabla] ?? const <_FkMeta>[]).isEmpty,
        )
        .toList();

    final List<String> tablasConFk = tablasFaltantes
        .where(
          (String sTabla) => (fksMaster[sTabla] ?? const <_FkMeta>[]).isNotEmpty,
        )
        .toList();

    final Set<String> tablasDisponibles = {...tblDest.keys};

    for (final String sTabla in tablasSinFk) {
      lstDdl.add(_ddlCrearTabla(sTabla, tblMaster[sTabla]!));
      tablasDisponibles.add(sTabla);
    }

    final List<String> ordenadasConFk = _ordenarTablasPorFk(
      tablasConFk,
      fksMaster,
      tablasDisponibles,
    );
    for (final String sTabla in ordenadasConFk) {
      lstDdl.add(_ddlCrearTabla(sTabla, tblMaster[sTabla]!));
      tablasDisponibles.add(sTabla);
    }

    // Columnas faltantes en tablas existentes
    for (final MapEntry<String, List<_ColumnaTablaMeta>> entry
        in tblMaster.entries) {
      final String sTabla = entry.key;
      if (!tblDest.containsKey(sTabla)) continue;
      final Set<String> colsExistentes =
          tblDest[sTabla]!.map((_ColumnaTablaMeta c) => c.nombre).toSet();
      for (final _ColumnaTablaMeta col in entry.value) {
        if (!colsExistentes.contains(col.nombre)) {
          lstDdl.add('ALTER TABLE $sTabla ADD ${col.definicionColumna()}');
        }
      }
    }

    // 6. Foreign keys e índices secundarios
    final Set<String> fksDest = (await _leerForeignKeys(oDestino))
        .values
        .expand((List<_FkMeta> lista) => lista)
        .map((_FkMeta fk) => fk.claveComparacion)
        .toSet();

    for (final MapEntry<String, List<_FkMeta>> entry in fksMaster.entries) {
      for (final _FkMeta fk in entry.value) {
        if (!fksDest.contains(fk.claveComparacion) &&
            tablasDisponibles.contains(fk.tablaOrigen) &&
            tablasDisponibles.contains(fk.tablaReferenciada)) {
          lstDdl.add(fk.ddlAddConstraint());
        }
      }
    }

    final Map<String, _IndiceMeta> idxMaster = await _leerIndices(oMaster);
    final Set<String> idxDest = (await _leerIndices(oDestino)).keys.toSet();
    for (final MapEntry<String, _IndiceMeta> entry in idxMaster.entries) {
      if (!idxDest.contains(entry.key) &&
          tablasDisponibles.contains(entry.value.tabla)) {
        lstDdl.add(entry.value.ddlCreate());
      }
    }

    // 7. Vistas
    final Map<String, String> vistasMaster = await _leerVistas(oMaster);
    final Set<String> vistasDest = (await _leerVistas(oDestino)).keys.toSet();
    for (final MapEntry<String, String> entry in vistasMaster.entries) {
      if (!vistasDest.contains(entry.key)) {
        lstDdl.add('CREATE VIEW ${entry.key} AS ${entry.value}');
      } else {
        lstDdl.add('CREATE OR ALTER VIEW ${entry.key} AS ${entry.value}');
      }
    }

    // 8. Procedimientos almacenados — DESHABILITADO
    // Motivo: el DDL de un procedimiento en Firebird necesita:
    //   a) SET TERM ^; ... SET TERM ; ^  (por los ';' internos del cuerpo)
    //   b) La lista de parámetros reconstruida desde RDB$PROCEDURE_PARAMETERS
    // Sin ambas cosas, isql rompe el CREATE en el primer ';' del cuerpo.
    // Los procedimientos ya existen en la BD destino (se crearon con la BD).
    // El migrador los dejará fuera hasta que se implemente el manejo completo
    // (o hasta que llegue el sistema de migraciones versionadas, §63).
    // TODO(migrador): reimplementar con SET TERM + parámetros.

    // 9. Triggers — DESHABILITADO (mismo motivo que los procedimientos).
    // TODO(migrador): reimplementar con SET TERM + cuerpo completo.

    return lstDdl;

  }

  List<String> _ordenarTablasPorFk(
    List<String> pendientes,
    Map<String, List<_FkMeta>> fksPorTabla,
    Set<String> yaDisponibles,
  ) {
    final List<String> resultado = <String>[];
    final List<String> restantes = List<String>.from(pendientes);
    final Set<String> simuladas = Set<String>.from(yaDisponibles);

    while (restantes.isNotEmpty) {
      final List<String> listasAhora = <String>[];
      final List<String> aunPendientes = <String>[];

      for (final String sTabla in restantes) {
        final List<_FkMeta> fks = fksPorTabla[sTabla] ?? const <_FkMeta>[];
        final bool depsListas = fks.every(
          (_FkMeta fk) =>
              fk.tablaReferenciada == sTabla ||
              simuladas.contains(fk.tablaReferenciada),
        );
        if (depsListas) {
          listasAhora.add(sTabla);
        } else {
          aunPendientes.add(sTabla);
        }
      }

      if (listasAhora.isEmpty) {
        resultado.addAll(aunPendientes);
        break;
      }

      resultado.addAll(listasAhora);
      simuladas.addAll(listasAhora);
      restantes
        ..clear()
        ..addAll(aunPendientes);
    }

    return resultado;
  }

  String _ddlCrearTabla(String sTabla, List<_ColumnaTablaMeta> columnas) {
    final String sCols =
        columnas.map((_ColumnaTablaMeta c) => c.definicionColumna()).join(', ');
    return 'CREATE TABLE $sTabla ($sCols)';
  }

  Future<List<_InsercionSemilla>> _construirSemillas(
    FirebirdService oMaster,
    FirebirdService oDestino,
  ) async {
    final Map<String, List<_ColumnaTablaMeta>> tblMaster =
        await _leerColumnasTablas(oMaster);
    final Map<String, List<_ColumnaTablaMeta>> tblDest =
        await _leerColumnasTablas(oDestino);

    final List<_InsercionSemilla> semillas = <_InsercionSemilla>[];

    for (final MapEntry<String, List<_ColumnaTablaMeta>> entry
        in tblMaster.entries) {
      final String sTabla = entry.key;
      if (sTabla == 'VERSION') continue;
      if (!tblDest.containsKey(sTabla)) continue;

      final Set<String> colsDest =
          tblDest[sTabla]!.map((_ColumnaTablaMeta c) => c.nombre).toSet();
      final List<String> colsComunes = entry.value
          .map((_ColumnaTablaMeta c) => c.nombre)
          .where((String sCol) => colsDest.contains(sCol))
          .toList();

      if (colsComunes.isEmpty) continue;

      final String sListaCols = colsComunes.join(', ');
      final List<Map<String, dynamic>> filasMaster =
          await oMaster.query('SELECT $sListaCols FROM $sTabla');
      if (filasMaster.isEmpty) continue;

      final List<String> inserts = <String>[];
      for (final Map<String, dynamic> fila in filasMaster) {
        final List<String> vals = colsComunes.map((String sCol) {
          final dynamic val = fila[sCol.toLowerCase()];
          return FirebirdService.escape(val);
        }).toList();
        inserts.add(
          'INSERT INTO $sTabla ($sListaCols) VALUES (${vals.join(', ')})',
        );
      }

      semillas.add(_InsercionSemilla(tabla: sTabla, sentenciasInsert: inserts));
    }

    return semillas;
  }

  Future<void> _aplicarInsercionesTolerandoDuplicados(
    FirebirdService oDestino,
    _InsercionSemilla oSemilla,
  ) async {
    for (final String sInsert in oSemilla.sentenciasInsert) {
      try {
        await oDestino.execute(sInsert);
      } on FirebirdException catch (oError) {
        if (_esErrorDuplicado(oError.message)) {
          continue;
        }
        rethrow;
      }
    }
  }

  bool _esErrorDuplicado(String sMensaje) {
    final String sUpper = sMensaje.toUpperCase();
    return sUpper.contains('VIOLATION OF PRIMARY OR UNIQUE KEY') ||
        sUpper.contains('UNIQUE KEY') ||
        sUpper.contains('PRIMARY KEY') ||
        sUpper.contains('23000') ||
        sUpper.contains('23505') ||
        sUpper.contains('ATTEMPT TO STORE DUPLICATE VALUE');
  }

  Future<Map<String, _DominioMeta>> _leerDominios(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT '
        'TRIM(RDB\$FIELD_NAME) AS DOM_NAME, '
        'RDB\$FIELD_TYPE AS FLD_TYPE, '
        'COALESCE(RDB\$FIELD_SUB_TYPE, 0) AS FLD_SUB, '
        'COALESCE(RDB\$FIELD_LENGTH, 0) AS FLD_LEN, '
        'COALESCE(RDB\$FIELD_PRECISION, 0) AS FLD_PREC, '
        'COALESCE(RDB\$FIELD_SCALE, 0) AS FLD_SCALE, '
        'COALESCE(RDB\$NULL_FLAG, 0) AS NOT_NULL '
      'FROM RDB\$FIELDS '
      "WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0 AND RDB\$FIELD_NAME NOT STARTING WITH 'RDB\$'",
    );

    final Map<String, _DominioMeta> map = <String, _DominioMeta>{};
    for (final Map<String, dynamic> r in filas) {
      final String sNombre = (r['dom_name'] ?? '').toString().trim();
      if (sNombre.isEmpty) continue;
      map[sNombre] = _DominioMeta(
        nombre   : sNombre,
        tipo     : (r['fld_type'] as num).toInt(),
        subTipo  : (r['fld_sub'] as num).toInt(),
        longitud : (r['fld_len'] as num).toInt(),
        precision: (r['fld_prec'] as num).toInt(),
        escala   : (r['fld_scale'] as num).toInt(),
        notNull  : (r['not_null'] as num).toInt() == 1,
      );
    }
    return map;
  }

  Future<Map<String, String>> _leerExcepciones(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$EXCEPTION_NAME) AS EXC_NAME, '
      'COALESCE(RDB\$MESSAGE, \'\') AS EXC_MSG '
      'FROM RDB\$EXCEPTIONS WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0',
    );
    final Map<String, String> map = <String, String>{};
    for (final Map<String, dynamic> r in filas) {
      final String sNombre = (r['exc_name'] ?? '').toString().trim();
      if (sNombre.isEmpty) continue;
      map[sNombre] = (r['exc_msg'] ?? '').toString().trim();
    }
    return map;
  }

  Future<Set<String>> _leerGeneradores(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$GENERATOR_NAME) AS GEN_NAME '
      'FROM RDB\$GENERATORS WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0',
    );
    return filas
        .map((Map<String, dynamic> r) => (r['gen_name'] ?? '').toString().trim())
        .where((String s) => s.isNotEmpty)
        .toSet();
  }

  Future<Map<String, _UdfMeta>> _leerFuncionesExternas(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$FUNCTION_NAME) AS FN_NAME, '
      'COALESCE(TRIM(RDB\$MODULE_NAME), \'\') AS MOD_NAME, '
      'COALESCE(TRIM(RDB\$ENTRYPOINT), \'\') AS ENTRY_PT, '
      'COALESCE(RDB\$RETURN_ARGUMENT, 0) AS RET_ARG '
      'FROM RDB\$FUNCTIONS WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0',
    );
    final Map<String, _UdfMeta> map = <String, _UdfMeta>{};
    for (final Map<String, dynamic> r in filas) {
      final String sNombre = (r['fn_name'] ?? '').toString().trim();
      final String sModulo = (r['mod_name'] ?? '').toString().trim();
      final String sEntry = (r['entry_pt'] ?? '').toString().trim();
      if (sNombre.isEmpty || sModulo.isEmpty || sEntry.isEmpty) continue;
      map[sNombre] = _UdfMeta(
        nombre    : sNombre,
        modulo    : sModulo,
        entryPoint: sEntry,
        retArg    : (r['ret_arg'] as num).toInt(),
      );
    }
    return map;
  }

  Future<Map<String, List<_ColumnaTablaMeta>>> _leerColumnasTablas(
    FirebirdService oDb,
  ) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT '
        'TRIM(rf.RDB\$RELATION_NAME) AS TBL_NAME, '
        'TRIM(rf.RDB\$FIELD_NAME) AS COL_NAME, '
        'TRIM(rf.RDB\$FIELD_SOURCE) AS DOM_NAME, '
        'f.RDB\$FIELD_TYPE AS FLD_TYPE, '
        'COALESCE(f.RDB\$FIELD_SUB_TYPE, 0) AS FLD_SUB, '
        'COALESCE(f.RDB\$FIELD_LENGTH, 0) AS FLD_LEN, '
        'COALESCE(f.RDB\$FIELD_PRECISION, 0) AS FLD_PREC, '
        'COALESCE(f.RDB\$FIELD_SCALE, 0) AS FLD_SCALE, '
        'COALESCE(rf.RDB\$NULL_FLAG, 0) AS COL_NOT_NULL '
      'FROM RDB\$RELATIONS r '
      'JOIN RDB\$RELATION_FIELDS rf ON rf.RDB\$RELATION_NAME = r.RDB\$RELATION_NAME '
      'JOIN RDB\$FIELDS f ON f.RDB\$FIELD_NAME = rf.RDB\$FIELD_SOURCE '
      'WHERE COALESCE(r.RDB\$SYSTEM_FLAG, 0) = 0 AND r.RDB\$VIEW_BLR IS NULL '
      'ORDER BY rf.RDB\$RELATION_NAME, rf.RDB\$FIELD_POSITION',
    );

    final Map<String, List<_ColumnaTablaMeta>> res = <String, List<_ColumnaTablaMeta>>{};
    for (final Map<String, dynamic> r in filas) {
      final String sTabla = (r['tbl_name'] ?? '').toString().trim();
      final String sCol = (r['col_name'] ?? '').toString().trim();
      final String sDom = (r['dom_name'] ?? '').toString().trim();
      if (sTabla.isEmpty || sCol.isEmpty) continue;

      res.putIfAbsent(sTabla, () => <_ColumnaTablaMeta>[]).add(
            _ColumnaTablaMeta(
              nombre    : sCol,
              dominio   : sDom,
              tipo      : (r['fld_type'] as num).toInt(),
              subTipo   : (r['fld_sub'] as num).toInt(),
              longitud  : (r['fld_len'] as num).toInt(),
              precision : (r['fld_prec'] as num).toInt(),
              escala    : (r['fld_scale'] as num).toInt(),
              colNotNull: (r['col_not_null'] as num).toInt() == 1,
            ),
          );
    }
    return res;
  }

  Future<Map<String, List<_FkMeta>>> _leerForeignKeys(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT '
        'TRIM(rc.RDB\$CONSTRAINT_NAME) AS FK_NAME, '
        'TRIM(rc.RDB\$RELATION_NAME) AS TBL_ORIG, '
        'TRIM(s.RDB\$FIELD_NAME) AS COL_ORIG, '
        'TRIM(refc.RDB\$CONST_NAME_UQ) AS UK_NAME, '
        'TRIM(rc2.RDB\$RELATION_NAME) AS TBL_REF, '
        'TRIM(s2.RDB\$FIELD_NAME) AS COL_REF '
      'FROM RDB\$RELATION_CONSTRAINTS rc '
      'JOIN RDB\$REF_CONSTRAINTS refc ON refc.RDB\$CONSTRAINT_NAME = rc.RDB\$CONSTRAINT_NAME '
      'JOIN RDB\$RELATION_CONSTRAINTS rc2 ON rc2.RDB\$CONSTRAINT_NAME = refc.RDB\$CONST_NAME_UQ '
      'JOIN RDB\$INDEX_SEGMENTS s ON s.RDB\$INDEX_NAME = rc.RDB\$INDEX_NAME '
      'JOIN RDB\$INDEX_SEGMENTS s2 ON s2.RDB\$INDEX_NAME = rc2.RDB\$INDEX_NAME '
        'AND s2.RDB\$FIELD_POSITION = s.RDB\$FIELD_POSITION '
      "WHERE rc.RDB\$CONSTRAINT_TYPE = 'FOREIGN KEY' "
      'ORDER BY rc.RDB\$CONSTRAINT_NAME, s.RDB\$FIELD_POSITION',
    );

    final Map<String, _FkMeta> agrupadas = <String, _FkMeta>{};
    for (final Map<String, dynamic> r in filas) {
      final String sFk = (r['fk_name'] ?? '').toString().trim();
      final String sOrig = (r['tbl_orig'] ?? '').toString().trim();
      final String sColOrig = (r['col_orig'] ?? '').toString().trim();
      final String sRef = (r['tbl_ref'] ?? '').toString().trim();
      final String sColRef = (r['col_ref'] ?? '').toString().trim();
      if (sFk.isEmpty || sOrig.isEmpty || sRef.isEmpty) continue;

      final _FkMeta fk = agrupadas.putIfAbsent(
        sFk,
        () => _FkMeta(
          nombre           : sFk,
          tablaOrigen      : sOrig,
          tablaReferenciada: sRef,
        ),
      );
      if (!fk.columnasOrigen.contains(sColOrig)) fk.columnasOrigen.add(sColOrig);
      if (!fk.columnasReferenciadas.contains(sColRef)) {
        fk.columnasReferenciadas.add(sColRef);
      }
    }

    final Map<String, List<_FkMeta>> porTabla = <String, List<_FkMeta>>{};
    for (final _FkMeta fk in agrupadas.values) {
      porTabla.putIfAbsent(fk.tablaOrigen, () => <_FkMeta>[]).add(fk);
    }
    return porTabla;
  }

  Future<Map<String, _IndiceMeta>> _leerIndices(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT '
        'TRIM(i.RDB\$INDEX_NAME) AS IDX_NAME, '
        'TRIM(i.RDB\$RELATION_NAME) AS TBL_NAME, '
        'COALESCE(i.RDB\$UNIQUE_FLAG, 0) AS IS_UNQ, '
        'TRIM(s.RDB\$FIELD_NAME) AS COL_NAME '
      'FROM RDB\$INDICES i '
      'JOIN RDB\$INDEX_SEGMENTS s ON s.RDB\$INDEX_NAME = i.RDB\$INDEX_NAME '
      'WHERE COALESCE(i.RDB\$SYSTEM_FLAG, 0) = 0 '
        "AND i.RDB\$INDEX_NAME NOT STARTING WITH 'RDB\$' "
      'ORDER BY i.RDB\$INDEX_NAME, s.RDB\$FIELD_POSITION',
    );

    final Map<String, _IndiceMeta> map = <String, _IndiceMeta>{};
    for (final Map<String, dynamic> r in filas) {
      final String sIdx = (r['idx_name'] ?? '').toString().trim();
      final String sTbl = (r['tbl_name'] ?? '').toString().trim();
      final String sCol = (r['col_name'] ?? '').toString().trim();
      final bool bUnq = (r['is_unq'] as num).toInt() == 1;
      if (sIdx.isEmpty || sTbl.isEmpty || sCol.isEmpty) continue;
      map
          .putIfAbsent(
            sIdx,
            () => _IndiceMeta(nombre: sIdx, tabla: sTbl, unico: bUnq),
          )
          .columnas
          .add(sCol);
    }
    return map;
  }

  Future<Map<String, String>> _leerVistas(FirebirdService oDb) async {
    // 1. Solo los nombres (sin BLOB).
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$RELATION_NAME) AS VIEW_NAME '
      'FROM RDB\$RELATIONS '
      'WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0 AND RDB\$VIEW_BLR IS NOT NULL',
    );
    final List<String> lstNombres = filas
        .map((Map<String, dynamic> r) => (r['view_name'] ?? '').toString().trim())
        .where((String s) => s.isNotEmpty)
        .toList();

    // 2. Source de cada vista con queryRaw (BLOB multilínea).
    final Map<String, String> map = <String, String>{};
    for (final String sNombre in lstNombres) {
      final String sSql =
          "SELECT CAST(RDB\$VIEW_SOURCE AS VARCHAR(32000)) FROM RDB\$RELATIONS "
          "WHERE RDB\$RELATION_NAME = '${sNombre.replaceAll("'", "''")}'";
      final String sSrc = (await oDb.queryRaw(sSql)).trim();
      if (sSrc.isNotEmpty) {
        map[sNombre] = sSrc;
      }
    }
    return map;
  }

  Future<List<_ProcMeta>> _leerProcedimientos(FirebirdService oDb) async {
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$PROCEDURE_NAME) AS PROC_NAME '
      'FROM RDB\$PROCEDURES WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0',
    );
    final List<_ProcMeta> lista = <_ProcMeta>[];
    for (final Map<String, dynamic> r in filas) {
      final String sNombre = (r['proc_name'] ?? '').toString().trim();
      if (sNombre.isEmpty) continue;
      final String sSql =
          "SELECT CAST(RDB\$PROCEDURE_SOURCE AS VARCHAR(32000)) FROM RDB\$PROCEDURES "
          "WHERE RDB\$PROCEDURE_NAME = '${sNombre.replaceAll("'", "''")}'";
      final String sSrc = (await oDb.queryRaw(sSql)).trim();
      if (sSrc.isNotEmpty) {
        lista.add(_ProcMeta(nombre: sNombre, cuerpo: sSrc));
      }
    }
    return lista;
  }

  Future<List<_TriggerMeta>> _leerTriggers(FirebirdService oDb) async {
    // 1. Metadata escalar (sin BLOB).
    final List<Map<String, dynamic>> filas = await oDb.query(
      'SELECT TRIM(RDB\$TRIGGER_NAME) AS TRG_NAME, '
      'TRIM(RDB\$RELATION_NAME) AS TBL_NAME, '
      'COALESCE(RDB\$TRIGGER_TYPE, 0) AS TRG_TYPE, '
      'COALESCE(RDB\$TRIGGER_SEQUENCE, 0) AS TRG_SEQ, '
      'COALESCE(RDB\$TRIGGER_INACTIVE, 0) AS TRG_INACT '
      'FROM RDB\$TRIGGERS '
      'WHERE COALESCE(RDB\$SYSTEM_FLAG, 0) = 0 AND RDB\$TRIGGER_SOURCE IS NOT NULL '
      'ORDER BY RDB\$TRIGGER_SEQUENCE, RDB\$TRIGGER_NAME',
    );

    // 2. Source de cada trigger con queryRaw.
    final List<_TriggerMeta> lista = <_TriggerMeta>[];
    for (final Map<String, dynamic> r in filas) {
      final String sNombre = (r['trg_name'] ?? '').toString().trim();
      final String sTabla = (r['tbl_name'] ?? '').toString().trim();
      if (sNombre.isEmpty || sTabla.isEmpty) continue;
      final String sSql =
          "SELECT CAST(RDB\$TRIGGER_SOURCE AS VARCHAR(32000)) FROM RDB\$TRIGGERS "
          "WHERE RDB\$TRIGGER_NAME = '${sNombre.replaceAll("'", "''")}'";
      final String sSrc = (await oDb.queryRaw(sSql)).trim();
      if (sSrc.isEmpty) continue;
      lista.add(
        _TriggerMeta(
          nombre   : sNombre,
          tabla    : sTabla,
          tipo     : (r['trg_type'] as num).toInt(),
          secuencia: (r['trg_seq'] as num).toInt(),
          inactivo : (r['trg_inact'] as num).toInt() != 0,
          cuerpo   : sSrc,
        ),
      );
    }
    return lista;
  }

  Future<void> _respaldar(String sRuta, String sPrefijo) async {
    final DateTime d = DateTime.now();
    final String sSello =
        '${d.year}${_d2(d.month)}${_d2(d.day)}_${_d2(d.hour)}${_d2(d.minute)}${_d2(d.second)}';
    final String sDestino = '${Config.backupDir}/${sPrefijo}_$sSello.fbk';

    final ProcessResult res = await Process.run(
      Config.gbakPath,
      <String>['-b', sRuta, sDestino],
      environment: <String, String>{
        'ISC_USER': Config.fbUser,
        'ISC_PASSWORD': Config.fbPassword,
      },
    );
    if (res.exitCode != 0) {
      try {
        File(sDestino).deleteSync();
      } catch (_) {}
      throw FirebirdException('gbak falló (exit ${res.exitCode}): ${res.stderr}');
    }
  }

  static String _d2(int n) => n.toString().padLeft(2, '0');
}

String _tipoSqlFirebird({
  required int tipo,
  required int subTipo,
  required int longitud,
  required int precision,
  required int escala,
}) {
  switch (tipo) {
    case 7:
      return escala < 0 ? 'NUMERIC($precision, ${-escala})' : 'SMALLINT';
    case 8:
      return escala < 0 ? 'NUMERIC($precision, ${-escala})' : 'INTEGER';
    case 16:
      return escala < 0 ? 'NUMERIC($precision, ${-escala})' : 'BIGINT';
    case 10:
      return 'FLOAT';
    case 27:
      return 'DOUBLE PRECISION';
    case 12:
      return 'DATE';
    case 13:
      return 'TIME';
    case 35:
      return 'TIMESTAMP';
    case 14:
      return 'CHAR($longitud)';
    case 37:
      return 'VARCHAR($longitud)';
    case 261:
      return subTipo == 1 ? 'BLOB SUB_TYPE TEXT' : 'BLOB';
    default:
      return 'VARCHAR($longitud)';
  }
}

class _DominioMeta {
  final String nombre;
  final int tipo;
  final int subTipo;
  final int longitud;
  final int precision;
  final int escala;
  final bool notNull;

  _DominioMeta({
    required this.nombre,
    required this.tipo,
    required this.subTipo,
    required this.longitud,
    required this.precision,
    required this.escala,
    required this.notNull,
  });

  String ddlCreate() {
    final String sTipo = _tipoSqlFirebird(
      tipo     : tipo,
      subTipo  : subTipo,
      longitud : longitud,
      precision: precision,
      escala   : escala,
    );
    final String sNull = notNull ? ' NOT NULL' : '';
    return 'CREATE DOMAIN $nombre AS $sTipo$sNull';
  }
}

class _UdfMeta {
  final String nombre;
  final String modulo;
  final String entryPoint;
  final int retArg;

  _UdfMeta({
    required this.nombre,
    required this.modulo,
    required this.entryPoint,
    required this.retArg,
  });

  String? ddlDeclare() {
    if (retArg != 0) return null;
    return 'DECLARE EXTERNAL FUNCTION $nombre '
        'RETURNS INTEGER BY VALUE '
        'ENTRY_POINT ${FirebirdService.escape(entryPoint)} '
        'MODULE_NAME ${FirebirdService.escape(modulo)}';
  }
}

class _ColumnaTablaMeta {
  final String nombre;
  final String dominio;
  final int tipo;
  final int subTipo;
  final int longitud;
  final int precision;
  final int escala;
  final bool colNotNull;

  _ColumnaTablaMeta({
    required this.nombre,
    required this.dominio,
    required this.tipo,
    required this.subTipo,
    required this.longitud,
    required this.precision,
    required this.escala,
    required this.colNotNull,
  });

  String definicionColumna() {
    final String sTipoBase = dominio.isNotEmpty && !dominio.startsWith('RDB\$')
        ? dominio
        : _tipoSqlFirebird(
            tipo     : tipo,
            subTipo  : subTipo,
            longitud : longitud,
            precision: precision,
            escala   : escala,
          );
    final String sNull = colNotNull ? ' NOT NULL' : '';
    return '$nombre $sTipoBase$sNull';
  }
}

class _FkMeta {
  final String nombre;
  final String tablaOrigen;
  final String tablaReferenciada;
  final List<String> columnasOrigen = <String>[];
  final List<String> columnasReferenciadas = <String>[];

  _FkMeta({
    required this.nombre,
    required this.tablaOrigen,
    required this.tablaReferenciada,
  });

  String get claveComparacion =>
      '$tablaOrigen(${columnasOrigen.join(',')})->$tablaReferenciada(${columnasReferenciadas.join(',')})';

  String ddlAddConstraint() {
    return 'ALTER TABLE $tablaOrigen ADD CONSTRAINT $nombre '
        'FOREIGN KEY (${columnasOrigen.join(', ')}) '
        'REFERENCES $tablaReferenciada (${columnasReferenciadas.join(', ')})';
  }
}

class _IndiceMeta {
  final String nombre;
  final String tabla;
  final bool unico;
  final List<String> columnas = <String>[];

  _IndiceMeta({
    required this.nombre,
    required this.tabla,
    required this.unico,
  });

  String ddlCreate() =>
      'CREATE ${unico ? 'UNIQUE ' : ''}INDEX $nombre ON $tabla (${columnas.join(', ')})';
}

class _ProcMeta {
  final String nombre;
  final String cuerpo;

  _ProcMeta({
    required this.nombre,
    required this.cuerpo,
  });
}

class _TriggerMeta {
  final String nombre;
  final String tabla;
  final int tipo;
  final int secuencia;
  final bool inactivo;
  final String cuerpo;

  _TriggerMeta({
    required this.nombre,
    required this.tabla,
    required this.tipo,
    required this.secuencia,
    required this.inactivo,
    required this.cuerpo,
  });

  String _clausulaEvento() {
    switch (tipo) {
      case 1:
        return 'BEFORE INSERT';
      case 2:
        return 'AFTER INSERT';
      case 3:
        return 'BEFORE UPDATE';
      case 4:
        return 'AFTER UPDATE';
      case 5:
        return 'BEFORE DELETE';
      case 6:
        return 'AFTER DELETE';
      default:
        return 'AFTER INSERT';
    }
  }

  String ddlCreateOrAlter({required bool esNuevo}) {
    final String sPrefijo = esNuevo ? 'CREATE TRIGGER' : 'CREATE OR ALTER TRIGGER';
    final String sEstado = inactivo ? 'INACTIVE' : 'ACTIVE';
    return '$sPrefijo $nombre FOR $tabla $sEstado ${_clausulaEvento()} POSITION $secuencia $cuerpo';
  }
}

class _InsercionSemilla {
  final String tabla;
  final List<String> sentenciasInsert;

  _InsercionSemilla({
    required this.tabla,
    required this.sentenciasInsert,
  });
}
