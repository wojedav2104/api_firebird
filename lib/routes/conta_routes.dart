import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/jwt_service.dart';


/// Rutas de Contabilidad (solo lectura, primera rebanada). Todas operan sobre la BD resuelta por resolverBaseDatos (req.context['bdPath']) y validan permisos contra PERMISOS_BD. El schema es el mismo en todas las BD (conta_master.fdb = plantilla).
class ContaRoutes {

  Router get router {
    final r = Router();
    r.get('/api/conta/paises',        _listarPaises);
    r.get('/api/conta/departamentos', _listarDepartamentos);
    r.get('/api/conta/distritos',     _listarDistritos);
    r.get('/api/conta/localidades',   _listarLocalidades);
    r.get('/api/conta/monedas',       _listarMonedas);
    r.get('/api/conta/empresa',       _listarEmpresa);
    r.post('/api/conta/empresa',      _grabarEmpresa);
    r.delete('/api/conta/empresa',    _borrarEmpresa);
    r.get('/api/conta/sucursales',    _listarSucursales);
    r.post('/api/conta/sucursales',   _grabarSucursal);
    r.delete('/api/conta/sucursales/<servid|[0-9]+>/<identi|[0-9]+>', _borrarSucursal);
    r.get('/api/conta/configuracion',    _listarConfiguracion);
    r.post('/api/conta/configuracion',   _grabarConfiguracion);
    r.delete('/api/conta/configuracion', _borrarConfiguracion);
    r.get('/api/conta/tipos-doc-id',     _listarTiposDocId);
    r.get('/api/conta/clientes',         _listarClientes);
    r.post('/api/conta/clientes',        _grabarCliente);
    r.delete('/api/conta/clientes/<servid|[0-9]+>/<identi|[0-9]+>', _borrarCliente);
    return r;
  }

  // ── Catálogos de solo lectura ───────────────────────────────────────
  // Cada handler devuelve [{ servidor, id, codigo, nombre, etiqueta }, ...] ordenado por nombre.

  Future<Response> _listarPaises(Request req)        => _listarCatalogo(req, vista: 'V_CONTA_ABM_PAISES',        servidor: 'PAI_SERVID', id: 'PAI_IDENTI', codigo: 'PAI_CODIGO', nombre: 'PAI_NOMBRE', etiqueta: 'PAI_CNPAIS');
  Future<Response> _listarDepartamentos(Request req) => _listarCatalogo(req, vista: 'V_CONTA_ABM_DEPARTAMENTOS', servidor: 'DEP_SERVID', id: 'DEP_IDENTI', codigo: 'DEP_CODIGO', nombre: 'DEP_NOMBRE', etiqueta: 'DEP_CNDEPA');
  Future<Response> _listarDistritos(Request req)     => _listarCatalogo(req, vista: 'V_CONTA_ABM_DISTRITOS',     servidor: 'DIS_SERVID', id: 'DIS_IDENTI', codigo: 'DIS_CODIGO', nombre: 'DIS_NOMBRE', etiqueta: 'DIS_CNDIST');
  Future<Response> _listarLocalidades(Request req)   => _listarCatalogo(req, vista: 'V_CONTA_ABM_LOCALIDADES',   servidor: 'LOC_SERVID', id: 'LOC_IDENTI', codigo: 'LOC_CODIGO', nombre: 'LOC_NOMBRE', etiqueta: 'LOC_CNLOCA', 
                    listExtras: const <MapEntry<String, String>>[MapEntry<String, String>('departamento', 'LOC_CNDEPA')]);  
  Future<Response> _listarMonedas(Request req)       => _listarCatalogo(req, vista: 'V_CONTA_ABM_MONEDAS',       servidor: 'MON_SERVID', id: 'MON_IDENTI', codigo: 'MON_CODIGO', nombre: 'MON_NOMBRE', etiqueta: 'MON_CNMONE');

  Future<Response> _listarCatalogo(Request req, {
    required String vista,
    required String servidor,
    required String id,
    required String codigo,
    required String nombre,
    required String etiqueta,
    List<MapEntry<String, String>> listExtras = const <MapEntry<String, String>>[],
    String? sOrden,
  }) async {
    final String sBdPath = req.context['bdPath'] as String;
    final FirebirdService oDb = FirebirdService(databasePath: sBdPath, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    final String sColumnasExtra = listExtras.isEmpty ? '' : ', ${listExtras.map((MapEntry<String, String> e) => e.value).join(', ')}';
    final String sOrderBy = sOrden ?? nombre;
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT $servidor, $id, $codigo, $nombre, $etiqueta$sColumnasExtra FROM $vista WHERE $servidor = ${Config.servidorNro} ORDER BY $sOrderBy',
      );
      return _json(lst.map((Map<String, dynamic> o) => <String, dynamic>{
        'servidor' : o[servidor.toLowerCase()],
        'id'       : o[id.toLowerCase()],
        'codigo'   : (o[codigo.toLowerCase()]   ?? '').toString().trim(),
        'nombre'   : (o[nombre.toLowerCase()]   ?? '').toString(),
        'etiqueta' : (o[etiqueta.toLowerCase()] ?? '').toString(),
        for (final MapEntry<String, String> e in listExtras) e.key: (o[e.value.toLowerCase()] ?? '').toString(),
      }).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── Empresa (tabla de un solo registro por servidor) ────────────────

  Future<Response> _listarEmpresa(Request req) async {
    final String sBdPath = req.context['bdPath'] as String;
    final FirebirdService oDb = FirebirdService(databasePath: sBdPath, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT '
          'EMP_SERVID, EMP_IDENTI, EMP_NOMBRE, EMP_APEPRO, EMP_NOMPRO, EMP_RAMOXX, EMP_DIRECC, EMP_TELEFO, EMP_IDEPAI, EMP_CODPAI, EMP_NOMPAI, EMP_CNPAIS, EMP_IDELOC, EMP_CODLOC, EMP_NOMLOC, EMP_CNLOCA, EMP_CNDEPA, EMP_EMAILX, '
          'EMP_NROIDE, EMP_EJECON, EMP_FACELE, EMP_CUAIVA, EMP_CUAIRE, EMP_PAGIRP '
        'FROM '
          'V_CONTA_ABM_EMPRESA '
        'WHERE '
          'EMP_SERVID = ${Config.servidorNro}',
      );
      return _json(lst.map(_empresaDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_EMPRESA al JSON que consumirá Flutter. Los booleanos y códigos numéricos se convierten a sus valores internos ('T'→'SI', 1→'GEN', etc.).
  Map<String, dynamic> _empresaDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'               : o['emp_servid'],
      'identificador'          : o['emp_identi'],
      'nombre'                 : (o['emp_nombre'] ?? '').toString(),
      'apellidos'              : (o['emp_apepro'] ?? '').toString(),
      'nombres'                : (o['emp_nompro'] ?? '').toString(),
      'ramo'                   : (o['emp_ramoxx'] ?? '').toString(),
      'direccion'              : (o['emp_direcc'] ?? '').toString(),
      'telefono'               : (o['emp_telefo'] ?? '').toString(),
      'pais'                   : o['emp_idepai'],
      'paisCodigo'             : (o['emp_codpai'] ?? '').toString().trim(),
      'paisNombre'             : (o['emp_nompai'] ?? '').toString(),
      'paisEtiqueta'           : (o['emp_cnpais'] ?? '').toString(),
      'localidad'              : o['emp_ideloc'],
      'localidadCodigo'        : (o['emp_codloc'] ?? '').toString().trim(),
      'localidadNombre'        : (o['emp_nomloc'] ?? '').toString(),
      'localidadEtiqueta'      : (o['emp_cnloca'] ?? '').toString(),
      'departamento'           : (o['emp_cndepa'] ?? '').toString(),
      'email'                  : (o['emp_emailx'] ?? '').toString(),
      'ruc'                    : (o['emp_nroide'] ?? '').toString(),
      'ejercicio'              : o['emp_ejecon'],
      'emiteFacturaElectronica': _siNo(o['emp_facele']),
      'iva'                    : _codigoIva(o['emp_cuaiva']),
      'ire'                    : _codigoIre(o['emp_cuaire']),
      'irp'                    : _siNo(o['emp_pagirp']),
    };
  }

  // ── Grabación y borrado de EMPRESA ───────────────────────────────────

  /// POST /api/conta/empresa. Body JSON con los mismos campos que devuelve GET. Mapea los códigos internos del form ('SI'/'NO', 'GEN'/'SIM'/'NPG', 'GEN'/'SIM'/'RES'/'NPG') a los valores SQL ('T'/'F', 1..3, 1..4) y llama a 
  /// SP_CONTA_GRABAR_EMPRESA (UPDATE OR INSERT por PK, el trigger fuerza EMP_IDENTI=1). Éxito → 200 con body 'null'. Error → 4xx/5xx con {"error":"..."}.
  Future<Response> _grabarEmpresa(Request req) async {
    final Map<String, dynamic> oBody;
    try {
      oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return _error(400, 'JSON inválido');
    }

    final String sNombre = (oBody['nombre'] as String?)?.trim() ?? '';
    final String sRuc    = (oBody['ruc']    as String?)?.trim() ?? '';
    if (sNombre.isEmpty) return _error(400, 'Nombre es obligatorio');
    if (sRuc.isEmpty)    return _error(400, 'RUC es obligatorio');
    final String sTelefono = (oBody['telefono'] as String?)?.trim() ?? '';

    if (sTelefono.length > 15) return _error(400, 'Teléfono demasiado largo (máximo 15 caracteres)');

    final int iPais      = _toInt(oBody['pais']);
    final int iLocalidad = _toInt(oBody['localidad']);
    if (iPais <= 0)      return _error(400, 'País es obligatorio');
    if (iLocalidad <= 0) return _error(400, 'Localidad es obligatoria');

    final int iEjercicio = _toInt(oBody['ejercicio']);
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final String sFacele = _siNoToTF(oBody['emiteFacturaElectronica']);
    final int    iCuaiva = _codigoIvaToInt(oBody['iva']);
    final int    iCuaire = _codigoIreToInt(oBody['ire']);
    final String sPagirp = _siNoToTF(oBody['irp']);

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_EMPRESA('
          '${Config.servidorNro}, 1, '
          '${FirebirdService.escape(sNombre)}, '
          '${FirebirdService.escape(oBody['apellidos'] ?? '')}, '
          '${FirebirdService.escape(oBody['nombres']   ?? '')}, '
          '${FirebirdService.escape(oBody['ramo']      ?? '')}, '
          '${FirebirdService.escape(oBody['direccion'] ?? '')}, '
          '${FirebirdService.escape(sTelefono)}, '
          '$iPais, $iLocalidad, '
          '${FirebirdService.escape(oBody['email'] ?? '')}, '
          '${FirebirdService.escape(sRuc)}, '
          "$iEjercicio, '$sFacele', $iCuaiva, $iCuaire, '$sPagirp')",
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/empresa. Borra el registro único del servidor actual (BI_EMPRESA_EMP_IDENTI fuerza EMP_IDENTI=1). Idempotente: si no había fila, también 200 null. El frontend ya mostró confirmación al usuario antes de llamar.
  Future<Response> _borrarEmpresa(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute('DELETE FROM EMPRESA WHERE EMP_SERVID = ${Config.servidorNro}');
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── SUCURSALES (multi-registro, PK compuesta) ────────────────────────

  Future<Response> _listarSucursales(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT SUC_SERVID, SUC_IDENTI, SUC_CODIGO, SUC_NOMBRE, SUC_CNSUCU, SUC_DIRECC, SUC_TELEFO, '
        'SUC_IDELOC, SUC_CODLOC, SUC_NOMLOC, SUC_CNLOCA, SUC_CNDEPA '
        'FROM V_CONTA_ABM_SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} ORDER BY SUC_CODIGO',
      );
      return _json(lst.map(_sucursalDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _sucursalDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'         : o['suc_servid'],
      'identificador'    : o['suc_identi'],
      'codigo'           : (o['suc_codigo']  ?? '').toString().trim(),
      'nombre'           : (o['suc_nombre']  ?? '').toString(),
      'etiqueta'         : (o['suc_cnsucu']  ?? '').toString(),
      'direccion'        : (o['suc_direcc']  ?? '').toString(),
      'telefono'         : (o['suc_telefo']  ?? '').toString(),
      'localidad'        : o['suc_ideloc'],
      'localidadCodigo'  : (o['suc_codloc']  ?? '').toString().trim(),
      'localidadNombre'  : (o['suc_nomloc']  ?? '').toString(),
      'localidadEtiqueta': (o['suc_cnloca']  ?? '').toString(),
      'departamento'     : (o['suc_cndepa']  ?? '').toString(),
    };
  }

  Future<Response> _grabarSucursal(Request req) async {
    final Map<String, dynamic> oBody;
    try {
      oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return _error(400, 'JSON inválido');
    }

    final String sCodigo = (oBody['codigo'] as String?)?.trim() ?? '';
    final String sNombre = (oBody['nombre'] as String?)?.trim() ?? '';
    if (sCodigo.isEmpty) return _error(400, 'Código es obligatorio');
    if (sNombre.isEmpty) return _error(400, 'Nombre es obligatorio');
    if (sCodigo.length > 4) return _error(400, 'Código demasiado largo (máximo 4 caracteres)');

    final int iLocalidad = _toInt(oBody['localidad']);
    if (iLocalidad <= 0) return _error(400, 'Localidad es obligatoria');

    final String sDireccion = (oBody['direccion'] as String?)?.trim() ?? '';
    final String sTelefono  = (oBody['telefono']  as String?)?.trim() ?? '';
    if (sDireccion.length > 60) return _error(400, 'Dirección demasiado larga (máximo 60 caracteres)');
    if (sTelefono.length  > 15) return _error(400, 'Teléfono demasiado largo (máximo 15 caracteres)');

    final int iIdentificador = _toInt(oBody['identificador']);

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_SUCURSAL('
          '${Config.servidorNro}, $iIdentificador, '
          '${FirebirdService.escape(sCodigo)}, '
          '${FirebirdService.escape(sNombre)}, '
          '${FirebirdService.escape(sDireccion)}, '
          '${FirebirdService.escape(sTelefono)}, '
          '$iLocalidad)',
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarSucursal(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute('DELETE FROM SUCURSALES WHERE SUC_SERVID = $iServidor AND SUC_IDENTI = $iIdenti');
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── CONFIGURACIÓN (registro único, CON_IDENTI forzado a 1 por BIU) ────

  Future<Response> _listarConfiguracion(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT CON_SERVID, CON_IDENTI, CON_IDESUC, CON_CODSUC, CON_NOMSUC, CON_CNSUCU, CON_CARMAR, CON_HORBAC, CON_CANBAC '
        'FROM V_CONTA_ABM_CONFIGURACION WHERE CON_SERVID = ${Config.servidorNro}',
      );
      return _json(lst.map(_configuracionDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _configuracionDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'         : o['con_servid'],
      'identificador'    : o['con_identi'],
      'sucursal'         : o['con_idesuc'],
      'sucursalCodigo'   : (o['con_codsuc']  ?? '').toString().trim(),
      'sucursalNombre'   : (o['con_nomsuc']  ?? '').toString(),
      'sucursalEtiqueta' : (o['con_cnsucu']  ?? '').toString(),
      'carpetaMarangatu' : (o['con_carmar']  ?? '').toString(),
      'horaBackup'       : _soloHoraMm(o['con_horbac']),
      'cantidadBackups'  : o['con_canbac'],
    };
  }

  /// TIME de Firebird ('22:30:00.0000' o '22:30:00') → 'HH:MM'.
  String _soloHoraMm(dynamic v) {
    final String s = (v ?? '').toString().trim();
    if (s.isEmpty) return '';
    final List<String> parts = s.split(':');
    if (parts.length >= 2) return '${parts[0]}:${parts[1]}';
    return s;
  }

  Future<Response> _grabarConfiguracion(Request req) async {
    final JwtClaims? oClaims = req.context['claims'] as JwtClaims?;
    if (oClaims == null) return _error(401, 'No autenticado');

    final Map<String, dynamic> oBody;
    try {
      oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return _error(400, 'JSON inválido');
    }

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    final String sHora = (oBody['horaBackup'] as String?)?.trim() ?? '';
    if (sHora.isEmpty) return _error(400, 'Hora de backup es obligatoria');
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(sHora)) return _error(400, 'Formato de hora inválido (HH:MM)');

    final int iCantidad = _toInt(oBody['cantidadBackups']);
    if (iCantidad < 1 || iCantidad > 100) return _error(400, 'Cantidad de backups debe estar entre 1 y 100');

    // carpetaMarangatu: ruta por convención <MARANGATU_ROOT>/<tenant>/. No la envía el cliente (el usuario final no la edita). El operador del VPS puede overridearla por SQL directamente en CONFIGURACION.CON_CARMAR si hace falta. La carpeta física la crea el módulo de generación de Marangatú cuando se implemente.
    final String sCarpeta = '${Config.marangatuRoot}/${oClaims.tenant}/';
    if (sCarpeta.length > 100) return _error(500, 'Ruta de Marangatú demasiado larga (${sCarpeta.length} > 100)');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_CONFIGURACION('
          '${Config.servidorNro}, 1, '
          '$iSucursal, '
          '${FirebirdService.escape(sCarpeta)}, '
          "CAST('$sHora:00' AS TIME), "
          '$iCantidad)',
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarConfiguracion(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute('DELETE FROM CONFIGURACION WHERE CON_SERVID = ${Config.servidorNro}');
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── TIPOS_DOC_ID (catálogo de solo lectura) ────────────────────────────

  Future<Response> _listarTiposDocId(Request req) => _listarCatalogo(req,
    vista: 'V_CONTA_ABM_TIPOS_DOC_ID', servidor: 'TDI_SERVID', id: 'TDI_IDENTI', codigo: 'TDI_CODIGO', nombre: 'TDI_NOMBRE', etiqueta: 'TDI_CNTIDI', sOrden: 'TDI_SERVID, TDI_IDENTI');

  // ── CLIENTES ─────────────────────────────────────────────────────────

  Future<Response> _listarClientes(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT '
          'CLI_SERVID, CLI_IDENTI, CLI_CODIGO, CLI_NOMBRE, CLI_DIRECC, CLI_TELEFO, CLI_CELULA, '
          'CLI_IDELOC, CLI_CODLOC, CLI_NOMLOC, CLI_CNLOCA, CLI_CNDEPA, '
          'CLI_EMAILX, CLI_IDETDI, CLI_CODTDI, CLI_NOMTDI, CLI_CNTIDI, '
          'CLI_NROIDE, CLI_TIPCLI, CLI_ESDIPL, CLI_ESTADO '
        'FROM V_CONTA_ABM_CLIENTES WHERE CLI_SERVID = ${Config.servidorNro} ORDER BY CLI_CODIGO',
      );
      return _json(lst.map(_clienteDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _clienteDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'servidor'            : o['cli_servid'],
    'identificador'       : o['cli_identi'],
    'codigo'              : (o['cli_codigo']   ?? '').toString().trim(),
    'nombre'              : (o['cli_nombre']   ?? '').toString(),
    'direccion'           : (o['cli_direcc']   ?? '').toString(),
    'telefono'            : (o['cli_telefo']   ?? '').toString(),
    'celular'             : (o['cli_celula']   ?? '').toString(),
    'localidad'           : o['cli_ideloc'],
    'localidadCodigo'     : (o['cli_codloc']   ?? '').toString().trim(),
    'localidadNombre'     : (o['cli_nomloc']   ?? '').toString(),
    'localidadEtiqueta'   : (o['cli_cnloca']   ?? '').toString(),
    'departamento'        : (o['cli_cndepa']   ?? '').toString(),
    'email'               : (o['cli_emailx']   ?? '').toString(),
    'tipoDocumento'       : o['cli_idetdi'],
    'tipoDocumentoCodigo' : (o['cli_codtdi']   ?? '').toString().trim(),
    'tipoDocumentoNombre' : (o['cli_nomtdi']   ?? '').toString(),
    'numeroDocumento'     : (o['cli_nroide']   ?? '').toString(),
    'tipoCliente'         : (o['cli_tipcli']   ?? 'L').toString(),
    'esDiplomatico'       : (o['cli_esdipl'] == 'T') ? 'S' : 'N',
    'estado'              : (o['cli_estado']   ?? 'A').toString(),
  };

  Future<Response> _grabarCliente(Request req) async {
    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }
    final String sCodigo = (oBody['codigo'] as String?)?.trim() ?? '';
    final String sNombre = (oBody['nombre'] as String?)?.trim() ?? '';
    if (sNombre.isEmpty) return _error(400, 'Nombre es obligatorio');
    if (sCodigo.length > 6)  return _error(400, 'Código demasiado largo (máximo 6 caracteres)');

    if (sNombre.length > 40) return _error(400, 'Nombre demasiado largo (máximo 40 caracteres)');

    final int iLocalidad = _toInt(oBody['localidad']);
    if (iLocalidad <= 0) return _error(400, 'Localidad es obligatoria');

    final int iTipoDoc = _toInt(oBody['tipoDocumento']);
    if (iTipoDoc <= 0) return _error(400, 'Tipo de documento es obligatorio');

    final String sNumeroDoc = (oBody['numeroDocumento'] as String?)?.trim() ?? '';
    if (sNumeroDoc.isEmpty) return _error(400, 'Número de documento es obligatorio');
    if (sNumeroDoc.length > 10) return _error(400, 'Número de documento demasiado largo (máximo 10 caracteres)');

    final String sTipoCli = (oBody['tipoCliente'] as String?)?.trim().toUpperCase() ?? 'L';
    if (sTipoCli != 'L' && sTipoCli != 'E') return _error(400, 'Tipo de cliente inválido');

    final String sEsDipl = _siNoToTF(oBody['esDiplomatico']);

    final String sDireccion = (oBody['direccion'] as String?)?.trim() ?? '';
    final String sTelefono  = (oBody['telefono']  as String?)?.trim() ?? '';
    final String sCelular   = (oBody['celular']   as String?)?.trim() ?? '';
    final String sEmail     = (oBody['email']     as String?)?.trim() ?? '';
    if (sDireccion.length > 60) return _error(400, 'Dirección demasiado larga (máximo 60 caracteres)');
    if (sTelefono.length  > 15) return _error(400, 'Teléfono demasiado largo (máximo 15 caracteres)');
    if (sCelular.length   > 15) return _error(400, 'Celular demasiado largo (máximo 15 caracteres)');
    if (sEmail.length     > 46) return _error(400, 'E-mail demasiado largo (máximo 46 caracteres)');

    final int iIdentificador = _toInt(oBody['identificador']);

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_CLIENTE('
          '${Config.servidorNro}, $iIdentificador, '
          '${FirebirdService.escape(sCodigo)}, '
          '${FirebirdService.escape(sNombre)}, '
          '${FirebirdService.escape(sDireccion)}, '
          '${FirebirdService.escape(sTelefono)}, '
          '${FirebirdService.escape(sCelular)}, '
          '$iLocalidad, '
          '${FirebirdService.escape(sEmail)}, '
          '$iTipoDoc, '
          '${FirebirdService.escape(sNumeroDoc)}, '
          "'$sTipoCli', '$sEsDipl')",
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarCliente(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    return _borrarFisicoOLogico(oDb, sTabla: 'CLIENTES', sColServid: 'CLI_SERVID', sColIdenti: 'CLI_IDENTI', sColEstado: 'CLI_ESTADO', iServidor: iServidor, iIdenti: iIdenti);
  }

  /// Borrado estándar del proyecto: intenta DELETE físico. Si Firebird lo rechaza por FK (el registro tiene movimientos), hace UPDATE <colEstado>='I' (baja lógica). Devuelve 200 null en ambos casos; el tipo de borrado queda registrado 
  /// en el log del server. Aplicable a toda tabla con columna *_ESTADO (D_ESTADO_FILA: A/I).
  Future<Response> _borrarFisicoOLogico(FirebirdService oDb, {required String sTabla, required String sColServid, required String sColIdenti, required String sColEstado, required int iServidor, required int iIdenti}) async {
    try {
      await oDb.execute('DELETE FROM $sTabla WHERE $sColServid = $iServidor AND $sColIdenti = $iIdenti');
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message.toUpperCase();
      if (sMsg.contains('FOREIGN KEY') || sMsg.contains('23000')) {
        try {
          await oDb.execute("UPDATE $sTabla SET $sColEstado = 'I' WHERE $sColServid = $iServidor AND $sColIdenti = $iIdenti");
          return _json(null);
        } on FirebirdException catch (oError2) {
          return _error(500, 'Error de BD al dar de baja lógica: $oError2');
        }
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── Conversión de códigos del form a valores SQL ──────────────────────

  int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  String _siNoToTF(dynamic v) {
    final String s = (v ?? '').toString().toUpperCase();
    return (s == 'SI' || s == 'S' || s == 'T' || s == 'TRUE' || s == '1') ? 'T' : 'F';
  }

  int _codigoIvaToInt(dynamic v) {
    switch ((v ?? '').toString().toUpperCase()) { case 'GEN': return 1; case 'SIM': return 2; case 'NPG': return 3; default: return 1; }
  }

  int _codigoIreToInt(dynamic v) {
    switch ((v ?? '').toString().toUpperCase()) { case 'GEN': return 1; case 'SIM': return 2; case 'RES': return 3; case 'NPG': return 4; default: return 1; }
  }

  /// 'T'/'F' → 'S'/'N'. El frontend usa ClaseSiNo.listValores = ['S','N'] como valores internos de los dropdowns. Si el backend devolviera 'SI'/'NO', el dropdown no encontraría la opción al cargar y se vería en blanco.
  /// _siNoToTF ya acepta 'S'/'N'/'SI'/'NO'/'T'/'F'/'1'/'0' al grabar, así que este cambio solo afecta la lectura.
  String _siNo(dynamic v) => (v == 'T') ? 'S' : 'N';

  /// 1..3 → 'GEN'/'SIM'/'NPG'.
  String _codigoIva(dynamic v) {
    final int i = (v is num) ? v.toInt() : 1;
    switch (i) { case 1: return 'GEN'; case 2: return 'SIM'; case 3: return 'NPG'; default: return 'GEN'; }
  }

  /// 1..4 → 'GEN'/'SIM'/'RES'/'NPG'.
  String _codigoIre(dynamic v) {
    final int i = (v is num) ? v.toInt() : 1;
    switch (i) { case 1: return 'GEN'; case 2: return 'SIM'; case 3: return 'RES'; case 4: return 'NPG'; default: return 'GEN'; }
  }

  Response _json(dynamic d) => Response.ok(jsonEncode(d), headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});

  Response _error(int s, String m) => Response(s, body: jsonEncode(<String, dynamic>{'error': m}), headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});

}