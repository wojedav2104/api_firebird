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
    r.get('/api/conta/proveedores',      _listarProveedores);
    r.post('/api/conta/proveedores',     _grabarProveedor);
    r.delete('/api/conta/proveedores/<servid|[0-9]+>/<identi|[0-9]+>', _borrarProveedor);
    r.get('/api/conta/timbrados-propios',    _listarTimbradosPropios);
    r.post('/api/conta/timbrados-propios',   _grabarTimbradoPropio);
    r.delete('/api/conta/timbrados-propios/<servid|[0-9]+>/<identi|[0-9]+>', _borrarTimbradoPropio);
    r.get('/api/conta/timbrados-proveedores',    _listarTimbradosProveedores);
    r.post('/api/conta/timbrados-proveedores',   _grabarTimbradoProveedor);
    r.delete('/api/conta/timbrados-proveedores/<servid|[0-9]+>/<identi|[0-9]+>', _borrarTimbradoProveedor);
    r.get('/api/conta/cuentas', _listarCuentas);
    r.post('/api/conta/cuentas', _grabarCuenta);
    r.post('/api/conta/cuentas/copiar', _copiarCuentas);
    r.delete('/api/conta/cuentas/<servid|[0-9]+>/<identi|[0-9]+>', _borrarCuenta);
    r.get('/api/conta/cuentas-asignadas', _listarCuentasAsignadas);
    r.post('/api/conta/cuentas-asignadas', _grabarCuentaAsignada);
    r.post('/api/conta/cuentas-asignadas/copiar', _copiarCuentasAsignadas);
    r.delete('/api/conta/cuentas-asignadas/<servid|[0-9]+>/<identi|[0-9]+>', _borrarCuentaAsignada);
    r.get('/api/conta/asientos', _listarAsientos);
    r.post('/api/conta/asientos', _grabarAsiento);
    r.delete('/api/conta/asientos/<servid|[0-9]+>/<identi|[0-9]+>', _borrarAsiento);
    r.get('/api/conta/tipos-doc-compra', _listarTiposDocCompra);
    r.get('/api/conta/compras',         _listarCompras);
    r.post('/api/conta/compras',        _grabarCompra);
    r.delete('/api/conta/compras/<servid|[0-9]+>/<identi|[0-9]+>', _borrarCompra);
    r.get('/api/conta/tipos-doc-venta', _listarTiposDocVenta);
    r.get('/api/conta/ventas',          _listarVentas);
    r.post('/api/conta/ventas',         _grabarVenta);
    r.delete('/api/conta/ventas/<servid|[0-9]+>/<identi|[0-9]+>', _borrarVenta);
    r.get('/api/conta/retenciones-clientes',      _listarRetencionesClientes);
    r.post('/api/conta/retenciones-clientes',     _grabarRetencionCliente);
    r.delete('/api/conta/retenciones-clientes/<servid|[0-9]+>/<identi|[0-9]+>', _borrarRetencionCliente);
    r.get('/api/conta/retenciones-proveedores',      _listarRetencionesProveedores);
    r.post('/api/conta/retenciones-proveedores',     _grabarRetencionProveedor);
    r.delete('/api/conta/retenciones-proveedores/<servid|[0-9]+>/<identi|[0-9]+>', _borrarRetencionProveedor);
    r.get('/api/conta/cobranzas',      _listarCobranzas);
    r.post('/api/conta/cobranzas',     _grabarCobranza);
    r.delete('/api/conta/cobranzas/<servid|[0-9]+>/<identi|[0-9]+>', _borrarCobranza);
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
  /// Los identificadores y el ejercicio van como números (el driver devuelve las columnas como texto en algunas versiones: _toInt los normaliza).
  Map<String, dynamic> _empresaDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'               : _toInt(o['emp_servid']),
      'identificador'          : _toInt(o['emp_identi']),
      'nombre'                 : (o['emp_nombre'] ?? '').toString(),
      'apellidos'              : (o['emp_apepro'] ?? '').toString(),
      'nombres'                : (o['emp_nompro'] ?? '').toString(),
      'ramo'                   : (o['emp_ramoxx'] ?? '').toString(),
      'direccion'              : (o['emp_direcc'] ?? '').toString(),
      'telefono'               : (o['emp_telefo'] ?? '').toString(),
      'pais'                   : _toInt(o['emp_idepai']),
      'paisCodigo'             : (o['emp_codpai'] ?? '').toString().trim(),
      'paisNombre'             : (o['emp_nompai'] ?? '').toString(),
      'paisEtiqueta'           : (o['emp_cnpais'] ?? '').toString(),
      'localidad'              : _toInt(o['emp_ideloc']),
      'localidadCodigo'        : (o['emp_codloc'] ?? '').toString().trim(),
      'localidadNombre'        : (o['emp_nomloc'] ?? '').toString(),
      'localidadEtiqueta'      : (o['emp_cnloca'] ?? '').toString(),
      'departamento'           : (o['emp_cndepa'] ?? '').toString(),
      'email'                  : (o['emp_emailx'] ?? '').toString(),
      'ruc'                    : (o['emp_nroide'] ?? '').toString(),
      'ejercicio'              : _toInt(o['emp_ejecon']),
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

  /// Mapea la fila de V_CONTA_ABM_SUCURSALES al JSON. El servidor, el identificador y la localidad van como números (ver _toInt).
  Map<String, dynamic> _sucursalDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'         : _toInt(o['suc_servid']),
      'identificador'    : _toInt(o['suc_identi']),
      'codigo'           : (o['suc_codigo']  ?? '').toString().trim(),
      'nombre'           : (o['suc_nombre']  ?? '').toString(),
      'etiqueta'         : (o['suc_cnsucu']  ?? '').toString(),
      'direccion'        : (o['suc_direcc']  ?? '').toString(),
      'telefono'         : (o['suc_telefo']  ?? '').toString(),
      'localidad'        : _toInt(o['suc_ideloc']),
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
        'SELECT CON_SERVID, CON_IDENTI, CON_IDESUC, CON_CODSUC, CON_NOMSUC, CON_CNSUCU, CON_CARMAR, CON_RETIVA, CON_RETREN, CON_HORBAC, CON_CANBAC '
        'FROM V_CONTA_ABM_CONFIGURACION WHERE CON_SERVID = ${Config.servidorNro}',
      );
      return _json(lst.map(_configuracionDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _configuracionDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'                 : o['con_servid'],
      'identificador'            : o['con_identi'],
      'sucursal'                 : o['con_idesuc'],
      'sucursalCodigo'           : (o['con_codsuc']  ?? '').toString().trim(),
      'sucursalNombre'           : (o['con_nomsuc']  ?? '').toString(),
      'sucursalEtiqueta'         : (o['con_cnsucu']  ?? '').toString(),
      'carpetaMarangatu'         : (o['con_carmar']  ?? '').toString(),
      'retencionIvaPorcentaje'   : o['con_retiva'],
      'retencionRentaPorcentaje' : o['con_retren'],
      'horaBackup'               : _soloHoraMm(o['con_horbac']),
      'cantidadBackups'          : o['con_canbac'],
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

    // Porcentajes de retención (CON_RETIVA y CON_RETREN): son el valor por defecto de los campos «Retención I.V.A. %» y «Retención Renta %» de
    // Retenciones a Clientes y Retenciones a Proveedores. Rango 0..100 (dominio D_PORCENTAJE_1). Si la clave no llega (frontend anterior) se usa el DEFAULT de la columna.
    final int iRetIva = oBody.containsKey('retencionIvaPorcentaje') ? _toInt(oBody['retencionIvaPorcentaje']) : 30;
    if (iRetIva < 0 || iRetIva > 100) return _error(400, 'Porcentaje de retención de I.V.A. debe estar entre 0 y 100');
    final int iRetRenta = oBody.containsKey('retencionRentaPorcentaje') ? _toInt(oBody['retencionRentaPorcentaje']) : 10;
    if (iRetRenta < 0 || iRetRenta > 100) return _error(400, 'Porcentaje de retención de la renta debe estar entre 0 y 100');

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
          '$iRetIva, '
          '$iRetRenta, '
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
          'CLI_SERVID, CLI_IDENTI, CLI_CODIGO, CLI_NOMBRE, CLI_CNCLIE, CLI_DIRECC, CLI_TELEFO, CLI_CELULA, '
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
    'etiqueta'            : (o['cli_cnclie']   ?? '').toString(),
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

  // ── PROVEEDORES ──────────────────────────────────────────────────────

  Future<Response> _listarProveedores(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT '
          'PRO_SERVID, PRO_IDENTI, PRO_CODIGO, PRO_NOMBRE, PRO_CNPROV, PRO_DIRECC, PRO_TELEFO, PRO_CELULA, '
          'PRO_IDELOC, PRO_CODLOC, PRO_NOMLOC, PRO_CNLOCA, PRO_CNDEPA, '
          'PRO_EMAILX, PRO_IDETDI, PRO_CODTDI, PRO_NOMTDI, PRO_CNTIDI, '
          'PRO_NROIDE, PRO_TIPPRO, PRO_SERPUB, PRO_ESTADO '
        'FROM V_CONTA_ABM_PROVEEDORES WHERE PRO_SERVID = ${Config.servidorNro} ORDER BY PRO_CODIGO',
      );
      return _json(lst.map(_proveedorDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _proveedorDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'servidor'            : o['pro_servid'],
    'identificador'       : o['pro_identi'],
    'codigo'              : (o['pro_codigo']   ?? '').toString().trim(),
    'nombre'              : (o['pro_nombre']   ?? '').toString(),
    'etiqueta'            : (o['pro_cnprov']   ?? '').toString(),
    'direccion'           : (o['pro_direcc']   ?? '').toString(),
    'telefono'            : (o['pro_telefo']   ?? '').toString(),
    'celular'             : (o['pro_celula']   ?? '').toString(),
    'localidad'           : o['pro_ideloc'],
    'localidadCodigo'     : (o['pro_codloc']   ?? '').toString().trim(),
    'localidadNombre'     : (o['pro_nomloc']   ?? '').toString(),
    'localidadEtiqueta'   : (o['pro_cnloca']   ?? '').toString(),
    'departamento'        : (o['pro_cndepa']   ?? '').toString(),
    'email'               : (o['pro_emailx']   ?? '').toString(),
    'tipoDocumento'       : o['pro_idetdi'],
    'tipoDocumentoCodigo' : (o['pro_codtdi']   ?? '').toString().trim(),
    'tipoDocumentoNombre' : (o['pro_nomtdi']   ?? '').toString(),
    'tipoIdentificacion'  : _tipoIdentificacionTercero((o['pro_codtdi'] ?? '').toString()),
    'numeroDocumento'     : (o['pro_nroide']   ?? '').toString(),
    'tipoProveedor'       : (o['pro_tippro']   ?? 'L').toString(),
    'esServicioPublico'   : (o['pro_serpub'] == 'T') ? 'S' : 'N',
    'estado'              : (o['pro_estado']   ?? 'A').toString(),
  };

  Future<Response> _grabarProveedor(Request req) async {
    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final String sCodigo = (oBody['codigo'] as String?)?.trim() ?? '';
    final String sNombre = (oBody['nombre'] as String?)?.trim() ?? '';
    if (sNombre.isEmpty) return _error(400, 'Nombre es obligatorio');
    if (sNombre.replaceAll(' ', '').length < 2) return _error(400, 'El nombre debe tener al menos 2 letras (sin contar espacios) para generar el código');
    if (sNombre.length > 40) return _error(400, 'Nombre demasiado largo (máximo 40 caracteres)');
    if (sCodigo.length > 6)  return _error(400, 'Código demasiado largo (máximo 6 caracteres)');

    final int iLocalidad = _toInt(oBody['localidad']);
    if (iLocalidad <= 0) return _error(400, 'Localidad es obligatoria');

    final int iTipoDoc = _toInt(oBody['tipoDocumento']);
    if (iTipoDoc <= 0) return _error(400, 'Tipo de documento es obligatorio');

    final String sNumeroDoc = (oBody['numeroDocumento'] as String?)?.trim() ?? '';
    if (sNumeroDoc.isEmpty) return _error(400, 'Número de documento es obligatorio');
    if (sNumeroDoc.length > 10) return _error(400, 'Número de documento demasiado largo (máximo 10 caracteres)');

    final String sTipoProv = (oBody['tipoProveedor'] as String?)?.trim().toUpperCase() ?? 'L';
    if (sTipoProv != 'L' && sTipoProv != 'E') return _error(400, 'Tipo de proveedor inválido');

    final String sSerPub = _siNoToTF(oBody['esServicioPublico']);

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
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_PROVEEDOR('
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
          "'$sTipoProv', '$sSerPub')",
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      // El trigger puede lanzar E_NOMBRE_PROVEEDOR_MUY_CORTO; lo traducimos a 400.
      if (oError.message.contains('E_NOMBRE_PROVEEDOR_MUY_CORTO')) {
        return _error(400, 'El nombre debe tener al menos 2 letras (sin contar espacios) para generar el código');
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarProveedor(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    return _borrarFisicoOLogico(oDb, sTabla: 'PROVEEDORES', sColServid: 'PRO_SERVID', sColIdenti: 'PRO_IDENTI', sColEstado: 'PRO_ESTADO', iServidor: iServidor, iIdenti: iIdenti);
  }

  // ── TIMBRADOS PROPIOS ────────────────────────────────────────────────

  Future<Response> _listarTimbradosPropios(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT TIM_SERVID, TIM_IDENTI, TIM_NUMERO, TIM_FECINI, TIM_FECFIN, '
          'TIM_AFEAUF, TIM_AFEFAC, TIM_AFENCR, TIM_AFENDB, TIM_AFENRE, TIM_AFERET, '
          'TIM_MEDGEN, TIM_ULTDOC, TIM_ESTADO '
        'FROM V_CONTA_ABM_TIMBRADOS_PROP WHERE TIM_SERVID = ${Config.servidorNro} ORDER BY TIM_NUMERO',
      );
      return _json(lst.map(_timbradoPropioDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _timbradoPropioDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'servidor'           : o['tim_servid'],
    'identificador'      : o['tim_identi'],
    'numero'             : (o['tim_numero']  ?? '').toString().trim(),
    'fechaInicio'        : _fechaFirebirdADdMmAaaa(o['tim_fecini']),
    'fechaFin'           : _fechaFirebirdADdMmAaaa(o['tim_fecfin']),
    'medioGeneracion'    : o['tim_medgen'],
    'ultimoDocumento'    : (o['tim_ultdoc']  ?? '').toString().trim(),
    'afectaAutofactura'  : (o['tim_afeauf'] == 'T') ? 'S' : 'N',
    'afectaFactura'      : (o['tim_afefac'] == 'T') ? 'S' : 'N',
    'afectaNotaCredito'  : (o['tim_afencr'] == 'T') ? 'S' : 'N',
    'afectaNotaDebito'   : (o['tim_afendb'] == 'T') ? 'S' : 'N',
    'afectaNotaRemision' : (o['tim_afenre'] == 'T') ? 'S' : 'N',
    'afectaRetencion'    : (o['tim_aferet'] == 'T') ? 'S' : 'N',
    'estado'             : (o['tim_estado']  ?? 'A').toString(),
  };

  /// Convierte la salida de Firebird para DATE (típicamente DD-MMM-YYYY, o YYYY-MM-DD si el locale lo fuerza) a dd/mm/aaaa. Devuelve '' para NULL.
  String _fechaFirebirdADdMmAaaa(dynamic v) {
    if (v == null) return '';
    final String s = v.toString().trim();
    if (s.isEmpty) return '';
    const Map<String, String> mapMeses = <String, String>{
      'JAN': '01', 'FEB': '02', 'MAR': '03', 'APR': '04', 'MAY': '05', 'JUN': '06',
      'JUL': '07', 'AUG': '08', 'SEP': '09', 'OCT': '10', 'NOV': '11', 'DEC': '12',
    };
    final List<String> parts = s.split('-');
    if (parts.length == 3 && mapMeses.containsKey(parts[1].toUpperCase())) {
      return '${parts[0].padLeft(2, '0')}/${mapMeses[parts[1].toUpperCase()]}/${parts[2]}';
    }
    if (parts.length == 3 && parts[0].length == 4) {
      return '${parts[2].padLeft(2, '0')}/${parts[1].padLeft(2, '0')}/${parts[0]}';
    }
    return s;
  }

  /// Convierte dd/mm/aaaa a DateTime (null si está vacía o no es una fecha real: mismo criterio que funcParsearFecha en la app, sin normalizar los desbordes).
  DateTime? _fechaDdMmAaaaADateTime(String sDdMmAaaa) {
    final RegExpMatch? oMatch = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(sDdMmAaaa.trim());
    if (oMatch == null) return null;
    final int iDia = int.parse(oMatch.group(1)!);
    final int iMes = int.parse(oMatch.group(2)!);
    final int iAno = int.parse(oMatch.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return null;
    return fFecha;
  }

  /// Convierte dd/mm/aaaa a expresión SQL para Firebird: CAST('yyyy-mm-dd' AS DATE) o NULL.
  String _fechaCastSql(String? sDdMmAaaa) {
    final String s = (sDdMmAaaa ?? '').trim();
    if (s.isEmpty) return 'NULL';
    final List<String> parts = s.split('/');
    if (parts.length != 3) return 'NULL';
    return "CAST('${parts[2].padLeft(4, '0')}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}' AS DATE)";
  }

  Future<Response> _grabarTimbradoPropio(Request req) async {
    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final String sNumero = (oBody['numero'] as String?)?.trim() ?? '';
    if (sNumero.length != 8) return _error(400, 'Número de Timbrado debe tener 8 dígitos');
    final int? iNum = int.tryParse(sNumero);
    if (iNum == null) return _error(400, 'Número de Timbrado debe ser numérico');
    if (iNum < 10000001 || iNum > 99999999) return _error(400, 'Número de Timbrado fuera de rango (10000001..99999999)');

    final String sFechaIni = (oBody['fechaInicio'] as String?)?.trim() ?? '';
    if (sFechaIni.isEmpty) return _error(400, 'Fecha de Inicio es obligatoria');
    final String sFechaFin = (oBody['fechaFin'] as String?)?.trim() ?? '';

    final int iMedGen = _toInt(oBody['medioGeneracion']);
    if (!<int>[1, 3, 6, 7].contains(iMedGen)) return _error(400, 'Medio de Generación inválido');

    if (iMedGen == 7 && sFechaFin.isNotEmpty) {
      return _error(400, 'Un timbrado de Documentos Electrónicos no debe tener Fecha de Fin');
    }

    final String sUltDoc = (oBody['ultimoDocumento'] as String?)?.trim() ?? '';
    if (sUltDoc.length > 15) return _error(400, 'Último Documento demasiado largo (máximo 15 caracteres)');

    final String sAuf = _siNoToTF(oBody['afectaAutofactura']);
    final String sFac = _siNoToTF(oBody['afectaFactura']);
    final String sNcr = _siNoToTF(oBody['afectaNotaCredito']);
    final String sNdb = _siNoToTF(oBody['afectaNotaDebito']);
    final String sNre = _siNoToTF(oBody['afectaNotaRemision']);
    final String sRet = _siNoToTF(oBody['afectaRetencion']);
    if (<String>[sAuf, sFac, sNcr, sNdb, sNre, sRet].every((String s) => s == 'F')) {
      return _error(400, 'Debe afectar al menos a un tipo de documento');
    }

    final int iIdentificador = _toInt(oBody['identificador']);

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_TIMBRADOS_PROP('
          '${Config.servidorNro}, $iIdentificador, '
          '${FirebirdService.escape(sNumero)}, '
          '${_fechaCastSql(sFechaIni)}, '
          '${_fechaCastSql(sFechaFin)}, '
          "'$sAuf', '$sFac', '$sNcr', '$sNdb', '$sNre', '$sRet', "
          '$iMedGen, '
          '${FirebirdService.escape(sUltDoc)})',
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarTimbradoPropio(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    return _borrarFisicoOLogico(oDb, sTabla: 'TIMBRADOS_PROP', sColServid: 'TIM_SERVID', sColIdenti: 'TIM_IDENTI', sColEstado: 'TIM_ESTADO', iServidor: iServidor, iIdenti: iIdenti);
  }

  // ── TIMBRADOS PROVEEDORES ────────────────────────────────────────────

  Future<Response> _listarTimbradosProveedores(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT TIM_SERVID, TIM_IDENTI, TIM_IDEPRO, TIM_CODPRO, TIM_NOMPRO, TIM_CNPROV, '
          'TIM_NUMERO, TIM_FECINI, TIM_FECFIN, '
          'TIM_AFEAUF, TIM_AFEFAC, TIM_AFENCR, TIM_AFENDB, TIM_AFENRE, TIM_AFERET, '
          'TIM_MEDGEN, TIM_ESTADO '
        'FROM V_CONTA_ABM_TIMBRADOS_PROV WHERE TIM_SERVID = ${Config.servidorNro} ORDER BY TIM_CNPROV, TIM_NUMERO',
      );
      return _json(lst.map(_timbradoProveedorDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Map<String, dynamic> _timbradoProveedorDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'servidor'            : o['tim_servid'],
    'identificador'       : o['tim_identi'],
    'proveedor'           : o['tim_idepro'],
    'proveedorCodigo'     : (o['tim_codpro'] ?? '').toString().trim(),
    'proveedorNombre'     : (o['tim_nompro'] ?? '').toString(),
    'proveedorEtiqueta'   : (o['tim_cnprov'] ?? '').toString(),
    'numero'              : (o['tim_numero'] ?? '').toString().trim(),
    'fechaInicio'         : _fechaFirebirdADdMmAaaa(o['tim_fecini']),
    'fechaFin'            : _fechaFirebirdADdMmAaaa(o['tim_fecfin']),
    'medioGeneracion'     : o['tim_medgen'],
    'afectaAutofactura'   : (o['tim_afeauf'] == 'T') ? 'S' : 'N',
    'afectaFactura'       : (o['tim_afefac'] == 'T') ? 'S' : 'N',
    'afectaNotaCredito'   : (o['tim_afencr'] == 'T') ? 'S' : 'N',
    'afectaNotaDebito'    : (o['tim_afendb'] == 'T') ? 'S' : 'N',
    'afectaNotaRemision'  : (o['tim_afenre'] == 'T') ? 'S' : 'N',
    'afectaRetencion'     : (o['tim_aferet'] == 'T') ? 'S' : 'N',
    'estado'              : (o['tim_estado'] ?? 'A').toString(),
  };

  Future<Response> _grabarTimbradoProveedor(Request req) async {
    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iProveedor = _toInt(oBody['proveedor']);
    if (iProveedor <= 0) return _error(400, 'Proveedor es obligatorio');

    final String sNumero = (oBody['numero'] as String?)?.trim() ?? '';
    if (sNumero.length != 8 || !RegExp(r'^\d{8}$').hasMatch(sNumero)) return _error(400, 'Número de Timbrado debe tener 8 dígitos');
    if (sNumero.compareTo('10000001') < 0 || sNumero.compareTo('99999998') > 0) {
      return _error(400, 'Número de Timbrado fuera de rango (10000001..99999998)');
    }

    final String sFechaIni = (oBody['fechaInicio'] as String?)?.trim() ?? '';
    if (sFechaIni.isEmpty) return _error(400, 'Fecha de Inicio es obligatoria');
    final String sFechaFin = (oBody['fechaFin'] as String?)?.trim() ?? '';

    final int iMedGen = _toInt(oBody['medioGeneracion']);
    if (!<int>[1, 3, 6, 7].contains(iMedGen)) {
      return _error(400, 'Medio de Generación inválido (recibido: ${oBody['medioGeneracion']})');
    }

    if (iMedGen == 7 && sFechaFin.isNotEmpty) {
      return _error(400, 'Un timbrado de Documentos Electrónicos no debe tener Fecha de Fin');
    }

    final String sAuf = _siNoToTF(oBody['afectaAutofactura']);
    final String sFac = _siNoToTF(oBody['afectaFactura']);
    final String sNcr = _siNoToTF(oBody['afectaNotaCredito']);
    final String sNdb = _siNoToTF(oBody['afectaNotaDebito']);
    final String sNre = _siNoToTF(oBody['afectaNotaRemision']);
    final String sRet = _siNoToTF(oBody['afectaRetencion']);
    if (<String>[sAuf, sFac, sNcr, sNdb, sNre, sRet].every((String s) => s == 'F')) {
      return _error(400, 'Debe afectar al menos a un tipo de documento');
    }

    final int iIdentificador = _toInt(oBody['identificador']);

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_TIMBRADOS_PROV('
          '${Config.servidorNro}, $iIdentificador, $iProveedor, '
          '${FirebirdService.escape(sNumero)}, '
          '${_fechaCastSql(sFechaIni)}, '
          '${_fechaCastSql(sFechaFin)}, '
          "'$sAuf', '$sFac', '$sNcr', '$sNdb', '$sNre', '$sRet', "
          '$iMedGen)',
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  Future<Response> _borrarTimbradoProveedor(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    return _borrarFisicoOLogico(oDb, sTabla: 'TIMBRADOS_PROV', sColServid: 'TIM_SERVID', sColIdenti: 'TIM_IDENTI', sColEstado: 'TIM_ESTADO', iServidor: iServidor, iIdenti: iIdenti);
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

  double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().trim().replaceAll(',', '.')) ?? 0;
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
    switch (_toInt(v)) { case 1: return 'GEN'; case 2: return 'SIM'; case 3: return 'NPG'; default: return 'GEN'; }
  }

  /// 1..4 → 'GEN'/'SIM'/'RES'/'NPG'.
  String _codigoIre(dynamic v) {
    switch (_toInt(v)) { case 1: return 'GEN'; case 2: return 'SIM'; case 3: return 'RES'; case 4: return 'NPG'; default: return 'GEN'; }
  }

  Response _json(dynamic d) => Response.ok(jsonEncode(d), headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});

  Response _error(int s, String m) => Response(s, body: jsonEncode(<String, dynamic>{'error': m}), headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});

  // ── CUENTAS (Plan de Cuentas, árbol principal + alternativo) ─────────

  /// GET /api/conta/cuentas?ejercicio=YYYY&sucursal=N. Lista las cuentas del (ejercicio, sucursal) actuales del tenant. Los campos de la pestaña Alternativo son independientes (árbol propio). CUE_ASENTA se devuelve como 'S'/'N'; los campos alternativos van como '' cuando NULL.
  Future<Response> _listarCuentas(Request req) async {
    final int iEjercicio = int.tryParse(req.url.queryParameters['ejercicio'] ?? '') ?? 0;
    final int iSucursal  = int.tryParse(req.url.queryParameters['sucursal']  ?? '') ?? 0;
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT CUE_SERVID, CUE_IDENTI, CUE_ANOEJE, CUE_IDESUC, CUE_CODSUC, CUE_NOMSUC, CUE_CNSUCU, '
          'CUE_NUMERO, CUE_NUMSUB, CUE_NOMBRE, CUE_NSNCUE, CUE_IDESUP, CUE_NNSUPE, CUE_NIVELX, CUE_ASENTA, '
          'CUE_ALTNUM, CUE_ALTSUB, CUE_ALTSUP, CUE_IDEALS, CUE_NNALTS, CUE_ALTNIV, CUE_ALTASE, CUE_ESTADO '
        'FROM V_CONTA_ABM_CUENTAS '
        'WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal '
        'ORDER BY CUE_NUMERO, CUE_NUMSUB',
      );
      return _json(lst.map(_cuentaDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_CUENTAS al JSON. Nota: la columna de vista `CUE_ALTSUP` es en realidad el CUE_ALTNOM del árbol alternativo (nombre). Los identificadores y
  /// los números (servidor, identificador, ejercicio, sucursal, cuenta superior y niveles) van como números: _toInt normaliza el texto que devuelve el driver.
  Map<String, dynamic> _cuentaDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'servidor'                  : _toInt(o['cue_servid']),
    'identificador'             : _toInt(o['cue_identi']),
    'ejercicio'                 : _toInt(o['cue_anoeje']),
    'sucursal'                  : _toInt(o['cue_idesuc']),
    'sucursalCodigo'            : (o['cue_codsuc'] ?? '').toString().trim(),
    'sucursalNombre'            : (o['cue_nomsuc'] ?? '').toString(),
    'sucursalEtiqueta'          : (o['cue_cnsucu'] ?? '').toString(),
    'numeroCuenta'              : (o['cue_numero'] ?? '').toString().trim(),
    'numeroSubcuenta'           : (o['cue_numsub'] ?? '').toString().trim(),
    'nombre'                    : (o['cue_nombre'] ?? '').toString(),
    'etiquetaCuenta'            : (o['cue_nsncue'] ?? '').toString(),
    'cuentaSuperior'            : _toInt(o['cue_idesup']),
    'cuentaSuperiorEtiqueta'    : (o['cue_nnsupe'] ?? '').toString(),
    'nivel'                     : _toInt(o['cue_nivelx']),
    'asentable'                 : _siNo(o['cue_asenta']),
    'numeroCuentaAlt'           : (o['cue_altnum'] ?? '').toString().trim(),
    'numeroSubcuentaAlt'        : (o['cue_altsub'] ?? '').toString().trim(),
    'nombreAlt'                 : (o['cue_altsup'] ?? '').toString(),
    'cuentaSuperiorAlt'         : _toInt(o['cue_ideals']),
    'cuentaSuperiorAltEtiqueta' : (o['cue_nnalts'] ?? '').toString(),
    'nivelAlt'                  : _toInt(o['cue_altniv']),
    'asentableAlt'              : (o['cue_altase'] == null) ? '' : _siNo(o['cue_altase']),
    'estado'                    : (o['cue_estado'] ?? 'A').toString(),
  };

  bool _esFormatoCuenta(String s) => RegExp(r'^(?:\d{2}| ?\d)(?:\.\d{2}){0,4}$').hasMatch(s.trim());

  /// Normaliza el número de cuenta (opción 1). Igual que el trigger BIU_CUENTAS_NORMALIZA.
  String _normalizarNumeroCuenta(String sValor) {
    final String s = sValor.trim();
    if (s.isEmpty) return s;
    final int iPunto = s.indexOf('.');
    final String sG1    = (iPunto >= 0) ? s.substring(0, iPunto) : s;
    final String sResto = (iPunto >= 0) ? s.substring(iPunto)    : '';
    if (sG1.length == 1) return ' $sG1$sResto';
    if (sG1.length == 2 && sG1.startsWith('0')) return ' ${sG1.substring(1)}$sResto';
    return s;
  }

  /// Normaliza el nombre de la cuenta según el flag asentable:
  ///   · asentable='F' (no asentable) → MAYÚSCULAS
  ///   · asentable='T' (asentable)    → formato propio (Title Case: cada palabra, primera letra mayúscula, resto minúscula)
  /// Palabras = separadas por espacios. "I.V.A." se convierte en "I.v.a." (literal, sin preservar acrónimos). Convención de aplicación: si se edita directo en BD no se re-formatea.
  String _normalizarNombreCuenta(String sNombre, String sAsentableTF) {
    final String s = sNombre.trim();
    if (s.isEmpty) return s;
    if (sAsentableTF == 'F') return s.toUpperCase();
    final List<String> listPalabras = s.split(' ');
    return listPalabras.map((String sP) {
      if (sP.isEmpty) return sP;
      return sP[0].toUpperCase() + sP.substring(1).toLowerCase();
    }).join(' ');
  }

  /// POST /api/conta/cuentas. Body: { identificador, ejercicio, sucursal, numeroCuenta, numeroSubcuenta, nombre, asentable, numeroCuentaAlt, numeroSubcuentaAlt, nombreAlt, asentableAlt }. Calcula nivel y CUE_IDESUP/CUE_IDEALS en servidor (el frontend puede pre-calcular para mostrar, pero se recalcula acá). Fuerza asentable='T' si es subcuenta. Devuelve { identificador } del registro grabado.
  Future<Response> _grabarCuenta(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iEjercicio = _toInt(oBody['ejercicio']);
    final int iSucursal  = _toInt(oBody['sucursal']);

    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    final String sNumeroCuenta = (oBody['numeroCuenta'] as String?)?.trim() ?? '';
    final String sNumeroSub    = (oBody['numeroSubcuenta'] as String?)?.trim() ?? '';
    final String sNombre       = (oBody['nombre'] as String?)?.trim() ?? '';

    if (sNumeroCuenta.isEmpty) return _error(400, 'Número de cuenta es obligatorio');
    if (!_esFormatoCuenta(sNumeroCuenta)) return _error(400, 'Formato de cuenta inválido (99.99.99.99.99)');
    if (sNombre.isEmpty) return _error(400, 'Nombre es obligatorio');
    if (sNombre.length > 40) return _error(400, 'Nombre demasiado largo (máximo 40 caracteres)');
    if (sNumeroSub.isNotEmpty) {
      if (!RegExp(r'^\d{5}$').hasMatch(sNumeroSub)) return _error(400, 'Número de subcuenta debe tener 5 dígitos');
      if (int.parse(sNumeroSub) < 1) return _error(400, 'Número de subcuenta debe estar entre 00001 y 99999');
    }

    final String sNumeroCuentaNorm = _normalizarNumeroCuenta(sNumeroCuenta);

    final int iGrupos = sNumeroCuentaNorm.split('.').length;
    final int iNivel  = iGrupos + (sNumeroSub.isNotEmpty ? 1 : 0);

    if (iNivel > 5) return _error(400, 'La cuenta no puede superar el nivel 5');
    if (sNumeroSub.isNotEmpty && iGrupos >= 5) return _error(400, 'No se pueden crear subcuentas de cuentas de nivel 5');

    // Asentable: forzado 'T' si es subcuenta; si no, respeta lo que vino ('S'/'N' o 'T'/'F').
    final String sAsentable = sNumeroSub.isNotEmpty ? 'T' : _siNoToTF(oBody['asentable'] ?? 'S');

    // Nombre normalizado según asentable (mayúsculas si no asentable, Title Case si asentable).
    final String sNombreNorm = _normalizarNombreCuenta(sNombre, sAsentable);

    // Árbol alternativo (opcional): todo o nada.
    final String sAltNum      = _normalizarNumeroCuenta((oBody['numeroCuentaAlt'] as String?)?.trim() ?? '');
    final String sAltSub      = (oBody['numeroSubcuentaAlt'] as String?)?.trim() ?? '';

    final String sAltNom      = (oBody['nombreAlt'] as String?)?.trim() ?? '';
    final String sAltAsentRaw = (oBody['asentableAlt'] as String?)?.trim() ?? '';
    final bool bTieneAlgoAlt  = sAltNum.isNotEmpty || sAltSub.isNotEmpty || sAltNom.isNotEmpty || sAltAsentRaw.isNotEmpty;
    final bool bTieneAlt      = sAltNum.isNotEmpty;
    if (!bTieneAlt && bTieneAlgoAlt) return _error(400, 'Debe completar el número de cuenta alternativo si completa otros campos');
    if (bTieneAlt && sAltNom.isEmpty) return _error(400, 'Nombre de la cuenta alternativa es obligatorio');
    if (bTieneAlt) {
      if (!_esFormatoCuenta(sAltNum)) return _error(400, 'Formato de cuenta alternativa inválido (99.99.99.99.99)');
      if (sAltNom.length > 40) return _error(400, 'Nombre alternativo demasiado largo (máximo 40 caracteres)');
      if (sAltSub.isNotEmpty && !RegExp(r'^\d{5}$').hasMatch(sAltSub)) return _error(400, 'Número de subcuenta alternativo debe tener 5 dígitos');
      if (sAltSub.isNotEmpty && int.parse(sAltSub) < 1) return _error(400, 'Número de subcuenta alternativo debe estar entre 00001 y 99999');
    }

    int?   iAltNivel = null;
    String sAltAsent = '';
    if (bTieneAlt) {
      final int iAltGrupos = sAltNum.split('.').length;
      iAltNivel = iAltGrupos + (sAltSub.isNotEmpty ? 1 : 0);
      if (iAltNivel > 5) return _error(400, 'La cuenta alternativa no puede superar el nivel 5');
      if (sAltSub.isNotEmpty && iAltGrupos >= 5) return _error(400, 'No se pueden crear subcuentas alternativas de cuentas de nivel 5');
      sAltAsent = sAltSub.isNotEmpty ? 'T' : _siNoToTF(sAltAsentRaw.isEmpty ? 'S' : sAltAsentRaw);
    }
    final String sAltNomNorm = bTieneAlt ? _normalizarNombreCuenta(sAltNom, sAltAsent) : '';

    final int iIdentificador = _toInt(oBody['identificador']);
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);

    try {
      // Sucursal debe existir.
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'Sucursal no existe');

      // Duplicado por UQ_CUENTAS (SERVID, ANOEJE, IDESUC, NUMERO, NUMSUB).
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal '
        'AND CUE_NUMERO = ${FirebirdService.escape(sNumeroCuentaNorm)} AND CUE_NUMSUB = ${FirebirdService.escape(sNumeroSub)} AND CUE_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una cuenta con ese número y subcuenta para este ejercicio y sucursal');
      // CUE_IDESUP / CUE_IDEALS: el frontend envía el IDENTIFICADOR del padre ya resuelto (regla: la existencia de un registro SIEMPRE se valida por identificador, jamás por nombre/número). El backend valida que exista y usa ese ID como CUE_IDESUP/CUE_IDEALS.
      final int iCuentaSuperiorId    = _toInt(oBody['cuentaSuperiorId']);

    // ignore: avoid_print
    print('DEBUG _grabarCuenta BACKEND: cuentaSuperiorId=$iCuentaSuperiorId body=$oBody');

      final int iCuentaSuperiorAltId = _toInt(oBody['cuentaSuperiorAltId']);

      int? iIdesup;
      if (iNivel > 1) {
        if (iCuentaSuperiorId <= 0) return _error(400, 'Cuenta de nivel superior es obligatoria');
        final List<Map<String, dynamic>> lstPadre = await oDb.query(
          'SELECT CUE_ASENTA FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_IDENTI = $iCuentaSuperiorId',
        );
        if (lstPadre.isEmpty) return _error(400, 'La cuenta de nivel superior no existe');
        if ((lstPadre.first['cue_asenta'] ?? '').toString() != 'F') {
          return _error(400, 'Solo las cuentas no asentables pueden tener cuentas de nivel superior');
        }
        iIdesup = iCuentaSuperiorId;
      }

      int? iIdeals;
      if (bTieneAlt && iAltNivel != null && iAltNivel > 1) {
        if (iCuentaSuperiorAltId <= 0) return _error(400, 'Cuenta de nivel superior alternativa es obligatoria');
        final List<Map<String, dynamic>> lstPadreAlt = await oDb.query(
          'SELECT CUE_ALTASE FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_IDENTI = $iCuentaSuperiorAltId',
        );
        if (lstPadreAlt.isEmpty) return _error(400, 'La cuenta de nivel superior alternativa no existe');
        if ((lstPadreAlt.first['cue_altase'] ?? '').toString() != 'F') {
          return _error(400, 'Solo las cuentas alternativas no asentables pueden tener cuentas de nivel superior');
        }
        iIdeals = iCuentaSuperiorAltId;
      }

      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_CUENTA('
          '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, '
          '${FirebirdService.escape(sNumeroCuenta)}, ${FirebirdService.escape(sNumeroSub)}, ${FirebirdService.escape(sNombreNorm)}, '
          '${iIdesup == null ? 'NULL' : '$iIdesup'}, $iNivel, '
          "'$sAsentable', "
          '${bTieneAlt ? FirebirdService.escape(sAltNum) : 'NULL'}, '
          '${bTieneAlt ? FirebirdService.escape(sAltSub) : 'NULL'}, '
          '${bTieneAlt ? FirebirdService.escape(sAltNomNorm) : 'NULL'}, '
          '${iIdeals == null ? 'NULL' : '$iIdeals'}, '
          '${iAltNivel == null ? 'NULL' : '$iAltNivel'}, '
          '${bTieneAlt ? "'$sAltAsent'" : 'NULL'})',
      );

      // Si fue INSERT (identificador=0) recuperar el ID generado por el trigger para devolvérselo al frontend.
      int iNuevoId = iIdentificador;
      if (iNuevoId == 0) {
        final List<Map<String, dynamic>> lstNuevo = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal '
        'AND CUE_NUMERO = ${FirebirdService.escape(sNumeroCuentaNorm)} AND CUE_NUMSUB = ${FirebirdService.escape(sNumeroSub)} AND CUE_IDENTI <> $iIdentificador',
        );
        if (lstNuevo.isNotEmpty) iNuevoId = lstNuevo.first['cue_identi'] as int;
      }
      return _json(<String, dynamic>{'identificador': iNuevoId});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('E_CUENTA_CON_HIJAS_UPD')) return _error(400, 'Esta cuenta no se puede modificar porque tiene cuentas hijas');
      if (sMsg.contains('E_PADRE_NO_EXISTE'))     return _error(400, 'La cuenta de nivel superior no existe');
      if (sMsg.contains('E_PADRE_ASENTABLE'))     return _error(400, 'Solo las cuentas no asentables pueden tener cuentas de nivel superior');
      if (sMsg.contains('UQ_CUENTAS') || sMsg.contains('violation of UNIQUE') || sMsg.contains('unique key')) {
        return _error(400, 'Ya existe una cuenta con ese número y subcuenta para este ejercicio y sucursal');
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/cuentas/<servid>/<identi>. Si la cuenta tiene hijas (principal o alternativo), el trigger BD_CUENTAS_PROTEGE lanza E_CUENTA_CON_HIJAS_DEL y devolvemos 400 con mensaje claro. NO hace soft-delete (regla: cuenta con hijas no se borra, ni lógica ni físicamente).
  Future<Response> _borrarCuenta(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute('DELETE FROM CUENTAS WHERE CUE_SERVID = $iServidor AND CUE_IDENTI = $iIdenti');
      return _json(null);
    } on FirebirdException catch (oError) {
      if (oError.message.contains('E_CUENTA_CON_HIJAS_DEL')) {
        return _error(400, 'Esta cuenta no se puede eliminar porque tiene cuentas hijas');
      }
      if (oError.message.contains('foreign key') || oError.message.contains('FK_')) {
        return _error(400, 'La cuenta está en uso (tiene movimientos contables) y no se puede eliminar');
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Las cuentas de [lstCuentas] ordenadas para insertarlas de arriba hacia abajo: primero las raíces (o las que tienen un padre que no está en la lista) y después cada hija,
  /// recién cuando su padre ya está puesto. Recorre el árbol de CUE_IDESUP y no se confía en CUE_NIVELX, por si el árbol tuviera niveles desparejos. Lo que no se pueda ubicar
  /// (un ciclo en los datos) se agrega al final para que el script falle con el error real de la base.
  List<Map<String, dynamic>> _ordenarCuentasPadresAntesQueHijas(List<Map<String, dynamic>> lstCuentas) {
    final Set<int>                               setIds    = <int>{ for (final Map<String, dynamic> o in lstCuentas) _toInt(o['cue_identi']) };
    final Map<int, List<Map<String, dynamic>>>   mapHijas  = <int, List<Map<String, dynamic>>>{};
    final List<Map<String, dynamic>>             lstRaices = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> o in lstCuentas) {
      final int iId      = _toInt(o['cue_identi']);
      final int iIdPadre = _toInt(o['cue_idesup']);
      if (iIdPadre <= 0 || iIdPadre == iId || !setIds.contains(iIdPadre)) {
        lstRaices.add(o);
      } else {
        (mapHijas[iIdPadre] ??= <Map<String, dynamic>>[]).add(o);
      }
    }
    final List<Map<String, dynamic>> lstOrden   = <Map<String, dynamic>>[];
    final Set<int>                   setPuestas = <int>{};
    final List<Map<String, dynamic>> lstPila    = lstRaices.reversed.toList();
    while (lstPila.isNotEmpty) {
      final Map<String, dynamic> o = lstPila.removeLast();
      if (!setPuestas.add(_toInt(o['cue_identi']))) continue;
      lstOrden.add(o);
      final List<Map<String, dynamic>> lstHijas = mapHijas[_toInt(o['cue_identi'])] ?? <Map<String, dynamic>>[];
      for (final Map<String, dynamic> oHija in lstHijas.reversed) {
        lstPila.add(oHija);
      }
    }
    for (final Map<String, dynamic> o in lstCuentas) {
      if (setPuestas.add(_toInt(o['cue_identi']))) lstOrden.add(o);
    }
    return lstOrden;
  }

  /// La subcuenta tal como la exige el dominio D_NUMERO_SUBCUENTA (y CHK_CUENTAS1): vacía en las cuentas raíz o 5 dígitos entre 00001 y 99999.
  /// '1' se completa a '00001'; devuelve null cuando el valor no sirve ('00000', una letra o más de 5 dígitos).
  String? _normalizarSubcuentaCuenta(dynamic s1) {
    final String s2 = (s1 ?? '').toString().trim();
    if (s2.isEmpty) return '';
    if (!RegExp(r'^[0-9]{1,5}$').hasMatch(s2)) return null;
    final int iSub = int.parse(s2);
    if (iSub <= 0) return null;
    return iSub.toString().padLeft(5, '0');
  }

  /// El booleano de CUENTAS (dominio D_BOOLEAN: CHAR(1) con 'T' o 'F') aceptando las formas en que lo puede traer el origen; null si no se reconoce.
  String? _normalizarBooleanoCuenta(dynamic v) {
    if (v is bool) return v ? 'T' : 'F';
    final String s = (v ?? '').toString().trim().toUpperCase();
    if (s == 'T' || s == 'S' || s == 'SI' || s == 'TRUE' || s == '1') return 'T';
    if (s == 'F' || s == 'N' || s == 'NO' || s == 'FALSE' || s == '0') return 'F';
    return null;
  }

  /// El estado de la fila (dominio D_ESTADO_FILA: 'A' activa o 'I' inactiva); en blanco queda activa, como el DEFAULT de CUENTAS. Null si no se reconoce.
  String? _normalizarEstadoCuenta(dynamic v) {
    final String s = (v ?? '').toString().trim().toUpperCase();
    if (s.isEmpty) return 'A';
    if (s == 'A' || s == 'I') return s;
    return null;
  }

  /// Cómo se nombra una cuenta de origen en los mensajes de la copia: su número, su subcuenta y su nombre (nunca identificadores internos).
  String _getEtiquetaCuentaCopiar(Map<String, dynamic> o) {
    final String sNumero = (o['cue_numero'] ?? '').toString().trim();
    final String sSub    = (o['cue_numsub'] ?? '').toString().trim();
    final String sNombre = (o['cue_nombre'] ?? '').toString().trim();
    final String sCuenta = sSub.isEmpty ? sNumero : '$sNumero/$sSub';
    if (sCuenta.isEmpty) return '"$sNombre"';
    if (sNombre.isEmpty) return 'N° $sCuenta';
    return 'N° $sCuenta ("$sNombre")';
  }

  /// Traduce el error de la base que puede salir al copiar el Plan de Cuentas a un mensaje para el usuario (400). Devuelve null cuando el error es
  /// inesperado y corresponde un 500. Se compara en minúscula porque Firebird mezcla mayúsculas y minúsculas en sus textos, y los nombres de los CHECK se
  /// comprueban del más largo al más corto ('chk_cuentas' está dentro de chk_cuentas1 y chk_cuentas2).
  String? _getMensajeErrorCopiaCuentas(String sError) {
    final String s = sError.toLowerCase();
    if (s.contains('d_numero_subcuenta') || s.contains('chk_cuentas1')) {
      return 'Una cuenta de origen tiene una subcuenta inválida: la subcuenta va vacía o con 5 dígitos entre 00001 y 99999';
    }
    if (s.contains('chk_cuentas2'))  return 'Una cuenta de origen no tiene nombre';
    if (s.contains('chk_cuentas'))   return 'Una cuenta de origen no tiene número de cuenta';
    if (s.contains('d_nombre_040'))  return 'Una cuenta de origen tiene un nombre demasiado largo';
    if (s.contains('d_boolean'))     return 'Una cuenta de origen tiene un valor de asentable inválido (debe ser Sí o No)';
    if (s.contains('d_estado_fila')) return 'Una cuenta de origen tiene un estado inválido (debe ser Activa o Inactiva)';
    if (s.contains('pk_cuentas'))    return 'No se pudo reservar el identificador de una cuenta nueva: el generador CUENTAS_CUE_IDENTI_GEN está atrasado respecto de CUENTAS.CUE_IDENTI';
    if (s.contains('uq_cuentas') || s.contains('violation of primary or unique key') || s.contains('violation of unique') || s.contains('unique key')) {
      return 'El destino ya tiene una cuenta con el mismo número y subcuenta';
    }
    if (s.contains('violates check constraint')) return 'Una cuenta de origen no cumple las reglas de la base (revisa el número de cuenta, la subcuenta y el nombre)';
    if (s.contains('e_padre_no_existe'))  return 'La cuenta de nivel superior no existe en el destino';
    if (s.contains('e_padre_asentable'))  return 'Solo las cuentas no asentables pueden tener cuentas de nivel superior';
    if (s.contains('e_cuenta_con_hijas')) return 'Una cuenta tiene cuentas hijas en el destino';
    return null;
  }

  /// POST /api/conta/cuentas/copiar. Body: { ejercicioOrigen, sucursalOrigen, ejercicioDestino, sucursalDestino } (años de 4 dígitos e identificadores de sucursal).
  /// Copia el Plan de Cuentas del ejercicio y la sucursal de origen al ejercicio y la sucursal de destino con su árbol (principal y alternativo), sus nombres, su estado y su
  /// condición de asentable. El destino tiene que estar vacío (no se pisa un Plan que ya tenga cuentas) y el origen tiene que tener cuentas. Los identificadores nuevos se
  /// reservan en el generador CUENTAS_CUE_IDENTI_GEN (el mismo del trigger BI_CUENTAS_CUE_IDENTI) y las filas se insertan de arriba hacia abajo (por nivel) para que el padre
  /// exista antes que sus hijas; el árbol alternativo (CUE_IDEALS) se enlaza después con un UPDATE, porque el padre alternativo puede estar en otro nivel del árbol
  /// principal. Todo va en un solo script con SET BAIL ON: si una fila falla no queda ninguna. Devuelve { cantidad } con las cuentas copiadas.
  /// Cada fila de origen se valida y normaliza antes de armar el script (número con la regla de BIU_CUENTAS_NORMALIZA, subcuenta de 5 dígitos o vacía,
  /// asentable T/F y estado A/I): un dato que no entra en el modelo responde 400 nombrando la cuenta en lugar de un 500 de la base (ver
  /// _getMensajeErrorCopiaCuentas para los errores que igual salen del servidor).
  Future<Response> _copiarCuentas(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iEjercicioOrigen  = _toInt(oBody['ejercicioOrigen']);
    final int iSucursalOrigen   = _toInt(oBody['sucursalOrigen']);
    final int iEjercicioDestino = _toInt(oBody['ejercicioDestino']);
    final int iSucursalDestino  = _toInt(oBody['sucursalDestino']);

    if (iEjercicioOrigen  < 2020 || iEjercicioOrigen  > DateTime.now().year) return _error(400, 'Ejercicio de origen inválido');
    if (iEjercicioDestino < 2020 || iEjercicioDestino > DateTime.now().year) return _error(400, 'Ejercicio de destino inválido');
    if (iSucursalOrigen  <= 0) return _error(400, 'Sucursal de origen es obligatoria');
    if (iSucursalDestino <= 0) return _error(400, 'Sucursal de destino es obligatoria');
    if (iEjercicioOrigen == iEjercicioDestino && iSucursalOrigen == iSucursalDestino) {
      return _error(400, 'El origen y el destino son el mismo ejercicio y la misma sucursal');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Las dos sucursales tienen que existir.
      for (final int iSucursal in <int>[iSucursalOrigen, iSucursalDestino]) {
        final List<Map<String, dynamic>> lstSuc = await oDb.query(
          'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
        );
        if (lstSuc.isEmpty) return _error(400, 'Sucursal no existe');
      }

      // El destino tiene que estar vacío: la copia no pisa cuentas que ya existan.
      final List<Map<String, dynamic>> lstDestino = await oDb.query(
        'SELECT FIRST 1 CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicioDestino AND CUE_IDESUC = $iSucursalDestino',
      );
      if (lstDestino.isNotEmpty) {
        return _error(400, 'El Plan de Cuentas del ejercicio y la sucursal de destino ya tiene cuentas: la copia se hace sobre un destino vacío');
      }

      // Las cuentas de origen, de arriba hacia abajo (el padre antes que sus hijas).
      final List<Map<String, dynamic>> lstOrigen = await oDb.query(
        'SELECT CUE_IDENTI, CUE_NUMERO, CUE_NUMSUB, CUE_NOMBRE, CUE_IDESUP, CUE_NIVELX, CUE_ASENTA, CUE_ALTNUM, CUE_ALTSUB, CUE_ALTNOM, CUE_IDEALS, CUE_ALTNIV, '
        'CUE_ALTASE, CUE_ESTADO FROM CUENTAS '
        'WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicioOrigen AND CUE_IDESUC = $iSucursalOrigen '
        'ORDER BY CUE_NIVELX, CUE_NUMERO, CUE_NUMSUB',
      );
      if (lstOrigen.isEmpty) return _error(400, 'No hay cuentas para copiar en el ejercicio y la sucursal de origen');
      // Las filas se insertan de arriba hacia abajo (la raíz primero y cada hija cuando su padre ya existe): el trigger BIU_CUENTAS_VALIDA_PADRE rechaza una cuenta cuyo padre
      // todavía no está en la tabla, así que el orden lo da el árbol de CUE_IDESUP y no el ORDER BY de la consulta.
      final List<Map<String, dynamic>> lstOrden = _ordenarCuentasPadresAntesQueHijas(lstOrigen);
      // Identificadores nuevos: se reserva un bloque del generador de CUENTAS (el mismo que usa el trigger BI_CUENTAS_CUE_IDENTI), así el árbol se arma en memoria y la copia
      // es un solo script atómico. El generador tiene que estar por encima del mayor CUE_IDENTI de la base: en los tenants viejos puede haber quedado atrasado y
      // entonces los identificadores nuevos chocarían con filas que ya existen (PK_CUENTAS), así que si está atrasado se adelanta antes de reservar el bloque.
      final List<Map<String, dynamic>> lstMaxId = await oDb.query('SELECT MAX(CUE_IDENTI) AS MAXIMO FROM CUENTAS');
      final int iMaxId = _toInt(lstMaxId.isNotEmpty ? lstMaxId.first['maximo'] : 0);
      final List<Map<String, dynamic>> lstGenId = await oDb.query('SELECT GEN_ID(CUENTAS_CUE_IDENTI_GEN, 0) AS VALOR FROM RDB\$DATABASE');
      final int iGenId = _toInt(lstGenId.isNotEmpty ? lstGenId.first['valor'] : 0);
      if (iMaxId > iGenId) await oDb.execute('SET GENERATOR CUENTAS_CUE_IDENTI_GEN TO $iMaxId');
      final int iCantidad = lstOrden.length;
      final List<Map<String, dynamic>> lstGenerador = await oDb.query('SELECT GEN_ID(CUENTAS_CUE_IDENTI_GEN, $iCantidad) AS ID_GENERADOR FROM RDB\$DATABASE');
      final int iUltimoId = _toInt(lstGenerador.first['id_generador']);
      final int iPrimerId = iUltimoId - iCantidad + 1;
      final Map<int, int> mapIdNuevo = <int, int>{};
      for (int i = 0; i < iCantidad; i++) {
        mapIdNuevo[_toInt(lstOrden[i]['cue_identi'])] = iPrimerId + i;
      }

      final StringBuffer oScript    = StringBuffer('SET BAIL ON;\n');
      final StringBuffer oScriptAlt = StringBuffer();
      for (final Map<String, dynamic> o in lstOrden) {
        final int    iId       = mapIdNuevo[_toInt(o['cue_identi'])]!;
        final int?   iPadre    = mapIdNuevo[_toInt(o['cue_idesup'])];
        final int?   iPadreAlt = mapIdNuevo[_toInt(o['cue_ideals'])];
        // Los valores se normalizan con las mismas reglas que los dominios y los triggers de CUENTAS (BIU_CUENTAS_NORMALIZA, D_BOOLEAN, D_ESTADO_FILA,
        // D_NUMERO_SUBCUENTA) y, si alguno no sirve, se responde 400 nombrando la cuenta, en lugar de dejar que el INSERT falle con un 500 de la base.
        // CUE_NUMERO, CUE_NUMSUB y CUE_NOMBRE son NOT NULL y no tienen valor por defecto: el parser de isql devuelve null cuando el texto viene en blanco
        // (las cuentas raíz tienen la subcuenta en blanco), así que se escriben como texto vacío y nunca como NULL.
        final String  sEtiqueta = _getEtiquetaCuentaCopiar(o);
        final String  sNumero   = _normalizarNumeroCuenta((o['cue_numero'] ?? '').toString());
        final String  sNombre   = (o['cue_nombre'] ?? '').toString().trim();
        final String? sNumSub   = _normalizarSubcuentaCuenta(o['cue_numsub']);
        final String? sAsenta   = o['cue_asenta'] == null ? 'F' : _normalizarBooleanoCuenta(o['cue_asenta']);
        final String? sEstado   = _normalizarEstadoCuenta(o['cue_estado']);
        final String? sAltSub   = o['cue_altsub'] == null ? null : _normalizarSubcuentaCuenta(o['cue_altsub']);
        final String? sAltAse   = o['cue_altase'] == null ? null : _normalizarBooleanoCuenta(o['cue_altase']);
        if (sNumero.isEmpty) return _error(400, 'La cuenta $sEtiqueta no tiene número de cuenta: no se puede copiar');
        if (sNombre.isEmpty) return _error(400, 'La cuenta $sEtiqueta no tiene nombre: no se puede copiar');
        if (sNumSub == null) return _error(400, 'La cuenta $sEtiqueta tiene una subcuenta inválida: la subcuenta va vacía o con 5 dígitos entre 00001 y 99999');
        if (o['cue_altsub'] != null && sAltSub == null) {
          return _error(400, 'La cuenta $sEtiqueta tiene una subcuenta alternativa inválida: la subcuenta va vacía o con 5 dígitos entre 00001 y 99999');
        }
        if (sAsenta == null) return _error(400, 'La cuenta $sEtiqueta tiene un valor de asentable inválido (debe ser Sí o No)');
        if (o['cue_altase'] != null && sAltAse == null) {
          return _error(400, 'La cuenta $sEtiqueta tiene un valor de asentable alternativo inválido (debe ser Sí o No)');
        }
        if (sEstado == null) return _error(400, 'La cuenta $sEtiqueta tiene un estado inválido (debe ser Activa o Inactiva)');
        oScript.write(
          'INSERT INTO CUENTAS (CUE_SERVID, CUE_IDENTI, CUE_ANOEJE, CUE_IDESUC, CUE_NUMERO, CUE_NUMSUB, CUE_NOMBRE, CUE_IDESUP, CUE_NIVELX, CUE_ASENTA, '
          'CUE_ALTNUM, CUE_ALTSUB, CUE_ALTNOM, CUE_IDEALS, CUE_ALTNIV, CUE_ALTASE, CUE_ESTADO) VALUES ('
          '${Config.servidorNro}, $iId, $iEjercicioDestino, $iSucursalDestino, ${FirebirdService.escape(sNumero)}, '
          '${FirebirdService.escape(sNumSub)}, ${FirebirdService.escape(sNombre)}, ${iPadre == null ? 'NULL' : '$iPadre'}, '
          '${_toInt(o['cue_nivelx'])}, ${FirebirdService.escape(sAsenta)}, '
          '${FirebirdService.escape(o['cue_altnum'])}, ${sAltSub == null ? 'NULL' : FirebirdService.escape(sAltSub)}, ${FirebirdService.escape(o['cue_altnom'])}, NULL, '
          '${o['cue_altniv'] == null ? 'NULL' : '${_toInt(o['cue_altniv'])}'}, ${sAltAse == null ? 'NULL' : FirebirdService.escape(sAltAse)}, '
          '${FirebirdService.escape(sEstado)});\n',
        );
        // Árbol alternativo: el padre alternativo puede estar en otro nivel del árbol principal, así que su identificador nuevo se enlaza después de insertar todas las filas.
        // La fila se busca por su CUE_IDENTI nuevo (no por número y subcuenta: la subcuenta puede venir en blanco y la comparación con CHAR(5) no es confiable).
        if (iPadreAlt != null) {
          oScriptAlt.write(
            'UPDATE CUENTAS SET CUE_IDEALS = $iPadreAlt WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicioDestino '
            'AND CUE_IDESUC = $iSucursalDestino AND CUE_IDENTI = $iId;\n',
          );
        }
      }
      oScript.write(oScriptAlt);
      await oDb.execute(oScript.toString());
      return _json(<String, dynamic>{'cantidad': iCantidad});
    } on FirebirdException catch (oError) {
      final String? sMensaje = _getMensajeErrorCopiaCuentas(oError.message);
      if (sMensaje != null) return _error(400, sMensaje);
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── CUENTAS ASIGNADAS (cuentas para los procesos automáticos: compras, ventas, cierre) ──

  /// Las 33 cuentas asignables: [clave JSON, columna ID de CUENTAS_ASIG, columna etiqueta de V_CONTA_ABM_CUENTAS_ASIG].
  /// El orden es el de los parámetros del SP_CONTA_GRABAR_CUENTAS_ASIG (y el de la pantalla Cuentas Asignadas: 7 pestañas).
  static const List<List<String>> _listCuentasAsig = <List<String>>[
    <String>['caja',                  'CUA_IDECAJ', 'CUA_NSNCAJ'],
    <String>['ivaCredito10',          'CUA_IDEIC1', 'CUA_NSNIC1'],
    <String>['ivaCredito5',           'CUA_IDEIC5', 'CUA_NSNIC5'],
    <String>['ivaDebito10',           'CUA_IDEID1', 'CUA_NSNID1'],
    <String>['ivaDebito5',            'CUA_IDEID5', 'CUA_NSNID5'],
    <String>['mercaderiasExentas',    'CUA_IDEMEX', 'CUA_NSNMEX'],
    <String>['mercaderiasGravadas10', 'CUA_IDEM10', 'CUA_NSNM10'],
    <String>['mercaderiasGravadas5',  'CUA_IDEM05', 'CUA_NSNM05'],
    <String>['ventasExentas',         'CUA_IDEVEX', 'CUA_NSNVEX'],
    <String>['ventasGravadas10',      'CUA_IDEV10', 'CUA_NSNV10'],
    <String>['ventasGravadas5',       'CUA_IDEV05', 'CUA_NSNV05'],
    <String>['debeVentaContado',      'CUA_IDEDCO', 'CUA_NSNDCO'],
    <String>['debeVentaCredito',      'CUA_IDEDCR', 'CUA_NSNDCR'],
    <String>['haberCompraContado',    'CUA_IDEHCO', 'CUA_NSNHCO'],
    <String>['haberCompraCredito',    'CUA_IDEHCR', 'CUA_NSNHCR'],
    <String>['resultadosEjercicio',   'CUA_IDEREJ', 'CUA_NSNREJ'],
    // ── Retenciones a Clientes ──
    <String>['retencionIvaCreditoFiscal',          'CUA_IDERIC', 'CUA_NSNRIC'],
    <String>['retencionRenta',                     'CUA_IDERRE', 'CUA_NSNRRE'],
    <String>['retencionLey3439',                   'CUA_IDELEY', 'CUA_NSNLEY'],
    <String>['haberRetencionClienteContado',       'CUA_IDEHFC', 'CUA_NSNHFC'],
    <String>['haberRetencionClienteCredito',       'CUA_IDEHFR', 'CUA_NSNHFR'],
    // ── Retenciones a Proveedores ──
    <String>['debeRetencionProveedorContado',      'CUA_IDEDPC', 'CUA_NSNDPC'],
    <String>['debeRetencionProveedorCredito',      'CUA_IDEDPR', 'CUA_NSNDPR'],
    <String>['retencionProveedorIvaCreditoFiscal', 'CUA_IDEPIC', 'CUA_NSNPIC'],
    <String>['retencionProveedorImpuestos',        'CUA_IDEPRI', 'CUA_NSNPRI'],
    <String>['retencionRentaProveedorContado',     'CUA_IDERRC', 'CUA_NSNRRC'],
    <String>['retencionRentaProveedorCredito',     'CUA_IDERRR', 'CUA_NSNRRR'],
    <String>['haberRetencionRentaProveedor',       'CUA_IDEHRR', 'CUA_NSNHRR'],
    <String>['haberArticulo10Ley125',              'CUA_IDEA10', 'CUA_NSNA10'],
    // ── Cobranzas ──
    <String>['debeCobranza',                       'CUA_IDECOD', 'CUA_NSNCOD'],
    <String>['haberCobranza',                      'CUA_IDECOH', 'CUA_NSNCOH'],
    // ── Pagos ──
    <String>['debePago',                           'CUA_IDEPAD', 'CUA_NSNPAD'],
    <String>['haberPago',                          'CUA_IDEPAH', 'CUA_NSNPAH'],
  ];

  /// GET /api/conta/cuentas-asignadas. Lista los registros de CUENTAS_ASIG del tenant. Cada una de las 33 cuentas viaja como id (0 = sin asignar) y '<clave>Etiqueta' con el texto de la vista ('' si está sin asignar).
  Future<Response> _listarCuentasAsignadas(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final String sColumnas = _listCuentasAsig.map((List<String> c) => '${c[1]}, ${c[2]}').join(', ');
      final List<Map<String, dynamic>> lst = await oDb.query(
        'SELECT CUA_SERVID, CUA_IDENTI, CUA_ANOEJE, CUA_IDESUC, CUA_CODSUC, CUA_NOMSUC, CUA_CNSUCU, $sColumnas '
        'FROM V_CONTA_ABM_CUENTAS_ASIG WHERE CUA_SERVID = ${Config.servidorNro} ORDER BY CUA_ANOEJE DESC, CUA_CODSUC',
      );
      return _json(lst.map(_cuentaAsignadaDesdeFila).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_CUENTAS_ASIG al JSON. Las 33 cuentas van como int (0 = sin asignar) + '<clave>Etiqueta'.
  Map<String, dynamic> _cuentaAsignadaDesdeFila(Map<String, dynamic> o) {
    final Map<String, dynamic> oJson = <String, dynamic>{
      'servidor'         : _toInt(o['cua_servid']),
      'identificador'    : _toInt(o['cua_identi']),
      'ejercicio'        : _toInt(o['cua_anoeje']),
      'sucursal'         : _toInt(o['cua_idesuc']),
      'sucursalCodigo'   : (o['cua_codsuc'] ?? '').toString().trim(),
      'sucursalNombre'   : (o['cua_nomsuc'] ?? '').toString(),
      'sucursalEtiqueta' : (o['cua_cnsucu'] ?? '').toString(),
    };
    for (final List<String> c in _listCuentasAsig) {
      final int iId = _toInt(o[c[1].toLowerCase()]);
      oJson[c[0]] = iId;
      oJson['${c[0]}Etiqueta'] = iId > 0 ? (o[c[2].toLowerCase()] ?? '').toString() : '';
    }
    return oJson;
  }

  /// POST /api/conta/cuentas-asignadas. Body: { identificador, ejercicio, sucursal, caja, ivaCredito10, ..., haberPago } (las 33 cuentas como int; 0 = sin asignar).
  /// Validaciones: ejercicio 2020..año actual; sucursal existente; al menos una cuenta asignada; cada cuenta asignada debe existir en el Plan asentable del mismo servidor + ejercicio + sucursal;
  /// no puede haber dos registros con el mismo ejercicio y sucursal (UQ_CUENTAS_ASIG). Ejecuta SP_CONTA_GRABAR_CUENTAS_ASIG y, si fue INSERT, devuelve { identificador } del registro nuevo.
  Future<Response> _grabarCuentaAsignada(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    final int iSucursal      = _toInt(oBody['sucursal']);

    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Las 33 cuentas en el orden del SP; 0 = sin asignar.
    final List<int> listIds = <int>[];
    for (final List<String> c in _listCuentasAsig) {
      final int iId = _toInt(oBody[c[0]]);
      if (iId < 0) return _error(400, 'Cuenta inválida (${c[0]})');
      listIds.add(iId);
    }
    if (listIds.every((int iId) => iId == 0)) return _error(400, 'Debes asignar al menos una cuenta');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // La sucursal debe existir.
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'Sucursal no existe');

      // Duplicado por UQ_CUENTAS_ASIG (SERVID, ANOEJE, IDESUC).
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT CUA_IDENTI FROM CUENTAS_ASIG WHERE CUA_SERVID = ${Config.servidorNro} AND CUA_ANOEJE = $iEjercicio AND CUA_IDESUC = $iSucursal AND CUA_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe un registro para ese ejercicio y sucursal');

      // Cada cuenta asignada debe existir en el Plan del mismo servidor + ejercicio + sucursal y ser asentable.
      final Set<int> setIds = listIds.where((int iId) => iId > 0).toSet();
      if (setIds.isNotEmpty) {
        final List<Map<String, dynamic>> lstPlan = await oDb.query(
          'SELECT CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal '
          "AND CUE_ASENTA = 'T' AND CUE_IDENTI IN (${setIds.join(', ')})",
        );
        final Set<int> setIdsPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
        if (!setIds.every(setIdsPlan.contains)) return _error(400, 'Algunas cuentas no pertenecen al Plan asentable de este ejercicio y sucursal');
      }

      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_CUENTAS_ASIG('
          '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, '
          '${listIds.join(', ')})',
      );

      // Si fue INSERT (identificador=0) recuperar el ID generado por el trigger para devolvérselo al frontend.
      int iNuevoId = iIdentificador;
      if (iNuevoId == 0) {
        final List<Map<String, dynamic>> lstNuevo = await oDb.query(
          'SELECT CUA_IDENTI FROM CUENTAS_ASIG WHERE CUA_SERVID = ${Config.servidorNro} AND CUA_ANOEJE = $iEjercicio AND CUA_IDESUC = $iSucursal',
        );
        if (lstNuevo.isNotEmpty) iNuevoId = _toInt(lstNuevo.first['cua_identi']);
      }
      return _json(<String, dynamic>{'identificador': iNuevoId});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_CUENTAS_ASIG') || sMsg.contains('violation of UNIQUE') || sMsg.contains('unique key')) {
        return _error(400, 'Ya existe un registro para ese ejercicio y sucursal');
      }
      if (sMsg.contains('FK_CUENTAS_ASIG') || sMsg.contains('foreign key')) {
        return _error(400, 'La sucursal no existe');
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/cuentas-asignadas/<servid>/<identi>. Borrado físico: CUENTAS_ASIG no maneja estado ni tiene tablas que la referencien.
  Future<Response> _borrarCuentaAsignada(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      await oDb.execute('DELETE FROM CUENTAS_ASIG WHERE CUA_SERVID = $iServidor AND CUA_IDENTI = $iIdenti');
      return _json(null);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// POST /api/conta/cuentas-asignadas/copiar. Body: { ejercicioOrigen, sucursalOrigen, ejercicioDestino, sucursalDestino } (años de 4 dígitos e identificadores de
  /// sucursal). Copia las 33 cuentas asignadas del ejercicio y la sucursal de origen al ejercicio y la sucursal de destino: cada cuenta se traduce a la del MISMO número y
  /// subcuenta del Plan de Cuentas del destino (las Cuentas Asignadas guardan el identificador de CUENTAS y ese identificador es distinto en cada ejercicio y sucursal). El
  /// registro de destino no puede existir, el Plan del destino tiene que existir (se copia antes desde Plan de Cuentas) y cada cuenta traducida tiene que ser asentable en él.
  /// Graba con SP_CONTA_GRABAR_CUENTAS_ASIG (identificador 0: lo asigna el trigger) y devuelve { identificador } del registro nuevo.
  Future<Response> _copiarCuentasAsignadas(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iEjercicioOrigen  = _toInt(oBody['ejercicioOrigen']);
    final int iSucursalOrigen   = _toInt(oBody['sucursalOrigen']);
    final int iEjercicioDestino = _toInt(oBody['ejercicioDestino']);
    final int iSucursalDestino  = _toInt(oBody['sucursalDestino']);

    if (iEjercicioOrigen  < 2020 || iEjercicioOrigen  > DateTime.now().year) return _error(400, 'Ejercicio de origen inválido');
    if (iEjercicioDestino < 2020 || iEjercicioDestino > DateTime.now().year) return _error(400, 'Ejercicio de destino inválido');
    if (iSucursalOrigen  <= 0) return _error(400, 'Sucursal de origen es obligatoria');
    if (iSucursalDestino <= 0) return _error(400, 'Sucursal de destino es obligatoria');
    if (iEjercicioOrigen == iEjercicioDestino && iSucursalOrigen == iSucursalDestino) {
      return _error(400, 'El origen y el destino son el mismo ejercicio y la misma sucursal');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Las dos sucursales tienen que existir.
      for (final int iSucursal in <int>[iSucursalOrigen, iSucursalDestino]) {
        final List<Map<String, dynamic>> lstSuc = await oDb.query(
          'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
        );
        if (lstSuc.isEmpty) return _error(400, 'Sucursal no existe');
      }

      // El registro de las Cuentas Asignadas del origen (las 33 cuentas, en el orden del SP).
      final String sColumnasCuentas = _listCuentasAsig.map((List<String> c) => c[1]).join(', ');
      final List<Map<String, dynamic>> lstOrigen = await oDb.query(
        'SELECT CUA_IDENTI, $sColumnasCuentas FROM CUENTAS_ASIG '
        'WHERE CUA_SERVID = ${Config.servidorNro} AND CUA_ANOEJE = $iEjercicioOrigen AND CUA_IDESUC = $iSucursalOrigen',
      );
      if (lstOrigen.isEmpty) return _error(400, 'No hay Cuentas Asignadas para el ejercicio y la sucursal de origen');

      // El registro de destino no puede existir (UQ_CUENTAS_ASIG: uno por ejercicio y sucursal).
      final List<Map<String, dynamic>> lstDestino = await oDb.query(
        'SELECT FIRST 1 CUA_IDENTI FROM CUENTAS_ASIG WHERE CUA_SERVID = ${Config.servidorNro} AND CUA_ANOEJE = $iEjercicioDestino AND CUA_IDESUC = $iSucursalDestino',
      );
      if (lstDestino.isNotEmpty) return _error(400, 'Ya existe un registro de Cuentas Asignadas para el ejercicio y la sucursal de destino');

      // El Plan del destino tiene que existir: las cuentas asignadas se traducen por número y subcuenta.
      final List<Map<String, dynamic>> lstPlanDestino = await oDb.query(
        'SELECT FIRST 1 CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicioDestino AND CUE_IDESUC = $iSucursalDestino',
      );
      if (lstPlanDestino.isEmpty) {
        return _error(400, 'El Plan de Cuentas del ejercicio y la sucursal de destino está vacío: cópialo primero desde el Plan de Cuentas');
      }
      // Traducción de cada cuenta de origen a la del destino: mismo número de cuenta y de subcuenta, y asentable en el destino.
      final List<Map<String, dynamic>> lstMapa = await oDb.query(
        'SELECT O.CUE_IDENTI AS ID_ORIGEN, O.CUE_NUMERO AS NUM_CUENTA, O.CUE_NUMSUB AS NUM_SUBCU, D.CUE_IDENTI AS ID_DESTINO, D.CUE_ASENTA AS ASENTA_DESTINO '
        'FROM CUENTAS O LEFT JOIN CUENTAS D ON D.CUE_SERVID = O.CUE_SERVID AND D.CUE_ANOEJE = $iEjercicioDestino AND D.CUE_IDESUC = $iSucursalDestino '
        'AND D.CUE_NUMERO = O.CUE_NUMERO AND D.CUE_NUMSUB = O.CUE_NUMSUB '
        'WHERE O.CUE_SERVID = ${Config.servidorNro} AND O.CUE_ANOEJE = $iEjercicioOrigen AND O.CUE_IDESUC = $iSucursalOrigen',
      );
      final Map<int, int>    mapIdDestino = <int, int>{};
      final Map<int, String> mapNumero    = <int, String>{};
      for (final Map<String, dynamic> o in lstMapa) {
        final int iIdOrigen = _toInt(o['id_origen']);
        mapNumero[iIdOrigen] = '${(o['num_cuenta'] ?? '').toString().trim()}${(o['num_subcu'] ?? '').toString().trim().isEmpty ? '' : ' ${(o['num_subcu'] ?? '').toString().trim()}'}';
        final int iIdDestino = _toInt(o['id_destino']);
        if (iIdDestino > 0 && (o['asenta_destino'] ?? '').toString() == 'T') mapIdDestino[iIdOrigen] = iIdDestino;
      }

      // Las 33 cuentas traducidas, en el orden de los parámetros del SP (0 = sin asignar).
      final List<int>    listIds       = <int>[];
      final List<String> listFaltantes = <String>[];
      for (final List<String> c in _listCuentasAsig) {
        final int iIdOrigen = _toInt(lstOrigen.first[c[1].toLowerCase()]);
        if (iIdOrigen <= 0) {
          listIds.add(0);
          continue;
        }
        final int iIdDestino = mapIdDestino[iIdOrigen] ?? 0;
        if (iIdDestino <= 0) listFaltantes.add('${c[0]} (${mapNumero[iIdOrigen] ?? iIdOrigen})');
        listIds.add(iIdDestino);
      }
      if (listFaltantes.isNotEmpty) {
        return _error(400, 'Estas cuentas asignadas no existen o no son asentables en el Plan de Cuentas del ejercicio y la sucursal de destino: ${listFaltantes.join(', ')}');
      }
      if (listIds.every((int iId) => iId == 0)) return _error(400, 'Las Cuentas Asignadas del origen no tienen ninguna cuenta asignada');

      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_CUENTAS_ASIG('
          '${Config.servidorNro}, 0, $iEjercicioDestino, $iSucursalDestino, '
          '${listIds.join(', ')})',
      );

      final List<Map<String, dynamic>> lstNuevo = await oDb.query(
        'SELECT CUA_IDENTI FROM CUENTAS_ASIG WHERE CUA_SERVID = ${Config.servidorNro} AND CUA_ANOEJE = $iEjercicioDestino AND CUA_IDESUC = $iSucursalDestino',
      );
      final int iNuevoId = lstNuevo.isEmpty ? 0 : _toInt(lstNuevo.first['cua_identi']);
      return _json(<String, dynamic>{'identificador': iNuevoId});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_CUENTAS_ASIG') || sMsg.contains('violation of UNIQUE') || sMsg.contains('unique key')) {
        return _error(400, 'Ya existe un registro de Cuentas Asignadas para el ejercicio y la sucursal de destino');
      }
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── ASIENTOS (Cabecera + Detalle) ─────────────────────────────────────

  /// GET /api/conta/asientos. Lista los asientos del tenant (V_CONTA_ABM_ASIENTOS) y, en la clave 'detalles' de cada uno, sus filas de V_CONTA_ASIENTOSDET ordenadas por ASI_IDENTI.
  /// Los comentarios se leen con CAST a VARCHAR para que un BLOB de texto no vuelva como id de blob (isql corre con SET BLOB 1).
  Future<Response> _listarAsientos(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // 'asc_bloqueado' = 1 si el asiento es el de una compra (COMPRASCAB.CMC_IDEASC = ASIENTOSCAB.ASC_IDENTI), el de una venta (VENTASCAB.VTC_IDEASC =
      // ASIENTOSCAB.ASC_IDENTI), el de una retención a clientes (RETCLICAB.RCC_IDEASC = ASIENTOSCAB.ASC_IDENTI), el de una retención a proveedores
      // (RETPROCAB.RPC_IDEASC = ASIENTOSCAB.ASC_IDENTI) o el de una cobranza (COBRANZASCAB.CBC_IDEASC = ASIENTOSCAB.ASC_IDENTI): no se modifica ni se borra desde
      // Asientos, se cambia la compra, la venta, la retención o la cobranza.
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT ASC_SERVID, ASC_IDENTI, ASC_ANOEJE, ASC_IDESUC, ASC_CODSUC, ASC_NOMSUC, ASC_CNSUCU, ASC_FECHAX, ASC_NUMERO, '
        'CAST(ASC_COMENT AS VARCHAR(500)) AS ASC_COMENT, '
        'CASE WHEN EXISTS (SELECT 1 FROM COMPRASCAB C WHERE C.CMC_SERVID = V_CONTA_ABM_ASIENTOS.ASC_SERVID '
        'AND C.CMC_IDEASC = V_CONTA_ABM_ASIENTOS.ASC_IDENTI) '
        'OR EXISTS (SELECT 1 FROM VENTASCAB V WHERE V.VTC_SERVID = V_CONTA_ABM_ASIENTOS.ASC_SERVID '
        'AND V.VTC_IDEASC = V_CONTA_ABM_ASIENTOS.ASC_IDENTI) '
        'OR EXISTS (SELECT 1 FROM RETCLICAB R WHERE R.RCC_SERVID = V_CONTA_ABM_ASIENTOS.ASC_SERVID '
        'AND R.RCC_IDEASC = V_CONTA_ABM_ASIENTOS.ASC_IDENTI) '
        'OR EXISTS (SELECT 1 FROM RETPROCAB RP WHERE RP.RPC_SERVID = V_CONTA_ABM_ASIENTOS.ASC_SERVID '
        'AND RP.RPC_IDEASC = V_CONTA_ABM_ASIENTOS.ASC_IDENTI) '
        'OR EXISTS (SELECT 1 FROM COBRANZASCAB CB WHERE CB.CBC_SERVID = V_CONTA_ABM_ASIENTOS.ASC_SERVID '
        'AND CB.CBC_IDEASC = V_CONTA_ABM_ASIENTOS.ASC_IDENTI) THEN 1 ELSE 0 END AS ASC_BLOQUEADO '
        'FROM V_CONTA_ABM_ASIENTOS WHERE ASC_SERVID = ${Config.servidorNro} ORDER BY ASC_ANOEJE DESC, ASC_CODSUC, ASC_NUMERO',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT ASI_SERVID, ASI_IDENTI, ASI_IDECAB, ASI_IDECUE, ASI_NUMCUE, ASI_NUMSUB, ASI_NOMCUE, ASI_DEBEXX, ASI_HABERX, '
        'CAST(ASI_COMENT AS VARCHAR(500)) AS ASI_COMENT '
        'FROM V_CONTA_ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} ORDER BY ASI_IDECAB, ASI_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['asi_idecab']), () => <Map<String, dynamic>>[]).add(_asientoDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _asientoDesdeFila(o, mapDetalles[_toInt(o['asc_identi'])] ?? <Map<String, dynamic>>[])).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_ASIENTOS al JSON: datos de cabecera (mismo estilo que cuentas-asignadas) + fecha, número, comentarios, 'bloqueado' (true si el asiento
  /// pertenece a una compra: no se modifica ni se borra desde Asientos) y la lista 'detalles'.
  Map<String, dynamic> _asientoDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'servidor'         : o['asc_servid'],
      'identificador'    : o['asc_identi'],
      'ejercicio'        : o['asc_anoeje'],
      'sucursal'         : o['asc_idesuc'],
      'sucursalCodigo'   : (o['asc_codsuc'] ?? '').toString().trim(),
      'sucursalNombre'   : (o['asc_nomsuc'] ?? '').toString(),
      'sucursalEtiqueta' : (o['asc_cnsucu'] ?? '').toString(),
      'fecha'            : _fechaFirebirdADdMmAaaa(o['asc_fechax']),
      'numero'           : _toInt(o['asc_numero']),
      'comentarios'      : (o['asc_coment'] ?? '').toString().trim(),
      'bloqueado'        : _toInt(o['asc_bloqueado']) == 1,
      'detalles'         : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_ASIENTOSDET al JSON del detalle. 'cuenta' es el ID de la cuenta (ASI_IDECUE) y 'concepto' es el texto libre de la fila (ASI_COMENT).
  Map<String, dynamic> _asientoDetalleDesdeFila(Map<String, dynamic> o) {
    return <String, dynamic>{
      'servidor'         : o['asi_servid'],
      'identificador'    : o['asi_identi'],
      'cuenta'           : o['asi_idecue'],
      'numeroCuenta'     : (o['asi_numcue'] ?? '').toString().trim(),
      'numeroSubcuenta'  : (o['asi_numsub'] ?? '').toString().trim(),
      'nombreCuenta'     : (o['asi_nomcue'] ?? '').toString(),
      'debe'             : _toDouble(o['asi_debexx']),
      'haber'            : _toDouble(o['asi_haberx']),
      'concepto'         : (o['asi_coment'] ?? '').toString().trim(),
    };
  }

  /// POST /api/conta/asientos. Body: { identificador, ejercicio, sucursal, fecha (dd/mm/aaaa), comentarios, detalles: [ { cuenta, debe, haber, concepto } ] }.
  /// Validaciones (spec 02_02): ejercicio 2020..año actual; sucursal existente; fecha dentro del ejercicio (hasta hoy si el ejercicio es el actual); comentarios hasta 500 y concepto hasta 60;
  /// al menos una fila de detalle; por fila cuenta > 0 e importe en un solo lado (Debe o Haber) mayor que cero; suma del Debe exactamente igual a la suma del Haber y ambas > 0; cada cuenta debe existir en el Plan asentable del mismo servidor + ejercicio + sucursal.
  /// Cabecera con SP_CONTA_GRABAR_ASIENTOSCAB: al crear se pasa ASC_NUMERO = 0 y el trigger de ASIENTOSCAB asigna el número; al modificar se conserva el número actual.
  /// Detalles: al modificar se borran los previos y se insertan los nuevos con SP_CONTA_GRABAR_ASIENTOSDET; todo va en un solo script con SET BAIL ON (todo-o-nada). Devuelve { identificador, numero }.
  /// El asiento de una compra (COMPRASCAB.CMC_IDEASC = ASC_IDENTI) no se modifica desde Asientos: se cambia la compra, que al grabar rehace su asiento.
  Future<Response> _grabarAsiento(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    final int iSucursal      = _toInt(oBody['sucursal']);

    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Los importes se manejan como enteros en diezmilésimas (NUMERIC(18,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)            return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0) return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 60)   return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 60 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber) return _error(400, 'La suma del Debe debe ser exactamente igual a la suma del Haber y mayor que cero');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // La sucursal debe existir.
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'Sucursal no existe');

      // Cada cuenta del detalle debe existir en el Plan del mismo servidor + ejercicio + sucursal y ser asentable.
      final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
      final List<Map<String, dynamic>> lstPlan = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal '
        "AND CUE_ASENTA = 'T' AND CUE_IDENTI IN (${setCuentas.join(', ')})",
      );
      final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
      if (!setCuentas.every(setCuentasPlan.contains)) return _error(400, 'Algunas cuentas no pertenecen al Plan asentable de este ejercicio y sucursal');

      // Al modificar: el asiento debe existir y se conserva su número (el número lo asigna el trigger solo al crear).
      // Un asiento que pertenece a una compra (COMPRASCAB.CMC_IDEASC = ASC_IDENTI), a una venta (VENTASCAB.VTC_IDEASC = ASC_IDENTI), a una retención a clientes
      // (RETCLICAB.RCC_IDEASC = ASC_IDENTI), a una retención a proveedores (RETPROCAB.RPC_IDEASC = ASC_IDENTI) o a una cobranza (COBRANZASCAB.CBC_IDEASC = ASC_IDENTI) no
      // se modifica desde Asientos: se cambia la compra, la venta, la retención o la cobranza, que al grabar rehace su asiento.
      int iNumero = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCompra = await oDb.query(
          'SELECT 1 FROM COMPRASCAB WHERE CMC_SERVID = ${Config.servidorNro} AND CMC_IDEASC = $iIdentificador',
        );
        if (lstCompra.isNotEmpty) return _error(400, 'El asiento pertenece a una compra y no se puede modificar');
        final List<Map<String, dynamic>> lstVenta = await oDb.query(
          'SELECT 1 FROM VENTASCAB WHERE VTC_SERVID = ${Config.servidorNro} AND VTC_IDEASC = $iIdentificador',
        );
        if (lstVenta.isNotEmpty) return _error(400, 'El asiento pertenece a una venta y no se puede modificar');
        final List<Map<String, dynamic>> lstRetencion = await oDb.query(
          'SELECT 1 FROM RETCLICAB WHERE RCC_SERVID = ${Config.servidorNro} AND RCC_IDEASC = $iIdentificador',
        );
        if (lstRetencion.isNotEmpty) return _error(400, 'El asiento pertenece a una retención a clientes y no se puede modificar');
        final List<Map<String, dynamic>> lstRetencionProveedor = await oDb.query(
          'SELECT 1 FROM RETPROCAB WHERE RPC_SERVID = ${Config.servidorNro} AND RPC_IDEASC = $iIdentificador',
        );
        if (lstRetencionProveedor.isNotEmpty) return _error(400, 'El asiento pertenece a una retención a proveedores y no se puede modificar');
        final List<Map<String, dynamic>> lstCobranza = await oDb.query(
          'SELECT 1 FROM COBRANZASCAB WHERE CBC_SERVID = ${Config.servidorNro} AND CBC_IDEASC = $iIdentificador',
        );
        if (lstCobranza.isNotEmpty) return _error(400, 'El asiento pertenece a una cobranza y no se puede modificar');
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'El asiento no existe');
        iNumero = _toInt(lstCab.first['asc_numero']);
      }

      await oDb.execute(
        'EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
          '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, '
          "${_fechaCastSql('$iDia/${iMes.toString().padLeft(2, '0')}/$iAno')}, $iNumero, "
          '${FirebirdService.escape(sComentarios)})',
      );

      // Si fue INSERT (identificador = 0) recuperar el ID y el número asignados por los triggers.
      int iIdAsiento = iIdentificador;
      if (iIdAsiento == 0) {
        final List<Map<String, dynamic>> lstNuevo = await oDb.query(
          'SELECT FIRST 1 ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB '
          'WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_ANOEJE = $iEjercicio AND ASC_IDESUC = $iSucursal ORDER BY ASC_IDENTI DESC',
        );
        if (lstNuevo.isEmpty) return _error(500, 'No se pudo recuperar el asiento recién grabado');
        iIdAsiento = _toInt(lstNuevo.first['asc_identi']);
        iNumero    = _toInt(lstNuevo.first['asc_numero']);
      }

      // Detalles: al modificar se borran los previos y se insertan todos los nuevos. SET BAIL ON corta el script ante el primer error para no dejar detalles a medias.
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iIdentificador > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = $iIdAsiento;\n');
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write('EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, $iIdAsiento, ${oDet['cuenta']}, $sDebe, $sHaber, ${FirebirdService.escape(oDet['concepto'])});\n');
      }
      await oDb.execute(oScript.toString());

      return _json(<String, dynamic>{'identificador': iIdAsiento, 'numero': iNumero});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('PRIMARY or UNIQUE KEY')) return _error(400, 'Ya existe un asiento con ese número en este ejercicio y sucursal');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal o la cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/asientos/<servid>/<identi>. Borra primero los detalles (ASIENTOSDET) y luego la cabecera (ASIENTOSCAB) en un solo script con SET BAIL ON.
  /// El asiento de una compra (COMPRASCAB.CMC_IDEASC = ASC_IDENTI), de una venta (VENTASCAB.VTC_IDEASC = ASC_IDENTI), de una retención a clientes
  /// (RETCLICAB.RCC_IDEASC = ASC_IDENTI), de una retención a proveedores (RETPROCAB.RPC_IDEASC = ASC_IDENTI) o de una cobranza (COBRANZASCAB.CBC_IDEASC = ASC_IDENTI) no se
  /// borra desde Asientos: se borra la compra, la venta, la retención o la cobranza, que se lleva su asiento.
  Future<Response> _borrarAsiento(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstCompra = await oDb.query(
        'SELECT 1 FROM COMPRASCAB WHERE CMC_SERVID = $iServidor AND CMC_IDEASC = $iIdenti',
      );
      if (lstCompra.isNotEmpty) return _error(400, 'El asiento pertenece a una compra y no se puede eliminar');
      final List<Map<String, dynamic>> lstVenta = await oDb.query(
        'SELECT 1 FROM VENTASCAB WHERE VTC_SERVID = $iServidor AND VTC_IDEASC = $iIdenti',
      );
      if (lstVenta.isNotEmpty) return _error(400, 'El asiento pertenece a una venta y no se puede eliminar');
      final List<Map<String, dynamic>> lstRetencion = await oDb.query(
        'SELECT 1 FROM RETCLICAB WHERE RCC_SERVID = $iServidor AND RCC_IDEASC = $iIdenti',
      );
      if (lstRetencion.isNotEmpty) return _error(400, 'El asiento pertenece a una retención a clientes y no se puede eliminar');
      final List<Map<String, dynamic>> lstRetencionProveedor = await oDb.query(
        'SELECT 1 FROM RETPROCAB WHERE RPC_SERVID = $iServidor AND RPC_IDEASC = $iIdenti',
      );
      if (lstRetencionProveedor.isNotEmpty) return _error(400, 'El asiento pertenece a una retención a proveedores y no se puede eliminar');
      final List<Map<String, dynamic>> lstCobranza = await oDb.query(
        'SELECT 1 FROM COBRANZASCAB WHERE CBC_SERVID = $iServidor AND CBC_IDEASC = $iIdenti',
      );
      if (lstCobranza.isNotEmpty) return _error(400, 'El asiento pertenece a una cobranza y no se puede eliminar');
      await oDb.execute(
        'SET BAIL ON;\n'
        'DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iIdenti;\n'
        'DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iIdenti',
      );
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'El asiento está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── COMPRAS (Cabecera + Detalle) ──────────────────────────────────────

  /// Códigos de DOC_COMPRAS.DOC_CODIGO (mnemónico de 4 letras del modelo conta_master, DOC_SERVID = 1) en el orden de la spec 02_03_01: el frontend usa los códigos
  /// '01'..'18' en ese mismo orden (ClaseTipoDocumento.listValores). La fila 18 es 'EAEP' (Entrada a espectáculos públicos), no 'AEP': con el código mal escrito ese
  /// documento se caía de la lista y el frente se quedaba sin el código '18' (ver semillas/conta/0001_doc_compras.sql).
  static const List<String> _listDocComprasCodigo = <String>[
    'FCON', 'FCRE', 'CVII', 'AFAC', 'CTUN', 'TICK', 'FIMP', 'RSST', 'NDEB',
    'NCRE', 'DESI', 'BOLV', 'CINT', 'BTPP', 'BRSI', 'BLJA', 'BTTA', 'EAEP',
  ];

  /// Código de TIPOS_DOC_ID (PRO_CODTDI en Compras, CLI_CODTDI en Ventas) → código de la app del combo Tipo de identificación (ClaseTipoIdentificacion: RUC, CI, PAS, CEX, SD,
  /// DIP). TIPOS_DOC_ID: 1 Cédula paraguaya, 2 Pasaporte, 3 Cédula extranjera, 4 Carnet de residencia, 5 Innominado, 6 Tarjeta Diplomática de exoneración fiscal, 8 RUC, 9 Otro.
  String _tipoIdentificacionTercero(String sCodigoTdi) {
    switch (sCodigoTdi.trim()) {
      case '1': return 'CI';
      case '2': return 'PAS';
      case '3': return 'CEX';
      case '4': return 'CEX';
      case '5': return 'SD';
      case '6': return 'DIP';
      case '7': return 'SD';
      case '8': return 'RUC';
      case '9': return 'SD';
      default:  return 'RUC';
    }
  }

  /// CMC_TIPAFE (D_TIPO_AFECTACION 1..4) ← código del frontend: Directo = 1, Indistinto = 2, Exportación = 3, Importación = 4 (spec 02_03_01). 0 si el código no es válido.
  int _tipoAfectacionAInt(String sValor) {
    switch (sValor.trim().toUpperCase()) {
      case 'DIR': return 1;
      case 'IND': return 2;
      case 'EXP': return 3;
      case 'IMP': return 4;
      default:    return 0;
    }
  }

  /// 1..4 → 'DIR'/'IND'/'EXP'/'IMP' (valor del combo del frontend).
  String _tipoAfectacionDeInt(int iValor) {
    switch (iValor) {
      case 1:  return 'DIR';
      case 2:  return 'IND';
      case 3:  return 'EXP';
      case 4:  return 'IMP';
      default: return 'DIR';
    }
  }

  /// Mapa DOC_IDENTI → código del frontend ('01'..'NN') a partir de las filas de V_CONTA_ABM_DOC_COMPRAS o V_CONTA_ABM_DOC_VENTAS: el DOC_CODIGO de la tabla es el mnemónico
  /// que ocupa la posición en [listCodigos] (el orden de la spec de cada pantalla).
  Map<int, String> _mapCodigoDocumento(List<Map<String, dynamic>> lstDoc, List<String> listCodigos) {
    final Map<int, String> mapSalida = <int, String>{};
    for (final Map<String, dynamic> oDoc in lstDoc) {
      final String sCodigo = (oDoc['doc_codigo'] ?? '').toString().trim().toUpperCase();
      final int iPos = listCodigos.indexOf(sCodigo);
      if (iPos >= 0) mapSalida[_toInt(oDoc['doc_identi'])] = (iPos + 1).toString().padLeft(2, '0');
    }
    return mapSalida;
  }

  /// GET /api/conta/tipos-doc-compra. Catálogo de documentos de compra (V_CONTA_ABM_DOC_COMPRAS) con el identificador (DOC_IDENTI) y el código del frente ('01'..'18'): al backend
  /// la compra viaja con el identificador del tipo de documento, nunca con el código.
  Future<Response> _listarTiposDocCompra(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT DOC_IDENTI, TRIM(DOC_CODIGO) AS DOC_CODIGO, DOC_NOMBRE FROM V_CONTA_ABM_DOC_COMPRAS '
        'WHERE DOC_SERVID = ${Config.servidorNro} ORDER BY DOC_IDENTI',
      );
      final Map<int, String> mapCodigoDoc = _mapCodigoDocumento(lstDoc, _listDocComprasCodigo);
      return _json(<Map<String, dynamic>>[
        for (final Map<String, dynamic> oDoc in lstDoc)
          if (mapCodigoDoc[_toInt(oDoc['doc_identi'])] != null)
            <String, dynamic>{
              'identificador' : _toInt(oDoc['doc_identi']),
              'codigo'        : mapCodigoDoc[_toInt(oDoc['doc_identi'])],
              'nombre'        : (oDoc['doc_nombre'] ?? '').toString(),
            },
      ]);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// GET /api/conta/compras. Lista las compras del tenant (V_CONTA_ABM_COMPRAS) con la sucursal, el proveedor, el timbrado y el documento de compra resueltos con LEFT JOIN (el
  /// registro se muestra aunque falte alguna referencia) y las filas de COMPRASDET en la clave 'detalles' (con el número, la subcuenta y el nombre de la cuenta).
  /// 'total' (Grupo 1) se calcula: exentas + gravadas 10% + IVA 10% + gravadas 5% + IVA 5%. Los seis importes del Grupo 3 y el 'totalComprobante' (su suma, no se guarda) salen de
  /// _importesResolucion según el régimen de I.R.E. de la Empresa (EMP_CUAIRE): con NPG o SIM son los importes que calcula la aplicación (espejo de
  /// ClaseComprasLogica.importesCalculadosResolucion) e ignoran lo guardado; con los demás regímenes gravado 10%/5% y exento son el espejo de los importes del Grupo 1 (COMPRASCAB no
  /// los guarda aparte) e 'importeIreSimple', 'importeIrpSimple' e 'importeNoImputable' se leen de CMC_IMPIRE/CMC_IMPIRP/CMC_IMPNOI. 'yaEnviado' es la marca de envío al Marangatú
  /// de CMC_YAENVI ('S' ya fue enviado / 'N' aún no fue enviado).
  Future<Response> _listarCompras(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT DOC_IDENTI, TRIM(DOC_CODIGO) AS DOC_CODIGO, DOC_NOMBRE FROM V_CONTA_ABM_DOC_COMPRAS '
        'WHERE DOC_SERVID = ${Config.servidorNro} ORDER BY DOC_IDENTI',
      );
      final Map<int, String> mapCodigoDoc = _mapCodigoDocumento(lstDoc, _listDocComprasCodigo);
      // Régimen de I.R.E. de la Empresa (tabla de un solo registro por servidor): define los importes del Grupo 3 de la pestaña Resolución 90/2021 ('GEN', 'SIM', 'RES' o 'NPG'; ''
      // si no hay registro de Empresa).
      final List<Map<String, dynamic>> lstEmp = await oDb.query(
        'SELECT EMP_CUAIRE FROM V_CONTA_ABM_EMPRESA WHERE EMP_SERVID = ${Config.servidorNro}',
      );
      final String sIre = lstEmp.isEmpty ? '' : _codigoIre(lstEmp.first['emp_cuaire']);
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT C.CMC_SERVID, C.CMC_IDENTI, C.CMC_ANOEJE, C.CMC_IDESUC, C.CMC_IDEASC, C.CMC_NROASI, C.CMC_FECHAX, C.CMC_HORAXX, '
          'C.CMC_IDETDC, C.CMC_NRODOC, C.CMC_CANCUO, C.CMC_IDEPRO, C.CMC_IDETIM, C.CMC_FACELE, C.CMC_TIPAFE, '
          'C.CMC_EXENTA, C.CMC_GRAV10, C.CMC_IVA010, C.CMC_GRAV05, C.CMC_IVA005, C.CMC_LIBCOM, C.CMC_ENVMAR, C.CMC_YAENVI, '
          'C.CMC_IMPIRE, C.CMC_IMPIRP, C.CMC_IMPNOI, CAST(C.CMC_COMENT AS VARCHAR(500)) AS CMC_COMENT, '
          'S.SUC_CODIGO, S.SUC_NOMBRE, S.SUC_CNSUCU, D.DOC_NOMBRE, '
          'P.PRO_CODIGO, P.PRO_NOMBRE, P.PRO_CNPROV, P.PRO_CODTDI, P.PRO_NROIDE, '
          'T.TIM_NUMERO, T.TIM_FECINI, T.TIM_FECFIN '
        'FROM V_CONTA_ABM_COMPRAS C '
          'LEFT JOIN V_CONTA_ABM_SUCURSALES S ON S.SUC_SERVID = C.CMC_SERVID AND S.SUC_IDENTI = C.CMC_IDESUC '
          'LEFT JOIN V_CONTA_ABM_DOC_COMPRAS D ON D.DOC_SERVID = C.CMC_SERVID AND D.DOC_IDENTI = C.CMC_IDETDC '
          'LEFT JOIN V_CONTA_ABM_PROVEEDORES P ON P.PRO_SERVID = C.CMC_SERVID AND P.PRO_IDENTI = C.CMC_IDEPRO '
          'LEFT JOIN V_CONTA_ABM_TIMBRADOS_PROV T ON T.TIM_SERVID = C.CMC_SERVID AND T.TIM_IDENTI = C.CMC_IDETIM '
        'WHERE C.CMC_SERVID = ${Config.servidorNro} ORDER BY C.CMC_ANOEJE DESC, C.CMC_FECHAX DESC, C.CMC_IDENTI DESC',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT D.COM_IDECAB, D.COM_DEBEXX, D.COM_HABERX, CAST(D.COM_COMENT AS VARCHAR(500)) AS COM_COMENT, '
          'C.CUE_NUMERO, C.CUE_NUMSUB, C.CUE_NOMBRE '
        'FROM V_CONTA_COMPRASDET D '
          'JOIN COMPRASCAB K ON K.CMC_SERVID = D.COM_SERVID AND K.CMC_IDENTI = D.COM_IDECAB '
          'LEFT JOIN CUENTAS C ON C.CUE_SERVID = D.COM_SERVID AND C.CUE_ANOEJE = K.CMC_ANOEJE AND C.CUE_IDESUC = K.CMC_IDESUC '
            'AND C.CUE_IDENTI = D.COM_IDECUE '
        'WHERE D.COM_SERVID = ${Config.servidorNro} ORDER BY D.COM_IDECAB, D.COM_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['com_idecab']), () => <Map<String, dynamic>>[]).add(_compraDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _compraDesdeFila(o, mapDetalles[_toInt(o['cmc_identi'])] ?? <Map<String, dynamic>>[], mapCodigoDoc, sIre)).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Importes del Grupo 3 de la pestaña Resolución 90/2021 de una compra o de una venta según el régimen de I.R.E. de la Empresa (EMP_CUAIRE: GEN, SIM, RES o NPG; el I.R.P. no
  /// influye): es el espejo en el backend de ClaseComprasLogica.importesCalculadosResolucion y de ClaseVentasLogica.importesCalculadosResolucion (la MISMA regla) y la suma de los
  /// seis es el Total del comprobante (lo que se compara con la suma del Debe y la del Haber).
  ///   · NPG (no paga I.R.E.): gravado 10% = Gravadas 10% + I.V.A. 10%, gravado 5% = Gravadas 5% + I.V.A. 5%, exento = Exentas; I.R.E. Simple, I.R.P. Simple y no imputable = 0.
  ///   · SIM (I.R.E. simple): gravado 10% = I.V.A. 10%, gravado 5% = I.V.A. 5%, exento = 0, I.R.E. Simple = Gravadas 10% + Gravadas 5% + Exentas; I.R.P. Simple y no imputable = 0.
  ///   · Los demás (GEN, RES o sin registro de Empresa): gravado 10%/5% y exento son el espejo del Grupo 1 y los tres últimos son los guardados en la cabecera
  ///     (CMC_IMPIRE/CMC_IMPIRP/CMC_IMPNOI en Compras, VTC_IMPIRE/VTC_IMPIRP/VTC_IMPNOI en Ventas).
  Map<String, double> _importesResolucion(double dGravadas10, double dIva10, double dGravadas5, double dIva5, double dExentas, double dIre, double dIrp, double dNoImput,
      String sIre) {
    final String sRegimen = sIre.trim().toUpperCase();
    if (sRegimen == 'NPG') {
      return <String, double>{
        'importeGravado10'   : dGravadas10 + dIva10,
        'importeGravado5'    : dGravadas5 + dIva5,
        'importeExento'      : dExentas,
        'importeIreSimple'   : 0,
        'importeIrpSimple'   : 0,
        'importeNoImputable' : 0,
      };
    }
    if (sRegimen == 'SIM') {
      return <String, double>{
        'importeGravado10'   : dIva10,
        'importeGravado5'    : dIva5,
        'importeExento'      : 0,
        'importeIreSimple'   : dGravadas10 + dGravadas5 + dExentas,
        'importeIrpSimple'   : 0,
        'importeNoImputable' : 0,
      };
    }
    return <String, double>{
      'importeGravado10'   : dGravadas10 + dIva10,
      'importeGravado5'    : dGravadas5 + dIva5,
      'importeExento'      : dExentas,
      'importeIreSimple'   : dIre,
      'importeIrpSimple'   : dIrp,
      'importeNoImputable' : dNoImput,
    };
  }

  /// Mapea la fila de V_CONTA_ABM_COMPRAS (con sucursal, documento, proveedor y timbrado resueltos) al JSON de la compra + la lista 'detalles'. Los seis importes del Grupo 3 y el
  /// 'totalComprobante' los deriva _importesResolucion con el régimen de I.R.E. de la Empresa (sIre).
  Map<String, dynamic> _compraDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles, Map<int, String> mapCodigoDoc, String sIre) {
    final double dExentas    = _toDouble(o['cmc_exenta']);
    final double dGravadas10 = _toDouble(o['cmc_grav10']);
    final double dIva10      = _toDouble(o['cmc_iva010']);
    final double dGravadas5  = _toDouble(o['cmc_grav05']);
    final double dIva5       = _toDouble(o['cmc_iva005']);
    final double dIre        = _toDouble(o['cmc_impire']);
    final double dIrp        = _toDouble(o['cmc_impirp']);
    final double dNoImput    = _toDouble(o['cmc_impnoi']);
    final Map<String, double> mapResolucion = _importesResolucion(dGravadas10, dIva10, dGravadas5, dIva5, dExentas, dIre, dIrp, dNoImput, sIre);
    double dTotalComprobante = 0;
    for (final double dImporte in mapResolucion.values) {
      dTotalComprobante += dImporte;
    }
    return <String, dynamic>{
      'servidor'             : o['cmc_servid'],
      'identificador'        : o['cmc_identi'],
      'ejercicio'            : o['cmc_anoeje'],
      'sucursalCodigo'       : (o['suc_codigo'] ?? '').toString().trim(),
      'sucursalNombre'       : (o['suc_nombre'] ?? '').toString(),
      'sucursalEtiqueta'     : (o['suc_cnsucu'] ?? '').toString(),
      'numeroAsiento'        : _toInt(o['cmc_nroasi']),
      'fecha'                : _fechaFirebirdADdMmAaaa(o['cmc_fechax']),
      'hora'                 : _soloHoraMm(o['cmc_horaxx']),
      'tipoDocumento'        : mapCodigoDoc[_toInt(o['cmc_idetdc'])] ?? '',
      'tipoDocumentoNombre'  : (o['doc_nombre'] ?? '').toString(),
      'numero'               : (o['cmc_nrodoc'] ?? '').toString().trim(),
      'cantidadCuotas'       : _toInt(o['cmc_cancuo']),
      'proveedorCodigo'      : (o['pro_codigo'] ?? '').toString().trim(),
      'proveedorNombre'      : (o['pro_nombre'] ?? '').toString(),
      'proveedorEtiqueta'    : (o['pro_cnprov'] ?? '').toString(),
      'tipoIdentificacion'   : _tipoIdentificacionTercero((o['pro_codtdi'] ?? '').toString()),
      'identificacion'       : (o['pro_nroide'] ?? '').toString().trim(),
      'timbradoNumero'       : (o['tim_numero'] ?? '').toString().trim(),
      'vigenteDesde'         : _fechaFirebirdADdMmAaaa(o['tim_fecini']),
      'vigenteHasta'         : _fechaFirebirdADdMmAaaa(o['tim_fecfin']),
      'esFacturaElectronica' : _siNo(o['cmc_facele']),
      'tipoAfectacion'       : _tipoAfectacionDeInt(_toInt(o['cmc_tipafe'])),
      'mostrarEnLibro'       : _siNo(o['cmc_libcom']),
      'enviarMarangatu'      : _siNo(o['cmc_envmar']),
      'yaEnviado'            : _siNo(o['cmc_yaenvi']),
      'exentas'              : dExentas,
      'gravadas10'           : dGravadas10,
      'iva10'                : dIva10,
      'gravadas5'            : dGravadas5,
      'iva5'                 : dIva5,
      'total'                : dExentas + dGravadas10 + dIva10 + dGravadas5 + dIva5,
      'importeGravado10'     : mapResolucion['importeGravado10'],
      'importeGravado5'      : mapResolucion['importeGravado5'],
      'importeExento'        : mapResolucion['importeExento'],
      'importeIreSimple'     : mapResolucion['importeIreSimple'],
      'importeIrpSimple'     : mapResolucion['importeIrpSimple'],
      'importeNoImputable'   : mapResolucion['importeNoImputable'],
      'totalComprobante'     : dTotalComprobante,
      'comentarios'          : (o['cmc_coment'] ?? '').toString().trim(),
      'detalles'             : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_COMPRASDET (con la cuenta resuelta) al JSON del detalle de la compra.
  Map<String, dynamic> _compraDetalleDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'numeroCuenta'    : (o['cue_numero'] ?? '').toString().trim(),
    'numeroSubcuenta' : (o['cue_numsub'] ?? '').toString().trim(),
    'nombreCuenta'    : (o['cue_nombre'] ?? '').toString(),
    'debe'            : _toDouble(o['com_debexx']),
    'haber'           : _toDouble(o['com_haberx']),
    'concepto'        : (o['com_coment'] ?? '').toString().trim(),
  };

  /// POST /api/conta/compras. Body: { identificador, ejercicio, sucursal (SUC_IDENTI), fecha (dd/mm/aaaa), hora (HH:MM), tipoDocumento (DOC_IDENTI), numero, cantidadCuotas,
  /// proveedor (PRO_IDENTI), timbrado (TIM_IDENTI; 0 = sin timbrado), esFacturaElectronica ('S'/'N'), tipoAfectacion ('DIR'/'IND'/'EXP'/'IMP'), mostrarEnLibro ('S'/'N'),
  /// enviarMarangatu ('S'/'N'), yaEnviado ('S'/'N', marca de envío al Marangatú = CMC_YAENVI), exentas, gravadas10, iva10, gravadas5, iva5, importeIreSimple, importeIrpSimple,
  /// importeNoImputable, totalComprobante, comentarios,
  /// detalles: [ { cuenta (CUE_IDENTI), debe, haber, concepto } ] }.
  /// Los registros de las tablas relacionadas viajan SIEMPRE por su identificador (sucursal, proveedor, tipo de documento, timbrado y cuenta de cada fila), nunca por un código ni
  /// por un número: es la regla de todos los formularios de la aplicación.
  /// Validaciones (spec 02_03): ejercicio 2020..año actual; fecha real dentro del ejercicio; hora HH:MM; sucursal, proveedor, tipo de documento y timbrado del proveedor existentes (el
  /// timbrado, además, activo y vigente en la Fecha de la compra: TIM_FECINI <= fecha <= TIM_FECFIN, sin TIM_FECFIN vale el 31/12/2099);
  /// cuotas 0..240 (solo Factura Crédito; 0 en los demás tipos); importes >= 0 y al menos uno de los cinco del Grupo 1 mayor que cero (CHECK de COMPRASCAB); comentarios hasta 500 y
  /// concepto hasta 60; al menos una fila de detalle, por fila un solo lado Debe o Haber mayor que cero y la cuenta asentable en el Plan del ejercicio y la sucursal; suma del Debe =
  /// suma del Haber y mayor que cero; si se envía a Marangatú, Total del comprobante (la suma de los seis importes del Grupo 3 que manda el front) = suma del Debe = suma del Haber; no se
  /// repite tipo de documento + número + proveedor (UQ_COMPRASCAB).
  /// La compra graba su asiento contable en la misma llamada: primero se crea o se rehace el asiento (SP_CONTA_GRABAR_ASIENTOSCAB y SP_CONTA_GRABAR_ASIENTOSDET con las mismas filas
  /// del detalle de la compra: cuenta CUE_IDENTI, Debe, Haber y concepto; el comentario del asiento es el de la compra) y después la cabecera con SP_CONTA_GRABAR_COMPRASCAB, a la que
  /// se le pasa el ASC_IDENTI del asiento en CMC_IDEASC (5º parámetro): la compra se enlaza con su asiento por identificador, nunca por el número. Los detalles de la compra van con
  /// SP_CONTA_GRABAR_COMPRASDET en el mismo script con SET BAIL ON. Al modificar se conservan CMC_YAENVI (cuando la clave 'yaEnviado' no viene en el body, para no pisarla desde un cliente
  /// anterior) y el asiento enlazado (mismo ASC_IDENTI y mismo ASC_NUMERO); si el asiento enlazado ya no existe se crea uno nuevo. Devuelve { identificador, numeroAsiento }.
  Future<Response> _grabarCompra(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    // Hora HH:MM.
    final RegExpMatch? oMatchHora = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch((oBody['hora'] as String?)?.trim() ?? '');
    if (oMatchHora == null) return _error(400, 'Hora inválida (HH:MM)');
    final int iHoraH = int.parse(oMatchHora.group(1)!);
    final int iHoraM = int.parse(oMatchHora.group(2)!);
    if (iHoraH < 0 || iHoraH > 23 || iHoraM < 0 || iHoraM > 59) return _error(400, 'Hora inválida (HH:MM)');
    final String sHora = '${iHoraH.toString().padLeft(2, '0')}:${iHoraM.toString().padLeft(2, '0')}';

    // Tipo de documento: identificador de DOC_COMPRAS (el código del documento —'FCON', 'FCRE', ...—, que define las cuotas, se lee de la tabla en el bloque de BD).
    final int iDocIdenti = _toInt(oBody['tipoDocumento']);
    if (iDocIdenti <= 0) return _error(400, 'Tipo de documento inválido');

    final String sNumero = (oBody['numero'] as String?)?.trim() ?? '';
    if (sNumero.isEmpty) return _error(400, 'Número de documento es obligatorio');
    if (sNumero.length > 16) return _error(400, 'Número de documento demasiado largo (máximo 16 caracteres)');

    final int iProveedor = _toInt(oBody['proveedor']);
    if (iProveedor <= 0) return _error(400, 'Proveedor es obligatorio');

    final int iTimbradoId = _toInt(oBody['timbrado']);
    if (iTimbradoId < 0) return _error(400, 'Timbrado N° inválido');

    final int iTipoAfectacion = _tipoAfectacionAInt((oBody['tipoAfectacion'] ?? '').toString());
    if (iTipoAfectacion == 0) return _error(400, 'Tipo de afectación inválido');

    final String sFacele = _siNoToTF(oBody['esFacturaElectronica']);
    final String sLibCom = _siNoToTF(oBody['mostrarEnLibro']);
    final String sEnvMar = _siNoToTF(oBody['enviarMarangatu']);

    // Estado actual de la compra frente al Marangatú (CMC_YAENVI: 'T' ya fue enviado / 'F' aún no fue enviado). Si la clave 'yaEnviado' no llega en el body (clientes anteriores), al
    // modificar se conserva la marca que ya tiene la compra en la base.
    final bool bYaEnviadoEnBody = oBody.containsKey('yaEnviado');
    String sYaEnviado = _siNoToTF(oBody['yaEnviado']);

    // Importes del Grupo 1 y del Grupo 3 (los importes gravado 10%/5% y exento no se guardan: salen de los importes del Grupo 1).
    final double dExentas    = _toDouble(oBody['exentas']);
    final double dGravadas10 = _toDouble(oBody['gravadas10']);
    final double dIva10      = _toDouble(oBody['iva10']);
    final double dGravadas5  = _toDouble(oBody['gravadas5']);
    final double dIva5       = _toDouble(oBody['iva5']);
    final double dIre        = _toDouble(oBody['importeIreSimple']);
    final double dIrp        = _toDouble(oBody['importeIrpSimple']);
    final double dNoImput    = _toDouble(oBody['importeNoImputable']);
    for (final double dValor in <double>[dExentas, dGravadas10, dIva10, dGravadas5, dIva5, dIre, dIrp, dNoImput]) {
      if (dValor < 0) return _error(400, 'Los importes no pueden ser negativos');
    }
    if ((dExentas + dGravadas10 + dIva10 + dGravadas5 + dIva5) <= 0) {
      return _error(400, 'Debe ingresar un importe mayor que cero en Exentas, Gravadas 10%, I.V.A. 10%, Gravadas 5% o I.V.A. 5%');
    }

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Detalle: los importes se manejan en diezmilésimas (NUMERIC(18,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)            return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0) return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 60)   return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 60 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      // Cada fila viaja con el identificador de su cuenta en el Plan (CUE_IDENTI), nunca con el número.
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber) return _error(400, 'La suma del Debe debe ser exactamente igual a la suma del Haber y mayor que cero');

    // Cuadre de los cuatro totales (regla general, con Enviar a Marangatú = Sí o No): el Total de la pestaña Detalles (los cinco importes del Grupo 1), el Total del comprobante
    // (la suma de los seis importes del Grupo 3) y las sumas del Debe y del Haber del detalle tienen que ser el mismo número; si hay diferencias, no se graba.
    final int iTotalGrupo1 =
        ((_toDouble(oBody['exentas']) + _toDouble(oBody['gravadas10']) + _toDouble(oBody['iva10']) + _toDouble(oBody['gravadas5']) + _toDouble(oBody['iva5'])) * 10000).round();
    final int iTotalComprobante = (_toDouble(oBody['totalComprobante']) * 10000).round();
    if (iTotalGrupo1 != iTotalComprobante || iTotalGrupo1 != iTotalDebe || iTotalGrupo1 != iTotalHaber) {
      return _error(400, 'El Total, el Total del comprobante, la suma del Debe y la suma del Haber deben ser iguales');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Sucursal por su identificador (SUC_IDENTI).
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'La sucursal no existe');

      // Proveedor por su identificador (PRO_IDENTI).
      final List<Map<String, dynamic>> lstProv = await oDb.query(
        'SELECT 1 FROM PROVEEDORES WHERE PRO_SERVID = ${Config.servidorNro} AND PRO_IDENTI = $iProveedor',
      );
      if (lstProv.isEmpty) return _error(400, 'El proveedor no existe');

      // Documento de compra por su identificador (DOC_IDENTI): su código (FCON, FCRE, ...) define si la compra lleva cuotas (Factura Crédito).
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT TRIM(DOC_CODIGO) AS DOC_CODIGO FROM DOC_COMPRAS WHERE DOC_SERVID = ${Config.servidorNro} AND DOC_IDENTI = $iDocIdenti',
      );
      if (lstDoc.isEmpty) return _error(400, 'El tipo de documento no existe');
      final String sDocCodigo = (lstDoc.first['doc_codigo'] ?? '').toString().trim().toUpperCase();

      // Cantidad de cuotas: solo en Factura Crédito (1..240; vacío o 0 → 1). En los demás tipos vale 0.
      int iCuotas = _toInt(oBody['cantidadCuotas']);
      if (sDocCodigo == 'FCRE') {
        if (iCuotas == 0) iCuotas = 1;
        if (iCuotas < 1 || iCuotas > 240) return _error(400, 'Cantidad de cuotas debe estar entre 1 y 240');
      } else {
        if (iCuotas < 0 || iCuotas > 240) return _error(400, 'Cantidad de cuotas fuera de rango (0..240)');
        iCuotas = 0;
      }

      // Timbrado del proveedor por su identificador (TIM_IDENTI), si vino (0 = sin timbrado): debe existir, ser del proveedor, estar activo y estar VIGENTE en la Fecha de la
      // compra (misma regla que ClaseTimbradosComun.esVigenteEnFecha en la app): desde TIM_FECINI inclusive y hasta TIM_FECFIN inclusive; sin TIM_FECFIN (NULL) la vigencia vale
      // hasta el 31/12/2099. Sin TIM_FECINI no se puede comprobar.
      int iTimbrado = 0;
      if (iTimbradoId > 0) {
        final List<Map<String, dynamic>> lstTim = await oDb.query(
          'SELECT TIM_IDENTI, TRIM(TIM_NUMERO) AS TIM_NUMERO, TIM_FECINI, TIM_FECFIN FROM TIMBRADOS_PROV '
          "WHERE TIM_SERVID = ${Config.servidorNro} AND TIM_IDENTI = $iTimbradoId AND TIM_IDEPRO = $iProveedor AND TIM_ESTADO = 'A'",
        );
        if (lstTim.isEmpty) return _error(400, 'El Timbrado N° no existe para este proveedor');
        final String sNumeroTimbrado = (lstTim.first['tim_numero'] ?? '').toString().trim();
        final DateTime? fTimbradoIni = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecini']));
        final DateTime fTimbradoFin  = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecfin'])) ?? DateTime(2099, 12, 31);
        if (fTimbradoIni == null || fFecha.isBefore(fTimbradoIni) || fFecha.isAfter(fTimbradoFin)) {
          return _error(400, 'El Timbrado N° $sNumeroTimbrado no está vigente en la Fecha de la compra');
        }
        iTimbrado = _toInt(lstTim.first['tim_identi']);
      }

      // UQ_COMPRASCAB: no puede repetirse tipo de documento + número + proveedor en otra compra.
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT CMC_IDENTI FROM COMPRASCAB WHERE CMC_SERVID = ${Config.servidorNro} AND CMC_IDETDC = $iDocIdenti '
        'AND TRIM(CMC_NRODOC) = ${FirebirdService.escape(sNumero)} AND CMC_IDEPRO = $iProveedor AND CMC_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una compra con ese tipo de documento, número y proveedor');

      // Cada cuenta del detalle debe ser asentable en el Plan del mismo servidor + ejercicio + sucursal: la cuenta viaja por su identificador (CUE_IDENTI), como en Asientos.
      if (listDetalles.isNotEmpty) {
        final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
        final List<Map<String, dynamic>> lstPlan = await oDb.query(
          'SELECT CUE_IDENTI FROM CUENTAS '
          "WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal AND CUE_ASENTA = 'T' "
          'AND CUE_IDENTI IN (${setCuentas.join(', ')})',
        );
        final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
        for (int i = 0; i < listDetalles.length; i++) {
          if (!setCuentasPlan.contains(listDetalles[i]['cuenta'] as int)) {
            return _error(400, 'Fila ${i + 1}: la cuenta no existe o no es asentable en el Plan de este ejercicio y sucursal');
          }
        }
      }

      // Al modificar: la compra debe existir y se conservan la marca de envío a Marangatú (CMC_YAENVI, salvo que el body traiga 'yaEnviado') y el asiento enlazado (CMC_IDEASC =
      // ASC_IDENTI, nunca el número del asiento).
      int iAsientoId     = 0;
      int iNumeroAsiento = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT CMC_IDEASC, CMC_YAENVI FROM COMPRASCAB WHERE CMC_SERVID = ${Config.servidorNro} AND CMC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'La compra no existe');
        if (!bYaEnviadoEnBody) sYaEnviado = (lstCab.first['cmc_yaenvi'] == 'T') ? 'T' : 'F';
        final int iAsientoActual = _toInt(lstCab.first['cmc_ideasc']);
        if (iAsientoActual > 0) {
          final List<Map<String, dynamic>> lstAsi = await oDb.query(
            'SELECT ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iAsientoActual',
          );
          if (lstAsi.isNotEmpty) {
            iAsientoId     = _toInt(lstAsi.first['asc_identi']);
            iNumeroAsiento = _toInt(lstAsi.first['asc_numero']);
          }
        }
      }

      // El asiento de la compra (cabecera y filas) y la compra (cabecera y filas) se graban en UN solo script con SET BAIL ON y un EXECUTE BLOCK: todo corre en la misma transacción,
      // así que si cualquier paso falla (por ejemplo una cuenta repetida en el detalle) no queda nada grabado a medias: ni un asiento sin compra, ni un asiento nuevo con la compra
      // anterior, ni una cabecera nueva con el detalle viejo. El asiento va primero porque COMPRASCAB.CMC_IDEASC guarda su ASC_IDENTI: al crear se pasa ASC_NUMERO = 0 y el trigger de
      // ASIENTOSCAB asigna el número; al modificar se conservan ASC_IDENTI y ASC_NUMERO y se rehacen las filas de los dos. Si el asiento enlazado ya no existe (iAsientoId = 0) se crea uno nuevo.
      final String sFechaSql     = _fechaCastSql('${iDia.toString().padLeft(2, '0')}/${iMes.toString().padLeft(2, '0')}/$iAno');
      final String sComentSql    = FirebirdService.escape(sComentarios);
      final String sTimbradoSql  = (iTimbrado > 0) ? '$iTimbrado' : 'NULL';
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\nSET TERM ^ ;\n');
      oScript.write('EXECUTE BLOCK\nAS\n  DECLARE VARIABLE ID_ASIENTO INTEGER;\n  DECLARE VARIABLE ID_COMPRA INTEGER;\nBEGIN\n');
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
        '${Config.servidorNro}, $iAsientoId, $iEjercicio, $iSucursal, $sFechaSql, $iNumeroAsiento, $sComentSql) RETURNING_VALUES ID_ASIENTO;\n',
      );

      // Cabecera: SP_CONTA_GRABAR_COMPRASCAB con los 26 parámetros en el orden de sus columnas. CMC_IDEASC (5º parámetro) es el ASC_IDENTI del asiento recién grabado (:ID_ASIENTO);
      // CMC_IDETIM va NULL si la compra no tiene timbrado. La clave única (tipo de documento + número + proveedor) la valida la base (UQ_COMPRASCAB).
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_COMPRASCAB('
        '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, :ID_ASIENTO, $sFechaSql, '
        "CAST('$sHora:00' AS TIME), "
        '$iDocIdenti, ${FirebirdService.escape(sNumero)}, $iCuotas, $iProveedor, $sTimbradoSql, '
        "'$sFacele', $iTipoAfectacion, "
        '${dExentas.toStringAsFixed(4)}, ${dGravadas10.toStringAsFixed(4)}, ${dIva10.toStringAsFixed(4)}, '
        '${dGravadas5.toStringAsFixed(4)}, ${dIva5.toStringAsFixed(4)}, '
        "'$sLibCom', '$sEnvMar', '$sYaEnviado', "
        '${dIre.toStringAsFixed(4)}, ${dIrp.toStringAsFixed(4)}, ${dNoImput.toStringAsFixed(4)}, '
        '$sComentSql) RETURNING_VALUES ID_COMPRA;\n',
      );

      // Detalles del asiento y de la compra: se borran los previos de los dos y se insertan todas las filas nuevas (las del asiento son las mismas de la compra: cuenta, Debe, Haber
      // y concepto). SP_CONTA_GRABAR_ASIENTOSDET y SP_CONTA_GRABAR_COMPRASDET no devuelven valor.
      oScript.write('  DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = :ID_ASIENTO;\n');
      oScript.write('  DELETE FROM COMPRASDET WHERE COM_SERVID = ${Config.servidorNro} AND COM_IDECAB = :ID_COMPRA;\n');
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, :ID_ASIENTO, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_COMPRASDET(${Config.servidorNro}, 0, :ID_COMPRA, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      oScript.write('END^\nSET TERM ; ^\n');
      await oDb.execute(oScript.toString());

      // La compra recién grabada (por su identificador al modificar, o por su clave única —tipo de documento + número + proveedor— al crear) y el número de su asiento: el enlace es
      // siempre COMPRASCAB.CMC_IDEASC = ASIENTOSCAB.ASC_IDENTI y el número sale de ASIENTOSCAB.ASC_NUMERO (lo mismo que expone V_CONTA_ABM_COMPRAS.CMC_NROASI).
      final List<Map<String, dynamic>> lstGrabada = await oDb.query(
        'SELECT C.CMC_IDENTI, A.ASC_NUMERO FROM COMPRASCAB C '
        'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = C.CMC_SERVID AND A.ASC_IDENTI = C.CMC_IDEASC '
        'WHERE C.CMC_SERVID = ${Config.servidorNro} AND '
        '${(iIdentificador > 0) ? 'C.CMC_IDENTI = $iIdentificador' : 'C.CMC_IDETDC = $iDocIdenti AND TRIM(C.CMC_NRODOC) = ${FirebirdService.escape(sNumero)} AND C.CMC_IDEPRO = $iProveedor'}',
      );
      if (lstGrabada.isEmpty) return _error(500, 'No se pudo recuperar la compra recién grabada');
      final int iIdCompra = _toInt(lstGrabada.first['cmc_identi']);
      iNumeroAsiento = _toInt(lstGrabada.first['asc_numero']);
      return _json(<String, dynamic>{'identificador': iIdCompra, 'numeroAsiento': iNumeroAsiento});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_COMPRASCAB')) return _error(400, 'Ya existe una compra con ese tipo de documento, número y proveedor');
      if (sMsg.contains('UQ_COMPRASDET')) return _error(400, 'La misma cuenta no puede repetirse en dos filas del detalle');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal, el proveedor o una cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/compras/<servid>/<identi>. Borra el asiento de la compra (ASIENTOSDET y ASIENTOSCAB, si CMC_IDEASC apunta a uno), los detalles (COMPRASDET) y la cabecera
  /// (COMPRASCAB), todo en un solo script con SET BAIL ON. Una compra que es la factura de una retención a proveedores (RETPROCAB.RPC_IDECOM = CMC_IDENTI) no se borra:
  /// primero se borra la retención.
  Future<Response> _borrarCompra(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // RETPROCAB referencia a la compra por su identificador (RPC_IDECOM = CMC_IDENTI) con una FK sin cascada: mientras haya una retención, la compra no se borra.
      final List<Map<String, dynamic>> lstRetencion = await oDb.query(
        'SELECT 1 FROM RETPROCAB WHERE RPC_SERVID = $iServidor AND RPC_IDECOM = $iIdenti',
      );
      if (lstRetencion.isNotEmpty) return _error(400, 'La compra tiene retenciones a proveedores asociadas y no se puede eliminar');
      // El asiento de la compra viaja por su identificador (CMC_IDEASC = ASC_IDENTI).
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT CMC_IDEASC FROM COMPRASCAB WHERE CMC_SERVID = $iServidor AND CMC_IDENTI = $iIdenti',
      );
      final int iAsientoId = (lstCab.isEmpty) ? 0 : _toInt(lstCab.first['cmc_ideasc']);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iAsientoId > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iAsientoId;\n');
        oScript.write('DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iAsientoId;\n');
      }
      oScript.write('DELETE FROM COMPRASDET WHERE COM_SERVID = $iServidor AND COM_IDECAB = $iIdenti;\n');
      oScript.write('DELETE FROM COMPRASCAB WHERE CMC_SERVID = $iServidor AND CMC_IDENTI = $iIdenti');
      await oDb.execute(oScript.toString());
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La compra está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── VENTAS (Cabecera + Detalle) ───────────────────────────────────────

  /// Códigos de DOC_VENTAS.DOC_CODIGO (mnemónico de 4 letras del modelo conta_master, DOC_SERVID = 1) en el orden de la spec 02_06_01: el frontend usa los códigos
  /// '01'..'14' en ese mismo orden (ClaseTipoDocumentoVentas.listValores).
  static const List<String> _listDocVentasCodigo = <String>[
    'FCON', 'FCRE', 'CVEN', 'FEXP', 'COMP', 'NDEB', 'NCRE',
    'BOLV', 'CINT', 'BTPP', 'TMAQ', 'BLJA', 'BTTA', 'EAEP',
  ];

  /// GET /api/conta/tipos-doc-venta. Catálogo de documentos de venta (V_CONTA_ABM_DOC_VENTAS) con el identificador (DOC_IDENTI) y el código del frente ('01'..'14'): al backend
  /// la venta viaja con el identificador del tipo de documento, nunca con el código.
  Future<Response> _listarTiposDocVenta(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT DOC_IDENTI, TRIM(DOC_CODIGO) AS DOC_CODIGO, DOC_NOMBRE FROM V_CONTA_ABM_DOC_VENTAS '
        'WHERE DOC_SERVID = ${Config.servidorNro} ORDER BY DOC_IDENTI',
      );
      final Map<int, String> mapCodigoDoc = _mapCodigoDocumento(lstDoc, _listDocVentasCodigo);
      return _json(<Map<String, dynamic>>[
        for (final Map<String, dynamic> oDoc in lstDoc)
          if (mapCodigoDoc[_toInt(oDoc['doc_identi'])] != null)
            <String, dynamic>{
              'identificador' : _toInt(oDoc['doc_identi']),
              'codigo'        : mapCodigoDoc[_toInt(oDoc['doc_identi'])],
              'nombre'        : (oDoc['doc_nombre'] ?? '').toString(),
            },
      ]);
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// GET /api/conta/ventas. Lista las ventas del tenant (V_CONTA_ABM_VENTAS) con la sucursal, el cliente, el documento de venta y el timbrado propio resueltos con LEFT JOIN
  /// (el registro se muestra aunque falte alguna referencia) y las filas de V_CONTA_VENTASDET en la clave 'detalles' (con el número, la subcuenta y el nombre de la cuenta).
  /// 'total' (Grupo 1) se calcula: exentas + gravadas 10% + IVA 10% + gravadas 5% + IVA 5%. Los seis importes del Grupo 3 y el 'totalComprobante' (su suma, no se guarda) salen
  /// de _importesResolucion según el régimen de I.R.E. de la Empresa (EMP_CUAIRE): con NPG o SIM son los importes que calcula la aplicación (espejo de
  /// ClaseVentasLogica.importesCalculadosResolucion) e ignoran lo guardado; con los demás regímenes gravado 10%/5% y exento son el espejo de los importes del Grupo 1 (VENTASCAB
  /// no los guarda aparte) e 'importeIreSimple', 'importeIrpSimple' e 'importeNoImputable' se leen de VTC_IMPIRE/VTC_IMPIRP/VTC_IMPNOI. 'yaEnviado' es la marca de envío al
  /// Marangatú de VTC_YAENVI ('S' ya fue enviado / 'N' aún no fue enviado).
  Future<Response> _listarVentas(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT DOC_IDENTI, TRIM(DOC_CODIGO) AS DOC_CODIGO, DOC_NOMBRE FROM V_CONTA_ABM_DOC_VENTAS '
        'WHERE DOC_SERVID = ${Config.servidorNro} ORDER BY DOC_IDENTI',
      );
      final Map<int, String> mapCodigoDoc = _mapCodigoDocumento(lstDoc, _listDocVentasCodigo);
      // Régimen de I.R.E. de la Empresa (tabla de un solo registro por servidor): define los importes del Grupo 3 de la pestaña Resolución 90/2021 ('GEN', 'SIM', 'RES' o 'NPG'; ''
      // si no hay registro de Empresa).
      final List<Map<String, dynamic>> lstEmp = await oDb.query(
        'SELECT EMP_CUAIRE FROM V_CONTA_ABM_EMPRESA WHERE EMP_SERVID = ${Config.servidorNro}',
      );
      final String sIre = lstEmp.isEmpty ? '' : _codigoIre(lstEmp.first['emp_cuaire']);
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT C.VTC_SERVID, C.VTC_IDENTI, C.VTC_ANOEJE, C.VTC_IDESUC, C.VTC_IDEASC, C.VTC_NROASI, C.VTC_FECHAX, C.VTC_HORAXX, '
          'C.VTC_IDETDV, C.VTC_NRODOC, C.VTC_CANCUO, C.VTC_IDECLI, C.VTC_IDETIM, '
          'C.VTC_EXENTA, C.VTC_GRAV10, C.VTC_IVA010, C.VTC_GRAV05, C.VTC_IVA005, C.VTC_LIBVEN, C.VTC_ENVMAR, C.VTC_YAENVI, '
          'C.VTC_IMPIRE, C.VTC_IMPIRP, C.VTC_IMPNOI, CAST(C.VTC_COMENT AS VARCHAR(500)) AS VTC_COMENT, '
          'S.SUC_CODIGO, S.SUC_NOMBRE, S.SUC_CNSUCU, D.DOC_NOMBRE, '
          'CL.CLI_CODIGO, CL.CLI_NOMBRE, CL.CLI_CNCLIE, CL.CLI_CODTDI, CL.CLI_NROIDE, '
          'T.TIM_NUMERO, T.TIM_FECINI, T.TIM_FECFIN '
        'FROM V_CONTA_ABM_VENTAS C '
          'LEFT JOIN V_CONTA_ABM_SUCURSALES S ON S.SUC_SERVID = C.VTC_SERVID AND S.SUC_IDENTI = C.VTC_IDESUC '
          'LEFT JOIN V_CONTA_ABM_DOC_VENTAS D ON D.DOC_SERVID = C.VTC_SERVID AND D.DOC_IDENTI = C.VTC_IDETDV '
          'LEFT JOIN V_CONTA_ABM_CLIENTES CL ON CL.CLI_SERVID = C.VTC_SERVID AND CL.CLI_IDENTI = C.VTC_IDECLI '
          'LEFT JOIN V_CONTA_ABM_TIMBRADOS_PROP T ON T.TIM_SERVID = C.VTC_SERVID AND T.TIM_IDENTI = C.VTC_IDETIM '
        'WHERE C.VTC_SERVID = ${Config.servidorNro} ORDER BY C.VTC_ANOEJE DESC, C.VTC_FECHAX DESC, C.VTC_IDENTI DESC',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT D.VEN_IDECAB, D.VEN_NUMCUE, D.VEN_NUMSUB, D.VEN_NOMCUE, D.VEN_DEBEXX, D.VEN_HABERX, CAST(D.VEN_COMENT AS VARCHAR(500)) AS VEN_COMENT '
        'FROM V_CONTA_VENTASDET D WHERE D.VEN_SERVID = ${Config.servidorNro} ORDER BY D.VEN_IDECAB, D.VEN_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['ven_idecab']), () => <Map<String, dynamic>>[]).add(_ventaDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _ventaDesdeFila(o, mapDetalles[_toInt(o['vtc_identi'])] ?? <Map<String, dynamic>>[], mapCodigoDoc, sIre)).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_VENTAS (con sucursal, documento, cliente y timbrado propio resueltos) al JSON de la venta + la lista 'detalles'. Los seis importes del Grupo 3
  /// y el 'totalComprobante' los deriva _importesResolucion con el régimen de I.R.E. de la Empresa (sIre).
  Map<String, dynamic> _ventaDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles, Map<int, String> mapCodigoDoc, String sIre) {
    final double dExentas    = _toDouble(o['vtc_exenta']);
    final double dGravadas10 = _toDouble(o['vtc_grav10']);
    final double dIva10      = _toDouble(o['vtc_iva010']);
    final double dGravadas5  = _toDouble(o['vtc_grav05']);
    final double dIva5       = _toDouble(o['vtc_iva005']);
    final double dIre        = _toDouble(o['vtc_impire']);
    final double dIrp        = _toDouble(o['vtc_impirp']);
    final double dNoImput    = _toDouble(o['vtc_impnoi']);
    final Map<String, double> mapResolucion = _importesResolucion(dGravadas10, dIva10, dGravadas5, dIva5, dExentas, dIre, dIrp, dNoImput, sIre);
    double dTotalComprobante = 0;
    for (final double dImporte in mapResolucion.values) {
      dTotalComprobante += dImporte;
    }
    return <String, dynamic>{
      'servidor'             : o['vtc_servid'],
      'identificador'        : o['vtc_identi'],
      'ejercicio'            : o['vtc_anoeje'],
      'sucursalCodigo'       : (o['suc_codigo'] ?? '').toString().trim(),
      'sucursalNombre'       : (o['suc_nombre'] ?? '').toString(),
      'sucursalEtiqueta'     : (o['suc_cnsucu'] ?? '').toString(),
      'numeroAsiento'        : _toInt(o['vtc_nroasi']),
      'fecha'                : _fechaFirebirdADdMmAaaa(o['vtc_fechax']),
      'hora'                 : _soloHoraMm(o['vtc_horaxx']),
      'tipoDocumento'        : mapCodigoDoc[_toInt(o['vtc_idetdv'])] ?? '',
      'tipoDocumentoNombre'  : (o['doc_nombre'] ?? '').toString(),
      'numero'               : (o['vtc_nrodoc'] ?? '').toString().trim(),
      'cantidadCuotas'       : _toInt(o['vtc_cancuo']),
      'clienteCodigo'        : (o['cli_codigo'] ?? '').toString().trim(),
      'clienteNombre'        : (o['cli_nombre'] ?? '').toString(),
      'clienteEtiqueta'      : (o['cli_cnclie'] ?? '').toString(),
      'tipoIdentificacion'   : _tipoIdentificacionTercero((o['cli_codtdi'] ?? '').toString()),
      'identificacion'       : (o['cli_nroide'] ?? '').toString().trim(),
      'timbradoNumero'       : (o['tim_numero'] ?? '').toString().trim(),
      'vigenteDesde'         : _fechaFirebirdADdMmAaaa(o['tim_fecini']),
      'vigenteHasta'         : _fechaFirebirdADdMmAaaa(o['tim_fecfin']),
      'mostrarEnLibro'       : _siNo(o['vtc_libven']),
      'enviarMarangatu'      : _siNo(o['vtc_envmar']),
      'yaEnviado'            : _siNo(o['vtc_yaenvi']),
      'exentas'              : dExentas,
      'gravadas10'           : dGravadas10,
      'iva10'                : dIva10,
      'gravadas5'            : dGravadas5,
      'iva5'                 : dIva5,
      'total'                : dExentas + dGravadas10 + dIva10 + dGravadas5 + dIva5,
      'imponibleRenta'       : dIre,
      'importeGravado10'     : mapResolucion['importeGravado10'],
      'importeGravado5'      : mapResolucion['importeGravado5'],
      'importeExento'        : mapResolucion['importeExento'],
      'importeIreSimple'     : mapResolucion['importeIreSimple'],
      'importeIrpSimple'     : mapResolucion['importeIrpSimple'],
      'importeNoImputable'   : mapResolucion['importeNoImputable'],
      'totalComprobante'     : dTotalComprobante,
      'comentarios'          : (o['vtc_coment'] ?? '').toString().trim(),
      'detalles'             : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_VENTASDET (con el número, la subcuenta y el nombre de la cuenta resueltos) al JSON del detalle de la venta.
  Map<String, dynamic> _ventaDetalleDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'numeroCuenta'    : (o['ven_numcue'] ?? '').toString().trim(),
    'numeroSubcuenta' : (o['ven_numsub'] ?? '').toString().trim(),
    'nombreCuenta'    : (o['ven_nomcue'] ?? '').toString(),
    'debe'            : _toDouble(o['ven_debexx']),
    'haber'           : _toDouble(o['ven_haberx']),
    'concepto'        : (o['ven_coment'] ?? '').toString().trim(),
  };

  /// POST /api/conta/ventas. Body: { identificador, ejercicio, sucursal (SUC_IDENTI), fecha (dd/mm/aaaa), hora (HH:MM), tipoDocumento (DOC_IDENTI de DOC_VENTAS), numero,
  /// cantidadCuotas, cliente (CLI_IDENTI), timbrado (TIM_IDENTI de TIMBRADOS_PROP; 0 = sin timbrado), mostrarEnLibro ('S'/'N'), enviarMarangatu ('S'/'N'), yaEnviado ('S'/'N',
  /// marca de envío al Marangatú = VTC_YAENVI), exentas, gravadas10, iva10, gravadas5, iva5, importeIreSimple, importeIrpSimple, importeNoImputable, totalComprobante,
  /// comentarios, detalles: [ { cuenta (CUE_IDENTI), debe, haber, concepto } ] }.
  /// Los registros de las tablas relacionadas viajan SIEMPRE por su identificador (sucursal, cliente, tipo de documento, timbrado y cuenta de cada fila), nunca por un código ni
  /// por un número: es la regla de todos los formularios de la aplicación.
  /// Validaciones (spec 02_06): ejercicio 2020..año actual; fecha real dentro del ejercicio; hora HH:MM; sucursal, cliente, tipo de documento y timbrado propio existentes (el
  /// timbrado, además, activo y vigente en la Fecha de la venta: TIM_FECINI <= fecha <= TIM_FECFIN, sin TIM_FECFIN vale el 31/12/2099); cuotas 0..240 (solo Factura Crédito; 0 en
  /// los demás tipos); importes >= 0 y al menos uno de los cinco del Grupo 1 mayor que cero; comentarios hasta 500 y concepto hasta 60; al menos una fila de detalle, por fila un
  /// solo lado Debe o Haber mayor que cero y la cuenta asentable en el Plan del ejercicio y la sucursal; suma del Debe = suma del Haber y mayor que cero; cuadre de los cuatro
  /// totales (regla general, con Enviar a Marangatú = Sí o No): el Total del Grupo 1, el Total del comprobante que manda el front (la suma de los seis importes del Grupo 3), la
  /// suma del Debe y la del Haber tienen que ser el mismo número; no se repite tipo de documento + número en otra venta.
  /// La venta graba su asiento contable en la misma llamada: primero se crea o se rehace el asiento (SP_CONTA_GRABAR_ASIENTOSCAB y SP_CONTA_GRABAR_ASIENTOSDET con las mismas
  /// filas del detalle de la venta: cuenta CUE_IDENTI, Debe, Haber y concepto; el comentario del asiento es el de la venta) y después la cabecera con SP_CONTA_GRABAR_VENTASCAB,
  /// a la que se le pasa el ASC_IDENTI del asiento en VTC_IDEASC (5º parámetro): la venta se enlaza con su asiento por identificador, nunca por el número. Los detalles de la
  /// venta van con SP_CONTA_GRABAR_VENTASDET en el mismo script con SET BAIL ON. Al modificar se conservan VTC_YAENVI (cuando la clave 'yaEnviado' no viene en el body) y el
  /// asiento enlazado (mismo ASC_IDENTI y mismo ASC_NUMERO); si el asiento enlazado ya no existe se crea uno nuevo. Devuelve { identificador, numeroAsiento }.
  Future<Response> _grabarVenta(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    // Hora HH:MM.
    final RegExpMatch? oMatchHora = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch((oBody['hora'] as String?)?.trim() ?? '');
    if (oMatchHora == null) return _error(400, 'Hora inválida (HH:MM)');
    final int iHoraH = int.parse(oMatchHora.group(1)!);
    final int iHoraM = int.parse(oMatchHora.group(2)!);
    if (iHoraH < 0 || iHoraH > 23 || iHoraM < 0 || iHoraM > 59) return _error(400, 'Hora inválida (HH:MM)');
    final String sHora = '${iHoraH.toString().padLeft(2, '0')}:${iHoraM.toString().padLeft(2, '0')}';

    // Tipo de documento: identificador de DOC_VENTAS (el código del documento —'FCON', 'FCRE', ...—, que define las cuotas, se lee de la tabla en el bloque de BD).
    final int iDocIdenti = _toInt(oBody['tipoDocumento']);
    if (iDocIdenti <= 0) return _error(400, 'Tipo de documento inválido');

    final String sNumero = (oBody['numero'] as String?)?.trim() ?? '';
    if (sNumero.isEmpty) return _error(400, 'Número de documento es obligatorio');
    if (sNumero.length > 16) return _error(400, 'Número de documento demasiado largo (máximo 16 caracteres)');

    final int iCliente = _toInt(oBody['cliente']);
    if (iCliente <= 0) return _error(400, 'Cliente es obligatorio');

    final int iTimbradoId = _toInt(oBody['timbrado']);
    if (iTimbradoId < 0) return _error(400, 'Timbrado N° inválido');

    final String sLibVen = _siNoToTF(oBody['mostrarEnLibro']);
    final String sEnvMar = _siNoToTF(oBody['enviarMarangatu']);

    // Estado actual de la venta frente al Marangatú (VTC_YAENVI: 'T' ya fue enviado / 'F' aún no fue enviado). Si la clave 'yaEnviado' no llega en el body (clientes
    // anteriores), al modificar se conserva la marca que ya tiene la venta en la base.
    final bool bYaEnviadoEnBody = oBody.containsKey('yaEnviado');
    String sYaEnviado = _siNoToTF(oBody['yaEnviado']);

    // Importes del Grupo 1 y del Grupo 3 (los importes gravado 10%/5% y exento no se guardan: salen de los importes del Grupo 1).
    final double dExentas    = _toDouble(oBody['exentas']);
    final double dGravadas10 = _toDouble(oBody['gravadas10']);
    final double dIva10      = _toDouble(oBody['iva10']);
    final double dGravadas5  = _toDouble(oBody['gravadas5']);
    final double dIva5       = _toDouble(oBody['iva5']);
    final double dIre        = _toDouble(oBody['importeIreSimple']);
    final double dIrp        = _toDouble(oBody['importeIrpSimple']);
    final double dNoImput    = _toDouble(oBody['importeNoImputable']);
    for (final double dValor in <double>[dExentas, dGravadas10, dIva10, dGravadas5, dIva5, dIre, dIrp, dNoImput]) {
      if (dValor < 0) return _error(400, 'Los importes no pueden ser negativos');
    }
    if ((dExentas + dGravadas10 + dIva10 + dGravadas5 + dIva5) <= 0) {
      return _error(400, 'Debe ingresar un importe mayor que cero en Exentas, Gravadas 10%, I.V.A. 10%, Gravadas 5% o I.V.A. 5%');
    }

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Detalle: los importes se manejan en diezmilésimas (NUMERIC(18,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)              return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0)   return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0)   return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 60)     return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 60 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      // Cada fila viaja con el identificador de su cuenta en el Plan (CUE_IDENTI), nunca con el número.
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber) return _error(400, 'La suma del Debe debe ser exactamente igual a la suma del Haber y mayor que cero');

    // Cuadre de los cuatro totales (regla general, con Enviar a Marangatú = Sí o No): el Total de la pestaña Detalles (los cinco importes del Grupo 1), el Total del comprobante
    // (la suma de los seis importes del Grupo 3) y las sumas del Debe y del Haber del detalle tienen que ser el mismo número; si hay diferencias, no se graba.
    final int iTotalGrupo1 =
        ((_toDouble(oBody['exentas']) + _toDouble(oBody['gravadas10']) + _toDouble(oBody['iva10']) + _toDouble(oBody['gravadas5']) + _toDouble(oBody['iva5'])) * 10000).round();
    final int iTotalComprobante = (_toDouble(oBody['totalComprobante']) * 10000).round();
    if (iTotalGrupo1 != iTotalComprobante || iTotalGrupo1 != iTotalDebe || iTotalGrupo1 != iTotalHaber) {
      return _error(400, 'El Total, el Total del comprobante, la suma del Debe y la suma del Haber deben ser iguales');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Sucursal por su identificador (SUC_IDENTI).
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'La sucursal no existe');

      // Cliente por su identificador (CLI_IDENTI).
      final List<Map<String, dynamic>> lstCli = await oDb.query(
        'SELECT 1 FROM CLIENTES WHERE CLI_SERVID = ${Config.servidorNro} AND CLI_IDENTI = $iCliente',
      );
      if (lstCli.isEmpty) return _error(400, 'El cliente no existe');

      // Documento de venta por su identificador (DOC_IDENTI): su código (FCON, FCRE, ...) define si la venta lleva cuotas (Factura Crédito).
      final List<Map<String, dynamic>> lstDoc = await oDb.query(
        'SELECT TRIM(DOC_CODIGO) AS DOC_CODIGO FROM DOC_VENTAS WHERE DOC_SERVID = ${Config.servidorNro} AND DOC_IDENTI = $iDocIdenti',
      );
      if (lstDoc.isEmpty) return _error(400, 'El tipo de documento no existe');
      final String sDocCodigo = (lstDoc.first['doc_codigo'] ?? '').toString().trim().toUpperCase();

      // Cantidad de cuotas: solo en Factura Crédito (1..240; vacío o 0 → 1). En los demás tipos vale 0.
      int iCuotas = _toInt(oBody['cantidadCuotas']);
      if (sDocCodigo == 'FCRE') {
        if (iCuotas == 0) iCuotas = 1;
        if (iCuotas < 1 || iCuotas > 240) return _error(400, 'Cantidad de cuotas debe estar entre 1 y 240');
      } else {
        if (iCuotas < 0 || iCuotas > 240) return _error(400, 'Cantidad de cuotas fuera de rango (0..240)');
        iCuotas = 0;
      }

      // Timbrado propio por su identificador (TIM_IDENTI), si vino (0 = sin timbrado): debe existir, estar activo y estar VIGENTE en la Fecha de la venta (misma regla que
      // ClaseTimbradosComun.esVigenteEnFecha en la app): desde TIM_FECINI inclusive y hasta TIM_FECFIN inclusive; sin TIM_FECFIN (NULL) la vigencia vale hasta el 31/12/2099.
      // Sin TIM_FECINI no se puede comprobar.
      int iTimbrado = 0;
      if (iTimbradoId > 0) {
        final List<Map<String, dynamic>> lstTim = await oDb.query(
          'SELECT TIM_IDENTI, TRIM(TIM_NUMERO) AS TIM_NUMERO, TIM_FECINI, TIM_FECFIN FROM TIMBRADOS_PROP '
          "WHERE TIM_SERVID = ${Config.servidorNro} AND TIM_IDENTI = $iTimbradoId AND TIM_ESTADO = 'A'",
        );
        if (lstTim.isEmpty) return _error(400, 'El Timbrado N° no existe');
        final String sNumeroTimbrado = (lstTim.first['tim_numero'] ?? '').toString().trim();
        final DateTime? fTimbradoIni = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecini']));
        final DateTime fTimbradoFin  = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecfin'])) ?? DateTime(2099, 12, 31);
        if (fTimbradoIni == null || fFecha.isBefore(fTimbradoIni) || fFecha.isAfter(fTimbradoFin)) {
          return _error(400, 'El Timbrado N° $sNumeroTimbrado no está vigente en la Fecha de la venta');
        }
        iTimbrado = _toInt(lstTim.first['tim_identi']);
      }

      // VENTASCAB no tiene clave única de documento: no puede repetirse tipo de documento + número en otra venta.
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT VTC_IDENTI FROM VENTASCAB WHERE VTC_SERVID = ${Config.servidorNro} AND VTC_IDETDV = $iDocIdenti '
        'AND TRIM(VTC_NRODOC) = ${FirebirdService.escape(sNumero)} AND VTC_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una venta con ese tipo de documento y número');

      // Cada cuenta del detalle debe ser asentable en el Plan del mismo servidor + ejercicio + sucursal: la cuenta viaja por su identificador (CUE_IDENTI), como en Asientos.
      if (listDetalles.isNotEmpty) {
        final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
        final List<Map<String, dynamic>> lstPlan = await oDb.query(
          'SELECT CUE_IDENTI FROM CUENTAS '
          "WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal AND CUE_ASENTA = 'T' "
          'AND CUE_IDENTI IN (${setCuentas.join(', ')})',
        );
        final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
        for (int i = 0; i < listDetalles.length; i++) {
          if (!setCuentasPlan.contains(listDetalles[i]['cuenta'] as int)) {
            return _error(400, 'Fila ${i + 1}: la cuenta no existe o no es asentable en el Plan de este ejercicio y sucursal');
          }
        }
      }

      // Al modificar: la venta debe existir y se conservan la marca de envío a Marangatú (VTC_YAENVI, salvo que el body traiga 'yaEnviado') y el asiento enlazado (VTC_IDEASC =
      // ASC_IDENTI, nunca el número del asiento).
      int iAsientoId     = 0;
      int iNumeroAsiento = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT VTC_IDEASC, VTC_YAENVI FROM VENTASCAB WHERE VTC_SERVID = ${Config.servidorNro} AND VTC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'La venta no existe');
        if (!bYaEnviadoEnBody) sYaEnviado = (lstCab.first['vtc_yaenvi'] == 'T') ? 'T' : 'F';
        final int iAsientoActual = _toInt(lstCab.first['vtc_ideasc']);
        if (iAsientoActual > 0) {
          final List<Map<String, dynamic>> lstAsi = await oDb.query(
            'SELECT ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iAsientoActual',
          );
          if (lstAsi.isNotEmpty) {
            iAsientoId     = _toInt(lstAsi.first['asc_identi']);
            iNumeroAsiento = _toInt(lstAsi.first['asc_numero']);
          }
        }
      }

      // El asiento de la venta (cabecera y filas) y la venta (cabecera y filas) se graban en UN solo script con SET BAIL ON y un EXECUTE BLOCK: todo corre en la misma
      // transacción, así que si cualquier paso falla (por ejemplo una cuenta repetida en el detalle) no queda nada grabado a medias. El asiento va primero porque
      // VENTASCAB.VTC_IDEASC guarda su ASC_IDENTI: al crear se pasa ASC_NUMERO = 0 y el trigger de ASIENTOSCAB asigna el número; al modificar se conservan ASC_IDENTI y
      // ASC_NUMERO y se rehacen las filas de los dos. Si el asiento enlazado ya no existe (iAsientoId = 0) se crea uno nuevo.
      final String sFechaSql     = _fechaCastSql('${iDia.toString().padLeft(2, '0')}/${iMes.toString().padLeft(2, '0')}/$iAno');
      final String sComentSql    = FirebirdService.escape(sComentarios);
      final String sTimbradoSql  = (iTimbrado > 0) ? '$iTimbrado' : '0';
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\nSET TERM ^ ;\n');
      oScript.write('EXECUTE BLOCK\nAS\n  DECLARE VARIABLE ID_ASIENTO INTEGER;\n  DECLARE VARIABLE ID_VENTA INTEGER;\nBEGIN\n');
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
        '${Config.servidorNro}, $iAsientoId, $iEjercicio, $iSucursal, $sFechaSql, $iNumeroAsiento, $sComentSql) RETURNING_VALUES ID_ASIENTO;\n',
      );

      // Cabecera: SP_CONTA_GRABAR_VENTASCAB con los 24 parámetros en el orden de sus columnas. VTC_IDEASC (5º parámetro) es el ASC_IDENTI del asiento recién grabado
      // (:ID_ASIENTO); VTC_IDETIM va 0 si la venta no tiene timbrado (la columna es NOT NULL y no tiene FK a TIMBRADOS_PROP).
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_VENTASCAB('
        '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, :ID_ASIENTO, $sFechaSql, '
        "CAST('$sHora:00' AS TIME), "
        '$iDocIdenti, ${FirebirdService.escape(sNumero)}, $iCuotas, $iCliente, $sTimbradoSql, '
        "'$sLibVen', ${dExentas.toStringAsFixed(4)}, ${dGravadas10.toStringAsFixed(4)}, ${dIva10.toStringAsFixed(4)}, "
        '${dGravadas5.toStringAsFixed(4)}, ${dIva5.toStringAsFixed(4)}, '
        "'$sEnvMar', '$sYaEnviado', "
        '${dIre.toStringAsFixed(4)}, ${dIrp.toStringAsFixed(4)}, ${dNoImput.toStringAsFixed(4)}, '
        '$sComentSql) RETURNING_VALUES ID_VENTA;\n',
      );

      // Detalles del asiento y de la venta: se borran los previos de los dos y se insertan todas las filas nuevas (las del asiento son las mismas de la venta: cuenta, Debe,
      // Haber y concepto). SP_CONTA_GRABAR_ASIENTOSDET y SP_CONTA_GRABAR_VENTASDET no devuelven valor.
      oScript.write('  DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = :ID_ASIENTO;\n');
      oScript.write('  DELETE FROM VENTASDET WHERE VEN_SERVID = ${Config.servidorNro} AND VEN_IDECAB = :ID_VENTA;\n');
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, :ID_ASIENTO, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_VENTASDET(${Config.servidorNro}, 0, :ID_VENTA, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      oScript.write('END^\nSET TERM ; ^\n');
      await oDb.execute(oScript.toString());

      // La venta recién grabada (por su identificador al modificar, o por tipo de documento + número al crear) y el número de su asiento: el enlace es siempre
      // VENTASCAB.VTC_IDEASC = ASIENTOSCAB.ASC_IDENTI y el número sale de ASIENTOSCAB.ASC_NUMERO (lo mismo que expone V_CONTA_ABM_VENTAS.VTC_NROASI).
      final List<Map<String, dynamic>> lstGrabada = await oDb.query(
        'SELECT FIRST 1 V.VTC_IDENTI, A.ASC_NUMERO FROM VENTASCAB V '
        'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = V.VTC_SERVID AND A.ASC_IDENTI = V.VTC_IDEASC '
        'WHERE V.VTC_SERVID = ${Config.servidorNro} AND '
        '${(iIdentificador > 0) ? 'V.VTC_IDENTI = $iIdentificador' : 'V.VTC_IDETDV = $iDocIdenti AND TRIM(V.VTC_NRODOC) = ${FirebirdService.escape(sNumero)}'} '
        'ORDER BY V.VTC_IDENTI DESC',
      );
      if (lstGrabada.isEmpty) return _error(500, 'No se pudo recuperar la venta recién grabada');
      final int iIdVenta = _toInt(lstGrabada.first['vtc_identi']);
      iNumeroAsiento = _toInt(lstGrabada.first['asc_numero']);
      return _json(<String, dynamic>{'identificador': iIdVenta, 'numeroAsiento': iNumeroAsiento});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_VENTASDET')) return _error(400, 'La misma cuenta no puede repetirse en dos filas del detalle');
      if (sMsg.contains('CHK_VENTASDET')) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal, el cliente o una cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/ventas/<servid>/<identi>. Borra el asiento de la venta (ASIENTOSDET y ASIENTOSCAB, si VTC_IDEASC apunta a uno), los detalles (VENTASDET) y la
  /// cabecera (VENTASCAB), todo en un solo script con SET BAIL ON. Una venta que es la factura de una retención a clientes (RETCLICAB.RCC_IDEVEN = VTC_IDENTI) o la factura
  /// cobrada de una cobranza (COBRANZASCAB.CBC_IDEFAC = VTC_IDENTI) no se borra: primero se borra la retención o la cobranza.
  Future<Response> _borrarVenta(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // RETCLICAB referencia a la venta por su identificador (RCC_IDEVEN = VTC_IDENTI) con una FK sin cascada: mientras haya una retención, la venta no se borra.
      final List<Map<String, dynamic>> lstRetencion = await oDb.query(
        'SELECT 1 FROM RETCLICAB WHERE RCC_SERVID = $iServidor AND RCC_IDEVEN = $iIdenti',
      );
      if (lstRetencion.isNotEmpty) return _error(400, 'La venta tiene retenciones a clientes asociadas y no se puede eliminar');
      // COBRANZASCAB referencia a la venta por su identificador (CBC_IDEFAC = VTC_IDENTI) con una FK sin cascada: mientras haya una cobranza, la venta no se borra.
      final List<Map<String, dynamic>> lstCobranza = await oDb.query(
        'SELECT 1 FROM COBRANZASCAB WHERE CBC_SERVID = $iServidor AND CBC_IDEFAC = $iIdenti',
      );
      if (lstCobranza.isNotEmpty) return _error(400, 'La venta tiene cobranzas asociadas y no se puede eliminar');
      // El asiento de la venta viaja por su identificador (VTC_IDEASC = ASC_IDENTI).
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT VTC_IDEASC FROM VENTASCAB WHERE VTC_SERVID = $iServidor AND VTC_IDENTI = $iIdenti',
      );
      final int iAsientoId = (lstCab.isEmpty) ? 0 : _toInt(lstCab.first['vtc_ideasc']);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iAsientoId > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iAsientoId;\n');
        oScript.write('DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iAsientoId;\n');
      }
      oScript.write('DELETE FROM VENTASDET WHERE VEN_SERVID = $iServidor AND VEN_IDECAB = $iIdenti;\n');
      oScript.write('DELETE FROM VENTASCAB WHERE VTC_SERVID = $iServidor AND VTC_IDENTI = $iIdenti');
      await oDb.execute(oScript.toString());
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La venta está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── RETENCIONES A CLIENTES (Cabecera + Detalle) ──────────────────────

  /// GET /api/conta/retenciones-clientes. Lista las retenciones a clientes (RETCLICAB) con la sucursal, el cliente, su tipo de identificación e identificación, el timbrado
  /// (TIMBRADOS_PROV) con su vigencia, la factura (la venta de RCC_IDEVEN: número y fecha) y los cinco importes de la factura derivados de la venta enlazada: Fecha
  /// Factura (VTC_FECHAX), Exentas (VTC_EXENTA), Gravadas (VTC_GRAV10 + VTC_GRAV05), I.V.A. (VTC_IVA010 + VTC_IVA005) y Total (exentas + gravadas + I.V.A.);
  /// más la lista 'detalles' (V_CONTA_RETCLIDET). La retención no guarda los importes de la factura: son siempre los de la venta.
  Future<Response> _listarRetencionesClientes(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT C.RCC_SERVID, C.RCC_IDENTI, C.RCC_ANOEJE, C.RCC_IDESUC, C.RCC_IDEASC, C.RCC_NROASI, C.RCC_FECHAX, '
          'C.RCC_CODSUC, C.RCC_NOMSUC, C.RCC_CNSUCU, C.RCC_IDECLI, C.RCC_CODCLI, C.RCC_NOMCLI, C.RCC_CNCLIE, '
          'C.RCC_COMNRO, C.RCC_IDETIM, C.RCC_NUMTIM, C.RCC_TIMINI, C.RCC_TIMFIN, '
          'C.RCC_IDEVEN, C.RCC_FECVEN, C.RCC_NRODOC, '
          'C.RCC_SINIVA, C.RCC_IVATRA, C.RCC_PORIVA, C.RCC_RETIVA, C.RCC_PORREN, C.RCC_RETREN, CAST(C.RCC_COMENT AS VARCHAR(500)) AS RCC_COMENT, '
          'CL.CLI_CODTDI, CL.CLI_NROIDE, '
          'V.VTC_EXENTA, V.VTC_GRAV10, V.VTC_GRAV05, V.VTC_IVA010, V.VTC_IVA005 '
        'FROM V_CONTA_ABM_RETCLI C '
          'LEFT JOIN V_CONTA_ABM_CLIENTES CL ON CL.CLI_SERVID = C.RCC_SERVID AND CL.CLI_IDENTI = C.RCC_IDECLI '
          'LEFT JOIN V_CONTA_ABM_VENTAS V ON V.VTC_SERVID = C.RCC_SERVID AND V.VTC_IDENTI = C.RCC_IDEVEN '
        'WHERE C.RCC_SERVID = ${Config.servidorNro} ORDER BY C.RCC_ANOEJE DESC, C.RCC_FECHAX DESC, C.RCC_IDENTI DESC',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT D.RCD_IDECAB, D.RCD_NUMCUE, D.RCD_NUMSUB, D.RCD_NOMCUE, D.RCD_DEBEXX, D.RCD_HABERX, CAST(D.RCD_COMENT AS VARCHAR(500)) AS RCD_COMENT '
        'FROM V_CONTA_RETCLIDET D WHERE D.RCD_SERVID = ${Config.servidorNro} ORDER BY D.RCD_IDECAB, D.RCD_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['rcd_idecab']), () => <Map<String, dynamic>>[]).add(_retencionClienteDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _retencionClienteDesdeFila(o, mapDetalles[_toInt(o['rcc_identi'])] ?? <Map<String, dynamic>>[])).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_RETCLI (con el cliente y la venta enlazada resueltos) al JSON de la retención + la lista 'detalles'. 'ventaId' es el identificador de la
  /// factura (RCC_IDEVEN = VTC_IDENTI) y los cinco importes de la factura son los de esa venta (no son columnas de RETCLICAB).
  Map<String, dynamic> _retencionClienteDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles) {
    final double dExentas   = _toDouble(o['vtc_exenta']);
    final double dGravadas  = _toDouble(o['vtc_grav10']) + _toDouble(o['vtc_grav05']);
    final double dIva       = _toDouble(o['vtc_iva010']) + _toDouble(o['vtc_iva005']);
    final double dRetIva    = _toDouble(o['rcc_retiva']);
    final double dRetRenta  = _toDouble(o['rcc_retren']);
    return <String, dynamic>{
      'servidor'                 : o['rcc_servid'],
      'identificador'            : o['rcc_identi'],
      'ejercicio'                : o['rcc_anoeje'],
      'sucursalCodigo'           : (o['rcc_codsuc'] ?? '').toString().trim(),
      'sucursalNombre'           : (o['rcc_nomsuc'] ?? '').toString(),
      'sucursalEtiqueta'         : (o['rcc_cnsucu'] ?? '').toString(),
      'numeroAsiento'            : _toInt(o['rcc_nroasi']),
      'fecha'                    : _fechaFirebirdADdMmAaaa(o['rcc_fechax']),
      'clienteCodigo'            : (o['rcc_codcli'] ?? '').toString().trim(),
      'clienteNombre'            : (o['rcc_nomcli'] ?? '').toString(),
      'clienteEtiqueta'          : (o['rcc_cnclie'] ?? '').toString(),
      'tipoIdentificacion'       : _tipoIdentificacionTercero((o['cli_codtdi'] ?? '').toString()),
      'identificacion'           : (o['cli_nroide'] ?? '').toString().trim(),
      'comprobanteRetencion'     : (o['rcc_comnro'] ?? '').toString().trim(),
      'timbradoNumero'           : (o['rcc_numtim'] ?? '').toString().trim(),
      'vigenteDesde'             : _fechaFirebirdADdMmAaaa(o['rcc_timini']),
      'vigenteHasta'             : _fechaFirebirdADdMmAaaa(o['rcc_timfin']),
      'factura'                  : (o['rcc_nrodoc'] ?? '').toString().trim(),
      'ventaId'                  : _toInt(o['rcc_ideven']),
      'fechaFactura'             : _fechaFirebirdADdMmAaaa(o['rcc_fecven']),
      'exentas'                  : dExentas,
      'gravadas'                 : dGravadas,
      'iva'                      : dIva,
      'total'                    : dExentas + dGravadas + dIva,
      'valorTransaccionSinIva'   : _toDouble(o['rcc_siniva']),
      'ivaIncluido'              : _toDouble(o['rcc_ivatra']),
      'retencionIvaPorcentaje'   : _toInt(o['rcc_poriva']),
      'importeRetenidoIva'       : dRetIva,
      'retencionRentaPorcentaje' : _toInt(o['rcc_porren']),
      'importeRetenidoRenta'     : dRetRenta,
      'importeTotalRetencion'    : dRetIva + dRetRenta,
      'comentarios'              : (o['rcc_coment'] ?? '').toString().trim(),
      'detalles'                 : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_RETCLIDET (con el número, la subcuenta y el nombre de la cuenta resueltos) al JSON del detalle de la retención.
  Map<String, dynamic> _retencionClienteDetalleDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'numeroCuenta'    : (o['rcd_numcue'] ?? '').toString().trim(),
    'numeroSubcuenta' : (o['rcd_numsub'] ?? '').toString().trim(),
    'nombreCuenta'    : (o['rcd_nomcue'] ?? '').toString(),
    'debe'            : _toDouble(o['rcd_debexx']),
    'haber'           : _toDouble(o['rcd_haberx']),
    'concepto'        : (o['rcd_coment'] ?? '').toString().trim(),
  };

  /// POST /api/conta/retenciones-clientes. Body: { identificador, ejercicio, sucursal (SUC_IDENTI), fecha (dd/mm/aaaa), cliente (CLI_IDENTI), comprobanteRetencion,
  /// timbrado (TIM_IDENTI de TIMBRADOS_PROV), factura (VTC_IDENTI de VENTASCAB), valorTransaccionSinIva, ivaIncluido, retencionIvaPorcentaje, importeRetenidoIva,
  /// retencionRentaPorcentaje, importeRetenidoRenta, importeTotalRetencion, comentarios, detalles: [ { cuenta (CUE_IDENTI), debe, haber, concepto } ] }.
  /// Los registros de las tablas relacionadas viajan SIEMPRE por su identificador (sucursal, cliente, timbrado, factura y cuenta de cada fila), nunca por un código ni por un
  /// número. Los importes de la factura (Fecha Factura, Exentas, Gravadas, I.V.A. y Total) no se guardan: salen de la venta enlazada (RCC_IDEVEN). El Valor de la transacción
  /// sin I.V.A. y el I.V.A. incluido sí se guardan (RCC_SINIVA y RCC_IVATRA): el front los copia de la venta (Exentas + Gravadas y el I.V.A.).
  /// Validaciones: ejercicio 2020..año actual; fecha real dentro del ejercicio; sucursal, cliente, timbrado y factura existentes (la factura, además, del cliente y del
  /// ejercicio de la retención); el timbrado activo y vigente en la Fecha de la retención (TIM_FECINI <= fecha <= TIM_FECFIN, sin TIM_FECFIN vale el 31/12/2099);
  /// Comprobante de Retención N° con la máscara 999-999-9999999 y los grupos en rango (el CHECK de la tabla exige sus 15 caracteres); porcentajes 0..100; importes >= 0 y la
  /// suma del I.V.A. retenido y de la renta retenida mayor que cero; comentarios hasta 500 y concepto hasta 100; al menos una fila de detalle, por fila un solo lado Debe o
  /// Haber mayor que cero y la cuenta asentable en el Plan del ejercicio y la sucursal; suma del Debe = suma del Haber = Importe total de la retención; no se repite cliente +
  /// timbrado + comprobante en otra retención.
  /// La retención graba su asiento contable en la misma llamada: primero se crea o se rehace el asiento (SP_CONTA_GRABAR_ASIENTOSCAB y SP_CONTA_GRABAR_ASIENTOSDET con las
  /// mismas filas del detalle de la retención: cuenta CUE_IDENTI, Debe, Haber y concepto; el comentario del asiento es el de la retención) y después la cabecera con
  /// SP_CONTA_GRABAR_RETCLICAB, a la que se le pasa el ASC_IDENTI del asiento en RCC_IDEASC (5º parámetro): la retención se enlaza con su asiento por identificador, nunca
  /// por el número. Los detalles de la retención van con SP_CONTA_GRABAR_RETCLIDET en el mismo script con SET BAIL ON. Al modificar se conserva el asiento enlazado (mismo
  /// ASC_IDENTI y mismo ASC_NUMERO); si el asiento enlazado ya no existe se crea uno nuevo. Devuelve { identificador, numeroAsiento }.
  Future<Response> _grabarRetencionCliente(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    final int iCliente = _toInt(oBody['cliente']);
    if (iCliente <= 0) return _error(400, 'Cliente es obligatorio');

    // Comprobante de Retención N°: máscara 999-999-9999999 (RETCLICAB exige sus 15 caracteres) y ningún grupo compuesto solamente por ceros.
    final String sComprobante = (oBody['comprobanteRetencion'] as String?)?.trim() ?? '';
    if (!RegExp(r'^\d{3}-\d{3}-\d{7}$').hasMatch(sComprobante)) {
      return _error(400, 'El Comprobante de Retención N° debe tener el formato 999-999-9999999');
    }
    if (sComprobante.split('-').any((String s) => RegExp(r'^0+$').hasMatch(s))) {
      return _error(400, 'El Comprobante de Retención N° tiene un grupo fuera de rango. Los valores válidos son 001-999, 001-999 y 0000001-9999999');
    }

    final int iTimbradoId = _toInt(oBody['timbrado']);
    if (iTimbradoId <= 0) return _error(400, 'Timbrado N° es obligatorio');

    final int iFacturaId = _toInt(oBody['factura']);
    if (iFacturaId <= 0) return _error(400, 'Factura N° es obligatoria');

    // Importes: el I.V.A. y la renta retenidos tienen que ser >= 0 y su suma mayor que cero (CHECK de RETCLICAB); los porcentajes son SMALLINT 0..100.
    final double dSinIva = _toDouble(oBody['valorTransaccionSinIva']);
    final double dIvaTra = _toDouble(oBody['ivaIncluido']);
    final double dRetIva = _toDouble(oBody['importeRetenidoIva']);
    final double dRetRen = _toDouble(oBody['importeRetenidoRenta']);
    final int iPorIva    = _toInt(oBody['retencionIvaPorcentaje']);
    final int iPorRen    = _toInt(oBody['retencionRentaPorcentaje']);
    for (final double dValor in <double>[dSinIva, dIvaTra, dRetIva, dRetRen]) {
      if (dValor < 0) return _error(400, 'Los importes no pueden ser negativos');
    }
    if (iPorIva < 0 || iPorIva > 100) return _error(400, 'El porcentaje de retención del I.V.A. debe estar entre 0 y 100');
    if (iPorRen < 0 || iPorRen > 100) return _error(400, 'El porcentaje de retención de renta debe estar entre 0 y 100');
    if (dRetIva + dRetRen <= 0) {
      return _error(400, 'Debe ingresar un importe mayor que cero en el Importe retenido del I.V.A. o en el Importe retenido de renta');
    }

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Detalle: los importes se manejan en diezmilésimas (NUMERIC(17,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)              return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0)   return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0)   return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 100)    return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 100 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      // Cada fila viaja con el identificador de su cuenta en el Plan (CUE_IDENTI), nunca con el número.
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    // La grilla del detalle ES el asiento de la retención: la suma del Debe, la del Haber y el Importe total de la retención tienen que ser el mismo número y mayores que cero.
    final int iTotalRetencion = ((dRetIva + dRetRen) * 10000).round();
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber || iTotalDebe != iTotalRetencion) {
      return _error(400, 'La suma del Debe y la suma del Haber deben ser iguales al Importe total de la retención y mayores que cero');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Sucursal por su identificador (SUC_IDENTI).
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'La sucursal no existe');

      // Cliente por su identificador (CLI_IDENTI).
      final List<Map<String, dynamic>> lstCli = await oDb.query(
        'SELECT 1 FROM CLIENTES WHERE CLI_SERVID = ${Config.servidorNro} AND CLI_IDENTI = $iCliente',
      );
      if (lstCli.isEmpty) return _error(400, 'El cliente no existe');

      // Timbrado (de proveedores) por su identificador (TIM_IDENTI): debe existir, estar activo, AFECTAR A RETENCIONES (TIM_AFERET = 'T'; TIM_AFERET es D_BOOLEAN y se lee
      // como 'T'/'F') y estar VIGENTE en la Fecha de la retención (TIM_FECINI <= fecha <= TIM_FECFIN; sin TIM_FECFIN la vigencia vale hasta el 31/12/2099). Sin TIM_FECINI no
      // se puede comprobar.
      final List<Map<String, dynamic>> lstTim = await oDb.query(
        'SELECT TIM_IDENTI, TRIM(TIM_NUMERO) AS TIM_NUMERO, TIM_FECINI, TIM_FECFIN, TIM_AFERET FROM TIMBRADOS_PROV '
        "WHERE TIM_SERVID = ${Config.servidorNro} AND TIM_IDENTI = $iTimbradoId AND TIM_ESTADO = 'A'",
      );
      if (lstTim.isEmpty) return _error(400, 'El Timbrado N° no existe');
      final String sNumeroTimbrado = (lstTim.first['tim_numero'] ?? '').toString().trim();
      if ((lstTim.first['tim_aferet'] ?? 'F').toString() != 'T') {
        return _error(400, 'El Timbrado N° $sNumeroTimbrado no afecta a las Retenciones');
      }
      final DateTime? fTimbradoIni = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecini']));
      final DateTime fTimbradoFin  = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecfin'])) ?? DateTime(2099, 12, 31);
      if (fTimbradoIni == null || fFecha.isBefore(fTimbradoIni) || fFecha.isAfter(fTimbradoFin)) {
        return _error(400, 'El Timbrado N° $sNumeroTimbrado no está vigente en la Fecha de la retención');
      }

      // Factura N°: la venta enlazada (VTC_IDENTI) tiene que existir, ser del cliente elegido y del ejercicio de la retención.
      final List<Map<String, dynamic>> lstVen = await oDb.query(
        'SELECT VTC_IDENTI, VTC_IDECLI, VTC_ANOEJE, TRIM(VTC_NRODOC) AS VTC_NRODOC FROM VENTASCAB '
        'WHERE VTC_SERVID = ${Config.servidorNro} AND VTC_IDENTI = $iFacturaId',
      );
      if (lstVen.isEmpty) return _error(400, 'La Factura N° no existe');
      if (_toInt(lstVen.first['vtc_idecli']) != iCliente) return _error(400, 'La Factura N° no es del cliente elegido');
      if (_toInt(lstVen.first['vtc_anoeje']) != iEjercicio) return _error(400, 'La Factura N° no es del ejercicio de la retención');

      // RETCLICAB tiene clave única de cliente + timbrado + número de comprobante (UQ_RETCLICAB): no se repite en otra retención.
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT RCC_IDENTI FROM RETCLICAB WHERE RCC_SERVID = ${Config.servidorNro} AND RCC_IDECLI = $iCliente AND RCC_IDETIM = $iTimbradoId '
        'AND TRIM(RCC_COMNRO) = ${FirebirdService.escape(sComprobante)} AND RCC_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una retención con ese cliente, timbrado y comprobante');

      // Cada cuenta del detalle debe ser asentable en el Plan del mismo servidor + ejercicio + sucursal: la cuenta viaja por su identificador (CUE_IDENTI), como en Asientos.
      final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
      final List<Map<String, dynamic>> lstPlan = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS '
        "WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal AND CUE_ASENTA = 'T' "
        'AND CUE_IDENTI IN (${setCuentas.join(', ')})',
      );
      final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
      for (int i = 0; i < listDetalles.length; i++) {
        if (!setCuentasPlan.contains(listDetalles[i]['cuenta'] as int)) {
          return _error(400, 'Fila ${i + 1}: la cuenta no existe o no es asentable en el Plan de este ejercicio y sucursal');
        }
      }

      // Al modificar: la retención debe existir y se conserva el asiento enlazado (RCC_IDEASC = ASC_IDENTI, nunca el número del asiento).
      int iAsientoId     = 0;
      int iNumeroAsiento = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT RCC_IDEASC FROM RETCLICAB WHERE RCC_SERVID = ${Config.servidorNro} AND RCC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'La retención no existe');
        final int iAsientoActual = _toInt(lstCab.first['rcc_ideasc']);
        if (iAsientoActual > 0) {
          final List<Map<String, dynamic>> lstAsi = await oDb.query(
            'SELECT ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iAsientoActual',
          );
          if (lstAsi.isNotEmpty) {
            iAsientoId     = _toInt(lstAsi.first['asc_identi']);
            iNumeroAsiento = _toInt(lstAsi.first['asc_numero']);
          }
        }
      }

      // El asiento de la retención (cabecera y filas) y la retención (cabecera y filas) se graban en UN solo script con SET BAIL ON y un EXECUTE BLOCK: todo corre en la
      // misma transacción, así que si cualquier paso falla (por ejemplo una cuenta repetida en el detalle) no queda nada grabado a medias. El asiento va primero porque
      // RETCLICAB.RCC_IDEASC guarda su ASC_IDENTI: al crear se pasa ASC_NUMERO = 0 y el trigger de ASIENTOSCAB asigna el número; al modificar se conservan ASC_IDENTI y
      // ASC_NUMERO y se rehacen las filas de los dos. Si el asiento enlazado ya no existe (iAsientoId = 0) se crea uno nuevo.
      final String sFechaSql  = _fechaCastSql('${iDia.toString().padLeft(2, '0')}/${iMes.toString().padLeft(2, '0')}/$iAno');
      final String sComentSql = FirebirdService.escape(sComentarios);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\nSET TERM ^ ;\n');
      oScript.write('EXECUTE BLOCK\nAS\n  DECLARE VARIABLE ID_ASIENTO INTEGER;\n  DECLARE VARIABLE ID_RETENCION INTEGER;\nBEGIN\n');
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
        '${Config.servidorNro}, $iAsientoId, $iEjercicio, $iSucursal, $sFechaSql, $iNumeroAsiento, $sComentSql) RETURNING_VALUES ID_ASIENTO;\n',
      );
      // Cabecera: SP_CONTA_GRABAR_RETCLICAB con sus 17 parámetros en el orden de las columnas de RETCLICAB. RCC_IDEASC (5º parámetro) es el ASC_IDENTI del asiento recién
      // grabado (:ID_ASIENTO); RCC_IDEVEN es la venta enlazada (VTC_IDENTI = la factura) y RCC_IDETIM el timbrado de proveedores (TIM_IDENTI).
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_RETCLICAB('
        '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, :ID_ASIENTO, $sFechaSql, '
        '$iCliente, ${FirebirdService.escape(sComprobante)}, $iTimbradoId, $iFacturaId, '
        '${dSinIva.toStringAsFixed(4)}, ${dIvaTra.toStringAsFixed(4)}, $iPorIva, ${dRetIva.toStringAsFixed(4)}, $iPorRen, ${dRetRen.toStringAsFixed(4)}, '
        '$sComentSql) RETURNING_VALUES ID_RETENCION;\n',
      );
      // Detalles del asiento y de la retención: se borran los previos de los dos y se insertan todas las filas nuevas (las del asiento son las mismas de la retención:
      // cuenta, Debe, Haber y concepto). SP_CONTA_GRABAR_ASIENTOSDET y SP_CONTA_GRABAR_RETCLIDET no devuelven valor.
      oScript.write('  DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = :ID_ASIENTO;\n');
      oScript.write('  DELETE FROM RETCLIDET WHERE RCD_SERVID = ${Config.servidorNro} AND RCD_IDECAB = :ID_RETENCION;\n');
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, :ID_ASIENTO, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_RETCLIDET(${Config.servidorNro}, 0, :ID_RETENCION, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      oScript.write('END^\nSET TERM ; ^\n');
      await oDb.execute(oScript.toString());

      // La retención recién grabada (por su identificador al modificar, o por cliente + timbrado + comprobante al crear) y el número de su asiento: el enlace es siempre
      // RETCLICAB.RCC_IDEASC = ASIENTOSCAB.ASC_IDENTI y el número sale de ASIENTOSCAB.ASC_NUMERO (lo mismo que expone V_CONTA_ABM_RETCLI.RCC_NROASI).
      final List<Map<String, dynamic>> lstGrabada = await oDb.query(
        'SELECT FIRST 1 R.RCC_IDENTI, A.ASC_NUMERO FROM RETCLICAB R '
        'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = R.RCC_SERVID AND A.ASC_IDENTI = R.RCC_IDEASC '
        'WHERE R.RCC_SERVID = ${Config.servidorNro} AND '
        '${(iIdentificador > 0) ? 'R.RCC_IDENTI = $iIdentificador' : 'R.RCC_IDECLI = $iCliente AND R.RCC_IDETIM = $iTimbradoId AND TRIM(R.RCC_COMNRO) = ${FirebirdService.escape(sComprobante)}'} '
        'ORDER BY R.RCC_IDENTI DESC',
      );
      if (lstGrabada.isEmpty) return _error(500, 'No se pudo recuperar la retención recién grabada');
      final int iIdRetencion = _toInt(lstGrabada.first['rcc_identi']);
      iNumeroAsiento = _toInt(lstGrabada.first['asc_numero']);
      return _json(<String, dynamic>{'identificador': iIdRetencion, 'numeroAsiento': iNumeroAsiento});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_RETCLIDET')) return _error(400, 'La misma cuenta no puede repetirse en dos filas del detalle');
      if (sMsg.contains('CHK_RETCLIDET')) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (sMsg.contains('UQ_RETCLICAB')) return _error(400, 'Ya existe una retención con ese cliente, timbrado y comprobante');
      if (sMsg.contains('CHK_RETCLICAB1')) return _error(400, 'Debe ingresar un importe mayor que cero en el Importe retenido del I.V.A. o en el Importe retenido de renta');
      if (sMsg.contains('CHK_RETCLICAB')) return _error(400, 'El Comprobante de Retención N° debe tener el formato 999-999-9999999');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal, el cliente, el timbrado, la factura o una cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/retenciones-clientes/<servid>/<identi>. Borra el asiento de la retención (ASIENTOSDET y ASIENTOSCAB, si RCC_IDEASC apunta a uno), los detalles
  /// (RETCLIDET) y la cabecera (RETCLICAB), todo en un solo script con SET BAIL ON. RETCLICAB.RCC_IDEASC no tiene FK: el asiento se borra a mano, igual que el de una
  /// compra o una venta.
  Future<Response> _borrarRetencionCliente(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // El asiento de la retención viaja por su identificador (RCC_IDEASC = ASC_IDENTI).
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT RCC_IDEASC FROM RETCLICAB WHERE RCC_SERVID = $iServidor AND RCC_IDENTI = $iIdenti',
      );
      final int iAsientoId = (lstCab.isEmpty) ? 0 : _toInt(lstCab.first['rcc_ideasc']);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iAsientoId > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iAsientoId;\n');
        oScript.write('DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iAsientoId;\n');
      }
      oScript.write('DELETE FROM RETCLIDET WHERE RCD_SERVID = $iServidor AND RCD_IDECAB = $iIdenti;\n');
      oScript.write('DELETE FROM RETCLICAB WHERE RCC_SERVID = $iServidor AND RCC_IDENTI = $iIdenti');
      await oDb.execute(oScript.toString());
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La retención está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── RETENCIONES A PROVEEDORES (Cabecera + Detalle) ────────────────────

  /// GET /api/conta/retenciones-proveedores. Lista las retenciones a proveedores (V_CONTA_ABM_RETPRO) con la sucursal, el proveedor, su tipo de identificación e
  /// identificación, el timbrado propio con su vigencia, la factura (la compra de RPC_IDECOM: número y fecha) y los cinco importes de la factura derivados de la compra
  /// enlazada: Fecha Factura (CMC_FECHAX), Exentas (CMC_EXENTA), Gravadas (CMC_GRAV10 + CMC_GRAV05), I.V.A. (CMC_IVA010 + CMC_IVA005) y Total (exentas + gravadas + I.V.A.);
  /// más la lista 'detalles' (V_CONTA_RETPRODET). La retención no guarda los importes de la factura: son siempre los de la compra.
  Future<Response> _listarRetencionesProveedores(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT C.RPC_SERVID, C.RPC_IDENTI, C.RPC_ANOEJE, C.RPC_IDESUC, C.RPC_IDEASC, C.RPC_NROASI, C.RPC_FECHAX, '
          'C.RPC_CODSUC, C.RPC_NOMSUC, C.RPC_CNSUCU, C.RPC_IDEPRO, C.RPC_CODPRO, C.RPC_NOMPRO, C.RPC_CNPROV, '
          'C.RPC_COMNRO, C.RPC_IDETIM, C.RPC_NUMTIM, C.RPC_TIMINI, C.RPC_TIMFIN, '
          'C.RPC_IDECOM, C.RPC_FECCOM, C.RPC_NRODOC, '
          'C.RPC_SINIVA, C.RPC_IVATRA, C.RPC_PORIVA, C.RPC_RETIVA, C.RPC_PORREN, C.RPC_RETREN, CAST(C.RPC_COMENT AS VARCHAR(500)) AS RPC_COMENT, '
          'P.PRO_CODTDI, P.PRO_NROIDE, '
          'K.CMC_EXENTA, K.CMC_GRAV10, K.CMC_GRAV05, K.CMC_IVA010, K.CMC_IVA005 '
        'FROM V_CONTA_ABM_RETPRO C '
          'LEFT JOIN V_CONTA_ABM_PROVEEDORES P ON P.PRO_SERVID = C.RPC_SERVID AND P.PRO_IDENTI = C.RPC_IDEPRO '
          'LEFT JOIN V_CONTA_ABM_COMPRAS K ON K.CMC_SERVID = C.RPC_SERVID AND K.CMC_IDENTI = C.RPC_IDECOM '
        'WHERE C.RPC_SERVID = ${Config.servidorNro} ORDER BY C.RPC_ANOEJE DESC, C.RPC_FECHAX DESC, C.RPC_IDENTI DESC',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT D.RPD_IDECAB, D.RPD_NUMCUE, D.RPD_NUMSUB, D.RPD_NOMCUE, D.RPD_DEBEXX, D.RPD_HABERX, CAST(D.RPD_COMENT AS VARCHAR(500)) AS RPD_COMENT '
        'FROM V_CONTA_RETPRODET D WHERE D.RPD_SERVID = ${Config.servidorNro} ORDER BY D.RPD_IDECAB, D.RPD_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['rpd_idecab']), () => <Map<String, dynamic>>[]).add(_retencionProveedorDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _retencionProveedorDesdeFila(o, mapDetalles[_toInt(o['rpc_identi'])] ?? <Map<String, dynamic>>[])).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_RETPRO (con el proveedor y la compra enlazada resueltos) al JSON de la retención + la lista 'detalles'. 'compraId' es el identificador de la
  /// factura (RPC_IDECOM = CMC_IDENTI) y los cinco importes de la factura son los de esa compra (no son columnas de RETPROCAB).
  Map<String, dynamic> _retencionProveedorDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles) {
    final double dExentas  = _toDouble(o['cmc_exenta']);
    final double dGravadas = _toDouble(o['cmc_grav10']) + _toDouble(o['cmc_grav05']);
    final double dIva      = _toDouble(o['cmc_iva010']) + _toDouble(o['cmc_iva005']);
    final double dRetIva   = _toDouble(o['rpc_retiva']);
    final double dRetRenta = _toDouble(o['rpc_retren']);
    return <String, dynamic>{
      'servidor'                 : o['rpc_servid'],
      'identificador'            : o['rpc_identi'],
      'ejercicio'                : o['rpc_anoeje'],
      'sucursalCodigo'           : (o['rpc_codsuc'] ?? '').toString().trim(),
      'sucursalNombre'           : (o['rpc_nomsuc'] ?? '').toString(),
      'sucursalEtiqueta'         : (o['rpc_cnsucu'] ?? '').toString(),
      'numeroAsiento'            : _toInt(o['rpc_nroasi']),
      'fecha'                    : _fechaFirebirdADdMmAaaa(o['rpc_fechax']),
      'proveedorCodigo'          : (o['rpc_codpro'] ?? '').toString().trim(),
      'proveedorNombre'          : (o['rpc_nompro'] ?? '').toString(),
      'proveedorEtiqueta'        : (o['rpc_cnprov'] ?? '').toString(),
      'tipoIdentificacion'       : _tipoIdentificacionTercero((o['pro_codtdi'] ?? '').toString()),
      'identificacion'           : (o['pro_nroide'] ?? '').toString().trim(),
      'comprobanteRetencion'     : (o['rpc_comnro'] ?? '').toString().trim(),
      'timbradoNumero'           : (o['rpc_numtim'] ?? '').toString().trim(),
      'vigenteDesde'             : _fechaFirebirdADdMmAaaa(o['rpc_timini']),
      'vigenteHasta'             : _fechaFirebirdADdMmAaaa(o['rpc_timfin']),
      'factura'                  : (o['rpc_nrodoc'] ?? '').toString().trim(),
      'compraId'                 : _toInt(o['rpc_idecom']),
      'fechaFactura'             : _fechaFirebirdADdMmAaaa(o['rpc_feccom']),
      'exentas'                  : dExentas,
      'gravadas'                 : dGravadas,
      'iva'                      : dIva,
      'total'                    : dExentas + dGravadas + dIva,
      'valorTransaccionSinIva'   : _toDouble(o['rpc_siniva']),
      'ivaIncluido'              : _toDouble(o['rpc_ivatra']),
      'retencionIvaPorcentaje'   : _toInt(o['rpc_poriva']),
      'importeRetenidoIva'       : dRetIva,
      'retencionRentaPorcentaje' : _toInt(o['rpc_porren']),
      'importeRetenidoRenta'     : dRetRenta,
      'importeTotalRetencion'    : dRetIva + dRetRenta,
      'comentarios'              : (o['rpc_coment'] ?? '').toString().trim(),
      'detalles'                 : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_RETPRODET (con el número, la subcuenta y el nombre de la cuenta resueltos) al JSON del detalle de la retención.
  Map<String, dynamic> _retencionProveedorDetalleDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'numeroCuenta'    : (o['rpd_numcue'] ?? '').toString().trim(),
    'numeroSubcuenta' : (o['rpd_numsub'] ?? '').toString().trim(),
    'nombreCuenta'    : (o['rpd_nomcue'] ?? '').toString(),
    'debe'            : _toDouble(o['rpd_debexx']),
    'haber'           : _toDouble(o['rpd_haberx']),
    'concepto'        : (o['rpd_coment'] ?? '').toString().trim(),
  };

  /// POST /api/conta/retenciones-proveedores. Body: { identificador, ejercicio, sucursal (SUC_IDENTI), fecha (dd/mm/aaaa), proveedor (PRO_IDENTI), comprobanteRetencion,
  /// timbrado (TIM_IDENTI de TIMBRADOS_PROP), factura (CMC_IDENTI de COMPRASCAB), valorTransaccionSinIva, ivaIncluido, retencionIvaPorcentaje, importeRetenidoIva,
  /// retencionRentaPorcentaje, importeRetenidoRenta, importeTotalRetencion, comentarios, detalles: [ { cuenta (CUE_IDENTI), debe, haber, concepto } ] }.
  /// Los registros de las tablas relacionadas viajan SIEMPRE por su identificador (sucursal, proveedor, timbrado, factura y cuenta de cada fila), nunca por un código ni por un
  /// número. Los importes de la factura (Fecha Factura, Exentas, Gravadas, I.V.A. y Total) no se guardan: salen de la compra enlazada (RPC_IDECOM). El Valor de la transacción
  /// sin I.V.A. y el I.V.A. incluido sí se guardan (RPC_SINIVA y RPC_IVATRA): el front los copia de la compra (Exentas + Gravadas y el I.V.A.).
  /// Validaciones: ejercicio 2020..año actual; fecha real dentro del ejercicio; sucursal, proveedor, timbrado propio y factura existentes (la factura, además, del proveedor y
  /// del ejercicio de la retención y sin estar enlazada a otra retención); el timbrado activo, que afecte a retenciones (TIM_AFERET = 'T') y vigente en la Fecha de la retención
  /// (TIM_FECINI <= fecha <= TIM_FECFIN, sin TIM_FECFIN vale el 31/12/2099); Comprobante de Retención N° con la máscara 999-999-9999999 y los grupos en rango (el CHECK de la
  /// tabla exige sus 15 caracteres); porcentajes 0..100; importes >= 0 y la suma del I.V.A. retenido y de la renta retenida mayor que cero; comentarios hasta 500 y concepto
  /// hasta 100; al menos una fila de detalle, por fila un solo lado Debe o Haber mayor que cero y la cuenta asentable en el Plan del ejercicio y la sucursal; suma del Debe =
  /// suma del Haber = Importe total de la retención; no se repite proveedor + timbrado + comprobante en otra retención.
  /// La retención graba su asiento contable en la misma llamada: primero se crea o se rehace el asiento (SP_CONTA_GRABAR_ASIENTOSCAB y SP_CONTA_GRABAR_ASIENTOSDET con las
  /// mismas filas del detalle de la retención: cuenta CUE_IDENTI, Debe, Haber y concepto; el comentario del asiento es el de la retención) y después la cabecera con
  /// SP_CONTA_GRABAR_RETPROCAB, a la que se le pasa el ASC_IDENTI del asiento en RPC_IDEASC (5º parámetro): la retención se enlaza con su asiento por identificador, nunca
  /// por el número. Los detalles de la retención van con SP_CONTA_GRABAR_RETPRODET en el mismo script con SET BAIL ON. Al modificar se conserva el asiento enlazado (mismo
  /// ASC_IDENTI y mismo ASC_NUMERO); si el asiento enlazado ya no existe se crea uno nuevo. Devuelve { identificador, numeroAsiento }.
  Future<Response> _grabarRetencionProveedor(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    final int iProveedor = _toInt(oBody['proveedor']);
    if (iProveedor <= 0) return _error(400, 'Proveedor es obligatorio');

    // Comprobante de Retención N°: máscara 999-999-9999999 (RETPROCAB exige sus 15 caracteres) y ningún grupo compuesto solamente por ceros.
    final String sComprobante = (oBody['comprobanteRetencion'] as String?)?.trim() ?? '';
    if (!RegExp(r'^\d{3}-\d{3}-\d{7}$').hasMatch(sComprobante)) {
      return _error(400, 'El Comprobante de Retención N° debe tener el formato 999-999-9999999');
    }
    if (sComprobante.split('-').any((String s) => RegExp(r'^0+$').hasMatch(s))) {
      return _error(400, 'El Comprobante de Retención N° tiene un grupo fuera de rango. Los valores válidos son 001-999, 001-999 y 0000001-9999999');
    }

    final int iTimbradoId = _toInt(oBody['timbrado']);
    if (iTimbradoId <= 0) return _error(400, 'Timbrado N° es obligatorio');

    final int iFacturaId = _toInt(oBody['factura']);
    if (iFacturaId <= 0) return _error(400, 'Factura N° es obligatoria');

    // Importes: el I.V.A. y la renta retenidos tienen que ser >= 0 y su suma mayor que cero (CHECK de RETPROCAB); los porcentajes son SMALLINT 0..100.
    final double dSinIva = _toDouble(oBody['valorTransaccionSinIva']);
    final double dIvaTra = _toDouble(oBody['ivaIncluido']);
    final double dRetIva = _toDouble(oBody['importeRetenidoIva']);
    final double dRetRen = _toDouble(oBody['importeRetenidoRenta']);
    final int iPorIva    = _toInt(oBody['retencionIvaPorcentaje']);
    final int iPorRen    = _toInt(oBody['retencionRentaPorcentaje']);
    for (final double dValor in <double>[dSinIva, dIvaTra, dRetIva, dRetRen]) {
      if (dValor < 0) return _error(400, 'Los importes no pueden ser negativos');
    }
    if (iPorIva < 0 || iPorIva > 100) return _error(400, 'El porcentaje de retención del I.V.A. debe estar entre 0 y 100');
    if (iPorRen < 0 || iPorRen > 100) return _error(400, 'El porcentaje de retención de renta debe estar entre 0 y 100');
    if (dRetIva + dRetRen <= 0) {
      return _error(400, 'Debe ingresar un importe mayor que cero en el Importe retenido del I.V.A. o en el Importe retenido de renta');
    }

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Detalle: los importes se manejan en diezmilésimas (NUMERIC(17,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)              return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0)   return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0)   return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 100)    return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 100 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      // Cada fila viaja con el identificador de su cuenta en el Plan (CUE_IDENTI), nunca con el número.
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    // La grilla del detalle ES el asiento de la retención: la suma del Debe, la del Haber y el Importe total de la retención tienen que ser el mismo número y mayores que cero.
    final int iTotalRetencion = ((dRetIva + dRetRen) * 10000).round();
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber || iTotalDebe != iTotalRetencion) {
      return _error(400, 'La suma del Debe y la suma del Haber deben ser iguales al Importe total de la retención y mayores que cero');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Sucursal por su identificador (SUC_IDENTI).
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'La sucursal no existe');

      // Proveedor por su identificador (PRO_IDENTI).
      final List<Map<String, dynamic>> lstPro = await oDb.query(
        'SELECT 1 FROM PROVEEDORES WHERE PRO_SERVID = ${Config.servidorNro} AND PRO_IDENTI = $iProveedor',
      );
      if (lstPro.isEmpty) return _error(400, 'El proveedor no existe');

      // Timbrado PROPIO por su identificador (TIM_IDENTI): debe existir, estar activo, AFECTAR A RETENCIONES (TIM_AFERET = 'T'; TIM_AFERET es D_BOOLEAN y se lee como
      // 'T'/'F') y estar VIGENTE en la Fecha de la retención (TIM_FECINI <= fecha <= TIM_FECFIN; sin TIM_FECFIN la vigencia vale hasta el 31/12/2099). Sin TIM_FECINI no se
      // puede comprobar.
      final List<Map<String, dynamic>> lstTim = await oDb.query(
        'SELECT TIM_IDENTI, TRIM(TIM_NUMERO) AS TIM_NUMERO, TIM_FECINI, TIM_FECFIN, TIM_AFERET FROM TIMBRADOS_PROP '
        "WHERE TIM_SERVID = ${Config.servidorNro} AND TIM_IDENTI = $iTimbradoId AND TIM_ESTADO = 'A'",
      );
      if (lstTim.isEmpty) return _error(400, 'El Timbrado N° no existe');
      final String sNumeroTimbrado = (lstTim.first['tim_numero'] ?? '').toString().trim();
      if ((lstTim.first['tim_aferet'] ?? 'F').toString() != 'T') {
        return _error(400, 'El Timbrado N° $sNumeroTimbrado no afecta a las Retenciones');
      }
      final DateTime? fTimbradoIni = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecini']));
      final DateTime fTimbradoFin  = _fechaDdMmAaaaADateTime(_fechaFirebirdADdMmAaaa(lstTim.first['tim_fecfin'])) ?? DateTime(2099, 12, 31);
      if (fTimbradoIni == null || fFecha.isBefore(fTimbradoIni) || fFecha.isAfter(fTimbradoFin)) {
        return _error(400, 'El Timbrado N° $sNumeroTimbrado no está vigente en la Fecha de la retención');
      }

      // Factura N°: la compra enlazada (CMC_IDENTI) tiene que existir, ser del proveedor elegido y del ejercicio de la retención.
      final List<Map<String, dynamic>> lstCom = await oDb.query(
        'SELECT CMC_IDENTI, CMC_IDEPRO, CMC_ANOEJE, TRIM(CMC_NRODOC) AS CMC_NRODOC FROM COMPRASCAB '
        'WHERE CMC_SERVID = ${Config.servidorNro} AND CMC_IDENTI = $iFacturaId',
      );
      if (lstCom.isEmpty) return _error(400, 'La Factura N° no existe');
      if (_toInt(lstCom.first['cmc_idepro']) != iProveedor) return _error(400, 'La Factura N° no es del proveedor elegido');
      if (_toInt(lstCom.first['cmc_anoeje']) != iEjercicio) return _error(400, 'La Factura N° no es del ejercicio de la retención');

      // RETPROCAB tiene clave única de proveedor + timbrado + número de comprobante (UQ_RETPROCAB): no se repite en otra retención.
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT RPC_IDENTI FROM RETPROCAB WHERE RPC_SERVID = ${Config.servidorNro} AND RPC_IDEPRO = $iProveedor AND RPC_IDETIM = $iTimbradoId '
        'AND TRIM(RPC_COMNRO) = ${FirebirdService.escape(sComprobante)} AND RPC_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una retención con ese proveedor, timbrado y comprobante');

      // La compra es la factura de UNA sola retención (RPC_IDECOM = CMC_IDENTI): una factura ya enlazada a otra retención no se repite.
      final List<Map<String, dynamic>> lstFacturaUsada = await oDb.query(
        'SELECT RPC_IDENTI FROM RETPROCAB WHERE RPC_SERVID = ${Config.servidorNro} AND RPC_IDECOM = $iFacturaId AND RPC_IDENTI <> $iIdentificador',
      );
      if (lstFacturaUsada.isNotEmpty) return _error(400, 'La Factura N° ya está enlazada a otra retención');

      // Cada cuenta del detalle debe ser asentable en el Plan del mismo servidor + ejercicio + sucursal: la cuenta viaja por su identificador (CUE_IDENTI), como en Asientos.
      final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
      final List<Map<String, dynamic>> lstPlan = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS '
        "WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal AND CUE_ASENTA = 'T' "
        'AND CUE_IDENTI IN (${setCuentas.join(', ')})',
      );
      final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
      for (int i = 0; i < listDetalles.length; i++) {
        if (!setCuentasPlan.contains(listDetalles[i]['cuenta'] as int)) {
          return _error(400, 'Fila ${i + 1}: la cuenta no existe o no es asentable en el Plan de este ejercicio y sucursal');
        }
      }

      // Al modificar: la retención debe existir y se conserva el asiento enlazado (RPC_IDEASC = ASC_IDENTI, nunca el número del asiento).
      int iAsientoId     = 0;
      int iNumeroAsiento = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT RPC_IDEASC FROM RETPROCAB WHERE RPC_SERVID = ${Config.servidorNro} AND RPC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'La retención no existe');
        final int iAsientoActual = _toInt(lstCab.first['rpc_ideasc']);
        if (iAsientoActual > 0) {
          final List<Map<String, dynamic>> lstAsi = await oDb.query(
            'SELECT ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iAsientoActual',
          );
          if (lstAsi.isNotEmpty) {
            iAsientoId     = _toInt(lstAsi.first['asc_identi']);
            iNumeroAsiento = _toInt(lstAsi.first['asc_numero']);
          }
        }
      }

      // El asiento de la retención (cabecera y filas) y la retención (cabecera y filas) se graban en UN solo script con SET BAIL ON y un EXECUTE BLOCK: todo corre en la
      // misma transacción, así que si cualquier paso falla (por ejemplo una cuenta repetida en el detalle) no queda nada grabado a medias. El asiento va primero porque
      // RETPROCAB.RPC_IDEASC guarda su ASC_IDENTI: al crear se pasa ASC_NUMERO = 0 y el trigger de ASIENTOSCAB asigna el número; al modificar se conservan ASC_IDENTI y
      // ASC_NUMERO y se rehacen las filas de los dos. Si el asiento enlazado ya no existe (iAsientoId = 0) se crea uno nuevo.
      final String sFechaSql  = _fechaCastSql('${iDia.toString().padLeft(2, '0')}/${iMes.toString().padLeft(2, '0')}/$iAno');
      final String sComentSql = FirebirdService.escape(sComentarios);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\nSET TERM ^ ;\n');
      oScript.write('EXECUTE BLOCK\nAS\n  DECLARE VARIABLE ID_ASIENTO INTEGER;\n  DECLARE VARIABLE ID_RETENCION INTEGER;\nBEGIN\n');
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
        '${Config.servidorNro}, $iAsientoId, $iEjercicio, $iSucursal, $sFechaSql, $iNumeroAsiento, $sComentSql) RETURNING_VALUES ID_ASIENTO;\n',
      );
      // Cabecera: SP_CONTA_GRABAR_RETPROCAB con sus 17 parámetros en el orden de las columnas de RETPROCAB. RPC_IDEASC (5º parámetro) es el ASC_IDENTI del asiento recién
      // grabado (:ID_ASIENTO); RPC_IDECOM es la compra enlazada (CMC_IDENTI = la factura), RPC_IDETIM el timbrado propio (TIM_IDENTI) y RPC_IDEPRO el proveedor.
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_RETPROCAB('
        '${Config.servidorNro}, $iIdentificador, $iEjercicio, $iSucursal, :ID_ASIENTO, $sFechaSql, '
        '$iProveedor, ${FirebirdService.escape(sComprobante)}, $iTimbradoId, $iFacturaId, '
        '${dSinIva.toStringAsFixed(4)}, ${dIvaTra.toStringAsFixed(4)}, $iPorIva, ${dRetIva.toStringAsFixed(4)}, $iPorRen, ${dRetRen.toStringAsFixed(4)}, '
        '$sComentSql) RETURNING_VALUES ID_RETENCION;\n',
      );
      // Detalles del asiento y de la retención: se borran los previos de los dos y se insertan todas las filas nuevas (las del asiento son las mismas de la retención:
      // cuenta, Debe, Haber y concepto). SP_CONTA_GRABAR_ASIENTOSDET y SP_CONTA_GRABAR_RETPRODET no devuelven valor.
      oScript.write('  DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = :ID_ASIENTO;\n');
      oScript.write('  DELETE FROM RETPRODET WHERE RPD_SERVID = ${Config.servidorNro} AND RPD_IDECAB = :ID_RETENCION;\n');
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, :ID_ASIENTO, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_RETPRODET(${Config.servidorNro}, 0, :ID_RETENCION, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      oScript.write('END^\nSET TERM ; ^\n');
      await oDb.execute(oScript.toString());

      // La retención recién grabada (por su identificador al modificar, o por proveedor + timbrado + comprobante al crear) y el número de su asiento: el enlace es siempre
      // RETPROCAB.RPC_IDEASC = ASIENTOSCAB.ASC_IDENTI y el número sale de ASIENTOSCAB.ASC_NUMERO (lo mismo que expone V_CONTA_ABM_RETPRO.RPC_NROASI).
      final List<Map<String, dynamic>> lstGrabada = await oDb.query(
        'SELECT FIRST 1 R.RPC_IDENTI, A.ASC_NUMERO FROM RETPROCAB R '
        'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = R.RPC_SERVID AND A.ASC_IDENTI = R.RPC_IDEASC '
        'WHERE R.RPC_SERVID = ${Config.servidorNro} AND '
        '${(iIdentificador > 0) ? 'R.RPC_IDENTI = $iIdentificador' : 'R.RPC_IDEPRO = $iProveedor AND R.RPC_IDETIM = $iTimbradoId AND TRIM(R.RPC_COMNRO) = ${FirebirdService.escape(sComprobante)}'} '
        'ORDER BY R.RPC_IDENTI DESC',
      );
      if (lstGrabada.isEmpty) return _error(500, 'No se pudo recuperar la retención recién grabada');
      final int iIdRetencion = _toInt(lstGrabada.first['rpc_identi']);
      iNumeroAsiento = _toInt(lstGrabada.first['asc_numero']);
      return _json(<String, dynamic>{'identificador': iIdRetencion, 'numeroAsiento': iNumeroAsiento});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_RETPRODET')) return _error(400, 'La misma cuenta no puede repetirse en dos filas del detalle');
      if (sMsg.contains('CHK_RETPRODET')) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (sMsg.contains('UQ_RETPROCAB')) return _error(400, 'Ya existe una retención con ese proveedor, timbrado y comprobante');
      if (sMsg.contains('CHK_RETPROCAB2')) return _error(400, 'Debe ingresar un importe mayor que cero en el Importe retenido del I.V.A. o en el Importe retenido de renta');
      if (sMsg.contains('CHK_RETPROCAB')) return _error(400, 'El Comprobante de Retención N° debe tener el formato 999-999-9999999');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal, el proveedor, el timbrado, la factura o una cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/retenciones-proveedores/<servid>/<identi>. Borra el asiento de la retención (ASIENTOSDET y ASIENTOSCAB, si RPC_IDEASC apunta a uno), los detalles
  /// (RETPRODET) y la cabecera (RETPROCAB), todo en un solo script con SET BAIL ON. RETPROCAB.RPC_IDEASC no tiene FK: el asiento se borra a mano, igual que el de una
  /// compra, una venta o una retención a clientes.
  Future<Response> _borrarRetencionProveedor(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // El asiento de la retención viaja por su identificador (RPC_IDEASC = ASC_IDENTI).
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT RPC_IDEASC FROM RETPROCAB WHERE RPC_SERVID = $iServidor AND RPC_IDENTI = $iIdenti',
      );
      final int iAsientoId = (lstCab.isEmpty) ? 0 : _toInt(lstCab.first['rpc_ideasc']);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iAsientoId > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iAsientoId;\n');
        oScript.write('DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iAsientoId;\n');
      }
      oScript.write('DELETE FROM RETPRODET WHERE RPD_SERVID = $iServidor AND RPD_IDECAB = $iIdenti;\n');
      oScript.write('DELETE FROM RETPROCAB WHERE RPC_SERVID = $iServidor AND RPC_IDENTI = $iIdenti');
      await oDb.execute(oScript.toString());
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La retención está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

  // ── COBRANZAS (Cabecera + Detalle) ────────────────────────────────────

  /// GET /api/conta/cobranzas. Lista las cobranzas (V_CONTA_ABM_COBRANZAS) con la sucursal, la factura cobrada (CBC_IDEFAC → V_CONTA_ABM_VENTAS: número, fecha, ejercicio y
  /// cliente), el cliente de esa venta con su tipo de identificación e identificación (V_CONTA_ABM_CLIENTES: CLI_CODTDI y CLI_NROIDE), el número del asiento (CBC_NROASI) y
  /// la lista 'detalles' (V_CONTA_COBRANZASDET). El ejercicio es el de la COBRANZA (ASIENTOSCAB.ASC_ANOEJE a través de CBC_IDEASC, con el de la venta enlazada como respaldo si
  /// la cobranza no tiene asiento) y el cliente NO es columna de COBRANZASCAB: sale siempre de la venta enlazada. La factura cobrada puede ser de cualquier ejercicio.
  Future<Response> _listarCobranzas(Request req) async {
    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT C.CBC_SERVID, C.CBC_IDENTI, C.CBC_IDESUC, C.CBC_CODSUC, C.CBC_NOMSUC, C.CBC_CNSUCU, '
          'C.CBC_IDEASC, C.CBC_NROASI, C.CBC_IDEFAC, C.CBC_FECFAC, C.CBC_NROFAC, C.CBC_CODCLI, C.CBC_NOMCLI, C.CBC_CNCLIE, '
          'C.CBC_FECHAX, C.CBC_RECIBO, C.CBC_MONTOX, CAST(C.CBC_COMENT AS VARCHAR(500)) AS CBC_COMENT, '
          'COALESCE(A.ASC_ANOEJE, V.VTC_ANOEJE) AS CBC_ANOCOB, CL.CLI_CODTDI, CL.CLI_NROIDE '
        'FROM V_CONTA_ABM_COBRANZAS C '
          'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = C.CBC_SERVID AND A.ASC_IDENTI = C.CBC_IDEASC '
          'LEFT JOIN V_CONTA_ABM_VENTAS V ON V.VTC_SERVID = C.CBC_SERVID AND V.VTC_IDENTI = C.CBC_IDEFAC '
          'LEFT JOIN V_CONTA_ABM_CLIENTES CL ON CL.CLI_SERVID = C.CBC_SERVID AND CL.CLI_IDENTI = V.VTC_IDECLI '
        'WHERE C.CBC_SERVID = ${Config.servidorNro} ORDER BY COALESCE(A.ASC_ANOEJE, V.VTC_ANOEJE) DESC, C.CBC_FECHAX DESC, C.CBC_IDENTI DESC',
      );
      final List<Map<String, dynamic>> lstDet = await oDb.query(
        'SELECT D.COB_IDECAB, D.COB_NUMCUE, D.COB_NUMSUB, D.COB_NOMCUE, D.COB_DEBEXX, D.COB_HABERX, CAST(D.COB_COMENT AS VARCHAR(500)) AS COB_COMENT '
        'FROM V_CONTA_COBRANZASDET D WHERE D.COB_SERVID = ${Config.servidorNro} ORDER BY D.COB_IDECAB, D.COB_IDENTI',
      );
      final Map<int, List<Map<String, dynamic>>> mapDetalles = <int, List<Map<String, dynamic>>>{};
      for (final Map<String, dynamic> oDet in lstDet) {
        mapDetalles.putIfAbsent(_toInt(oDet['cob_idecab']), () => <Map<String, dynamic>>[]).add(_cobranzaDetalleDesdeFila(oDet));
      }
      return _json(lstCab.map((Map<String, dynamic> o) => _cobranzaDesdeFila(o, mapDetalles[_toInt(o['cbc_identi'])] ?? <Map<String, dynamic>>[])).toList());
    } on FirebirdException catch (oError) {
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// Mapea la fila de V_CONTA_ABM_COBRANZAS (con el cliente de la venta y su tipo de identificación resueltos) al JSON de la cobranza + la lista 'detalles'. 'ventaId' es el
  /// identificador de la factura cobrada (CBC_IDEFAC = VTC_IDENTI) y el cliente sale de esa venta; el 'ejercicio' es el de la COBRANZA (CBC_ANOCOB = ASIENTOSCAB.ASC_ANOEJE,
  /// con el VTC_ANOEJE de la venta como respaldo), porque la factura cobrada puede ser de un ejercicio anterior.
  Map<String, dynamic> _cobranzaDesdeFila(Map<String, dynamic> o, List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'servidor'           : o['cbc_servid'],
      'identificador'      : o['cbc_identi'],
      'ejercicio'          : o['cbc_anocob'],
      'sucursalCodigo'     : (o['cbc_codsuc'] ?? '').toString().trim(),
      'sucursalNombre'     : (o['cbc_nomsuc'] ?? '').toString(),
      'sucursalEtiqueta'   : (o['cbc_cnsucu'] ?? '').toString(),
      'numeroAsiento'      : _toInt(o['cbc_nroasi']),
      'fecha'              : _fechaFirebirdADdMmAaaa(o['cbc_fechax']),
      'recibo'             : (o['cbc_recibo'] ?? '').toString().trim(),
      'monto'              : _toDouble(o['cbc_montox']),
      'clienteCodigo'      : (o['cbc_codcli'] ?? '').toString().trim(),
      'clienteNombre'      : (o['cbc_nomcli'] ?? '').toString(),
      'clienteEtiqueta'    : (o['cbc_cnclie'] ?? '').toString(),
      'tipoIdentificacion' : _tipoIdentificacionTercero((o['cli_codtdi'] ?? '').toString()),
      'identificacion'     : (o['cli_nroide'] ?? '').toString().trim(),
      'factura'            : (o['cbc_nrofac'] ?? '').toString().trim(),
      'ventaId'            : _toInt(o['cbc_idefac']),
      'fechaFactura'       : _fechaFirebirdADdMmAaaa(o['cbc_fecfac']),
      'comentarios'        : (o['cbc_coment'] ?? '').toString().trim(),
      'detalles'           : listDetalles,
    };
  }

  /// Mapea la fila de V_CONTA_COBRANZASDET (con el número, la subcuenta y el nombre de la cuenta resueltos) al JSON del detalle de la cobranza.
  Map<String, dynamic> _cobranzaDetalleDesdeFila(Map<String, dynamic> o) => <String, dynamic>{
    'numeroCuenta'    : (o['cob_numcue'] ?? '').toString().trim(),
    'numeroSubcuenta' : (o['cob_numsub'] ?? '').toString().trim(),
    'nombreCuenta'    : (o['cob_nomcue'] ?? '').toString(),
    'debe'            : _toDouble(o['cob_debexx']),
    'haber'           : _toDouble(o['cob_haberx']),
    'concepto'        : (o['cob_coment'] ?? '').toString().trim(),
  };

  /// POST /api/conta/cobranzas. Body: { identificador, ejercicio, sucursal (SUC_IDENTI), fecha (dd/mm/aaaa), cliente (CLI_IDENTI), recibo, factura (VTC_IDENTI), monto,
  /// comentarios, detalles: [ { cuenta (CUE_IDENTI), debe, haber, concepto } ] }.
  /// Los registros de las tablas relacionadas viajan SIEMPRE por su identificador (sucursal, cliente, factura y cuenta de cada fila), nunca por un código ni por un número.
  /// Validaciones: ejercicio 2020..año actual (es el ejercicio de la COBRANZA: el de su asiento y el de las cuentas del detalle); fecha real dentro del ejercicio; sucursal y
  /// cliente existentes; la factura es una venta del cliente (de cualquier ejercicio: la factura puede ser de un ejercicio anterior, pero su Fecha no puede ser posterior a la
  /// Fecha de la cobranza); Recibo N° no vacío (CHK_COBRANZASCAB), de hasta 15 caracteres y único en la sucursal (UQ_COBRANZASCAB); Monto cobrado mayor que cero
  /// (CHK_COBRANZASCAB1);
  /// comentarios hasta 500 y concepto hasta 100; al menos una fila de detalle, por fila un solo lado Debe o Haber mayor que cero y la cuenta asentable en el Plan del
  /// ejercicio y la sucursal; suma del Debe = suma del Haber = Monto cobrado.
  /// La cobranza graba su asiento contable en la misma llamada: primero se crea o se rehace el asiento (SP_CONTA_GRABAR_ASIENTOSCAB y SP_CONTA_GRABAR_ASIENTOSDET con las
  /// mismas filas del detalle de la cobranza: cuenta CUE_IDENTI, Debe, Haber y concepto; el comentario del asiento es el de la cobranza) y después la cabecera con
  /// SP_CONTA_GRABAR_COBRANZASCAB, a la que se le pasa el ASC_IDENTI del asiento en CBC_IDEASC (4º parámetro): la cobranza se enlaza con su asiento por identificador,
  /// nunca por el número. Los detalles van con SP_CONTA_GRABAR_COBRANZASDET en el mismo script con SET BAIL ON. Al modificar se conserva el asiento enlazado (mismo
  /// ASC_IDENTI y mismo ASC_NUMERO); si el asiento enlazado ya no existe se crea uno nuevo. Devuelve { identificador, numeroAsiento }.
  Future<Response> _grabarCobranza(Request req) async {

    final Map<String, dynamic> oBody;
    try { oBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>; }
    catch (_) { return _error(400, 'JSON inválido'); }

    final int iIdentificador = _toInt(oBody['identificador']);
    final int iEjercicio     = _toInt(oBody['ejercicio']);
    if (iIdentificador < 0) return _error(400, 'Identificador inválido');
    if (iEjercicio < 2020 || iEjercicio > DateTime.now().year) return _error(400, 'Ejercicio inválido');

    final int iSucursal = _toInt(oBody['sucursal']);
    if (iSucursal <= 0) return _error(400, 'Sucursal es obligatoria');

    // Fecha en formato dd/mm/aaaa y sin desbordes (DateTime.parse normaliza los días fuera de rango).
    final RegExpMatch? oMatchFecha = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch((oBody['fecha'] as String?)?.trim() ?? '');
    if (oMatchFecha == null) return _error(400, 'Fecha inválida (dd/mm/aaaa)');
    final int iDia = int.parse(oMatchFecha.group(1)!);
    final int iMes = int.parse(oMatchFecha.group(2)!);
    final int iAno = int.parse(oMatchFecha.group(3)!);
    final DateTime? fFecha = DateTime.tryParse('${iAno.toString().padLeft(4, '0')}-${iMes.toString().padLeft(2, '0')}-${iDia.toString().padLeft(2, '0')}');
    if (fFecha == null || fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return _error(400, 'Fecha inválida (dd/mm/aaaa)');

    // La fecha debe estar dentro del ejercicio: desde el 01/01 del ejercicio hasta hoy (ejercicio actual) o hasta el 31/12 del ejercicio (ejercicio anterior).
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year) ? DateTime.now() : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return _error(400, 'La fecha debe estar dentro del ejercicio $iEjercicio (entre el 01/01/$iEjercicio y el 31/12/$iEjercicio, o la fecha de hoy si es el ejercicio actual)');
    }

    final int iCliente = _toInt(oBody['cliente']);
    if (iCliente <= 0) return _error(400, 'Cliente es obligatorio');

    // Recibo N°: texto libre de hasta 15 caracteres (D_NOMBRE_015), no vacío (CHK_COBRANZASCAB) y único por sucursal (UQ_COBRANZASCAB).
    final String sRecibo = (oBody['recibo'] as String?)?.trim() ?? '';
    if (sRecibo.isEmpty) return _error(400, 'El Recibo N° es obligatorio');
    if (sRecibo.length > 15) return _error(400, 'El Recibo N° no puede tener más de 15 caracteres');

    final int iFacturaId = _toInt(oBody['factura']);
    if (iFacturaId <= 0) return _error(400, 'Factura N° es obligatoria');

    // Monto cobrado: COBRANZASCAB exige CBC_MONTOX > 0 (CHK_COBRANZASCAB1).
    final double dMonto = _toDouble(oBody['monto']);
    if (dMonto <= 0) return _error(400, 'El Monto cobrado debe ser mayor que cero');

    final String sComentarios = ((oBody['comentarios'] ?? oBody['comentario']) as String?)?.trim() ?? '';
    if (sComentarios.length > 500) return _error(400, 'Comentarios demasiado largos (máximo 500 caracteres)');

    final List<dynamic> listFilas = (oBody['detalles'] is List) ? (oBody['detalles'] as List<dynamic>) : <dynamic>[];
    if (listFilas.isEmpty) return _error(400, 'Debes ingresar al menos una fila de detalle');

    // Detalle: los importes se manejan en diezmilésimas (NUMERIC(17,4)) para comparar las sumas sin ruido de punto flotante.
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iTotalDebe  = 0;
    int iTotalHaber = 0;
    for (final dynamic oFila in listFilas) {
      if (oFila is! Map) return _error(400, 'Detalle inválido');
      final int iCuenta      = _toInt(oFila['cuenta']);
      final int iDebe        = (_toDouble(oFila['debe'])  * 10000).round();
      final int iHaber       = (_toDouble(oFila['haber']) * 10000).round();
      final String sConcepto = (oFila['concepto'] as String?)?.trim() ?? '';
      if (iCuenta <= 0)              return _error(400, 'Cada fila de detalle debe tener una cuenta');
      if (iDebe < 0 || iHaber < 0)   return _error(400, 'Los importes no pueden ser negativos');
      if (iDebe > 0 && iHaber > 0)   return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (iDebe == 0 && iHaber == 0) return _error(400, 'Cada fila de detalle debe tener un importe mayor que cero en el Debe o en el Haber');
      if (sConcepto.length > 100)    return _error(400, 'El concepto de una fila del detalle es demasiado largo (máximo 100 caracteres)');
      iTotalDebe  += iDebe;
      iTotalHaber += iHaber;
      // Cada fila viaja con el identificador de su cuenta en el Plan (CUE_IDENTI), nunca con el número.
      listDetalles.add(<String, dynamic>{'cuenta': iCuenta, 'debe': iDebe, 'haber': iHaber, 'concepto': sConcepto});
    }
    // La grilla del detalle ES el asiento de la cobranza: la suma del Debe, la del Haber y el Monto cobrado tienen que ser el mismo número y mayores que cero.
    final int iTotalMonto = (dMonto * 10000).round();
    if (iTotalDebe <= 0 || iTotalDebe != iTotalHaber || iTotalDebe != iTotalMonto) {
      return _error(400, 'La suma del Debe y la suma del Haber deben ser iguales al Monto cobrado y mayores que cero');
    }

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // Sucursal por su identificador (SUC_IDENTI).
      final List<Map<String, dynamic>> lstSuc = await oDb.query(
        'SELECT 1 FROM SUCURSALES WHERE SUC_SERVID = ${Config.servidorNro} AND SUC_IDENTI = $iSucursal',
      );
      if (lstSuc.isEmpty) return _error(400, 'La sucursal no existe');

      // Cliente por su identificador (CLI_IDENTI).
      final List<Map<String, dynamic>> lstCli = await oDb.query(
        'SELECT 1 FROM CLIENTES WHERE CLI_SERVID = ${Config.servidorNro} AND CLI_IDENTI = $iCliente',
      );
      if (lstCli.isEmpty) return _error(400, 'El cliente no existe');

      // Factura N°: la venta enlazada (VTC_IDENTI) tiene que existir, ser del cliente elegido y no ser posterior a la Fecha de la cobranza. La factura puede ser de cualquier
      // ejercicio (el ejercicio del body es el de la cobranza, no el de la venta): solo se compara la Fecha.
      final List<Map<String, dynamic>> lstVen = await oDb.query(
        'SELECT VTC_IDENTI, VTC_IDECLI, VTC_ANOEJE, VTC_FECHAX FROM VENTASCAB WHERE VTC_SERVID = ${Config.servidorNro} AND VTC_IDENTI = $iFacturaId',
      );
      if (lstVen.isEmpty) return _error(400, 'La Factura N° no existe');
      if (_toInt(lstVen.first['vtc_idecli']) != iCliente) return _error(400, 'La Factura N° no es del cliente elegido');
      final String sFechaFactura = _fechaFirebirdADdMmAaaa(lstVen.first['vtc_fechax']);
      final DateTime? fFechaFactura = _fechaDdMmAaaaADateTime(sFechaFactura);
      if (fFechaFactura != null && fFecha.isBefore(fFechaFactura)) {
        return _error(400, 'La Fecha de la cobranza no puede ser anterior a la Fecha de la Factura N° ($sFechaFactura)');
      }

      // COBRANZASCAB tiene clave única de sucursal + recibo (UQ_COBRANZASCAB): no se repite en otra cobranza.
      final List<Map<String, dynamic>> lstDup = await oDb.query(
        'SELECT CBC_IDENTI FROM COBRANZASCAB WHERE CBC_SERVID = ${Config.servidorNro} AND CBC_IDESUC = $iSucursal '
        'AND TRIM(CBC_RECIBO) = ${FirebirdService.escape(sRecibo)} AND CBC_IDENTI <> $iIdentificador',
      );
      if (lstDup.isNotEmpty) return _error(400, 'Ya existe una cobranza con ese Recibo N° en esta sucursal');

      // Cada cuenta del detalle debe ser asentable en el Plan del mismo servidor + ejercicio + sucursal: la cuenta viaja por su identificador (CUE_IDENTI), como en Asientos.
      final Set<int> setCuentas = listDetalles.map((Map<String, dynamic> o) => o['cuenta'] as int).toSet();
      final List<Map<String, dynamic>> lstPlan = await oDb.query(
        'SELECT CUE_IDENTI FROM CUENTAS '
        "WHERE CUE_SERVID = ${Config.servidorNro} AND CUE_ANOEJE = $iEjercicio AND CUE_IDESUC = $iSucursal AND CUE_ASENTA = 'T' "
        'AND CUE_IDENTI IN (${setCuentas.join(', ')})',
      );
      final Set<int> setCuentasPlan = lstPlan.map((Map<String, dynamic> o) => _toInt(o['cue_identi'])).toSet();
      for (int i = 0; i < listDetalles.length; i++) {
        if (!setCuentasPlan.contains(listDetalles[i]['cuenta'] as int)) {
          return _error(400, 'Fila ${i + 1}: la cuenta no existe o no es asentable en el Plan de este ejercicio y sucursal');
        }
      }

      // Al modificar: la cobranza debe existir y se conserva el asiento enlazado (CBC_IDEASC = ASC_IDENTI, nunca el número del asiento).
      int iAsientoId     = 0;
      int iNumeroAsiento = 0;
      if (iIdentificador > 0) {
        final List<Map<String, dynamic>> lstCab = await oDb.query(
          'SELECT CBC_IDEASC FROM COBRANZASCAB WHERE CBC_SERVID = ${Config.servidorNro} AND CBC_IDENTI = $iIdentificador',
        );
        if (lstCab.isEmpty) return _error(400, 'La cobranza no existe');
        final int iAsientoActual = _toInt(lstCab.first['cbc_ideasc']);
        if (iAsientoActual > 0) {
          final List<Map<String, dynamic>> lstAsi = await oDb.query(
            'SELECT ASC_IDENTI, ASC_NUMERO FROM ASIENTOSCAB WHERE ASC_SERVID = ${Config.servidorNro} AND ASC_IDENTI = $iAsientoActual',
          );
          if (lstAsi.isNotEmpty) {
            iAsientoId     = _toInt(lstAsi.first['asc_identi']);
            iNumeroAsiento = _toInt(lstAsi.first['asc_numero']);
          }
        }
      }

      // El asiento de la cobranza (cabecera y filas) y la cobranza (cabecera y filas) se graban en UN solo script con SET BAIL ON y un EXECUTE BLOCK: todo corre en la
      // misma transacción, así que si cualquier paso falla (por ejemplo una cuenta repetida en el detalle) no queda nada grabado a medias. El asiento va primero porque
      // COBRANZASCAB.CBC_IDEASC guarda su ASC_IDENTI: al crear se pasa ASC_NUMERO = 0 y el trigger de ASIENTOSCAB asigna el número; al modificar se conservan ASC_IDENTI y
      // ASC_NUMERO y se rehacen las filas de los dos. Si el asiento enlazado ya no existe (iAsientoId = 0) se crea uno nuevo.
      final String sFechaSql  = _fechaCastSql('${iDia.toString().padLeft(2, '0')}/${iMes.toString().padLeft(2, '0')}/$iAno');
      final String sComentSql = FirebirdService.escape(sComentarios);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\nSET TERM ^ ;\n');
      oScript.write('EXECUTE BLOCK\nAS\n  DECLARE VARIABLE ID_ASIENTO INTEGER;\n  DECLARE VARIABLE ID_COBRANZA INTEGER;\nBEGIN\n');
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSCAB('
        '${Config.servidorNro}, $iAsientoId, $iEjercicio, $iSucursal, $sFechaSql, $iNumeroAsiento, $sComentSql) RETURNING_VALUES ID_ASIENTO;\n',
      );
      // Cabecera: SP_CONTA_GRABAR_COBRANZASCAB con sus 9 parámetros en el orden de las columnas de COBRANZASCAB. CBC_IDEASC (4º parámetro) es el ASC_IDENTI del asiento
      // recién grabado (:ID_ASIENTO) y CBC_IDEFAC es la factura cobrada (VTC_IDENTI).
      oScript.write(
        '  EXECUTE PROCEDURE SP_CONTA_GRABAR_COBRANZASCAB('
        '${Config.servidorNro}, $iIdentificador, $iSucursal, :ID_ASIENTO, $iFacturaId, $sFechaSql, '
        '${FirebirdService.escape(sRecibo)}, ${dMonto.toStringAsFixed(4)}, $sComentSql) RETURNING_VALUES ID_COBRANZA;\n',
      );
      // Detalles del asiento y de la cobranza: se borran los previos de los dos y se insertan todas las filas nuevas (las del asiento son las mismas de la cobranza:
      // cuenta, Debe, Haber y concepto). SP_CONTA_GRABAR_ASIENTOSDET y SP_CONTA_GRABAR_COBRANZASDET no devuelven valor.
      oScript.write('  DELETE FROM ASIENTOSDET WHERE ASI_SERVID = ${Config.servidorNro} AND ASI_IDECAB = :ID_ASIENTO;\n');
      oScript.write('  DELETE FROM COBRANZASDET WHERE COB_SERVID = ${Config.servidorNro} AND COB_IDECAB = :ID_COBRANZA;\n');
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_ASIENTOSDET(${Config.servidorNro}, 0, :ID_ASIENTO, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      for (final Map<String, dynamic> oDet in listDetalles) {
        final String sDebe  = ((oDet['debe']  as int) / 10000).toStringAsFixed(4);
        final String sHaber = ((oDet['haber'] as int) / 10000).toStringAsFixed(4);
        oScript.write(
          '  EXECUTE PROCEDURE SP_CONTA_GRABAR_COBRANZASDET(${Config.servidorNro}, 0, :ID_COBRANZA, ${oDet['cuenta']}, $sDebe, $sHaber, '
          '${FirebirdService.escape(oDet['concepto'] as String)});\n',
        );
      }
      oScript.write('END^\nSET TERM ; ^\n');
      await oDb.execute(oScript.toString());

      // La cobranza recién grabada (por su identificador al modificar, o por sucursal + recibo al crear) y el número de su asiento: el enlace es siempre
      // COBRANZASCAB.CBC_IDEASC = ASIENTOSCAB.ASC_IDENTI y el número sale de ASIENTOSCAB.ASC_NUMERO (lo mismo que expone V_CONTA_ABM_COBRANZAS.CBC_NROASI).
      final List<Map<String, dynamic>> lstGrabada = await oDb.query(
        'SELECT FIRST 1 C.CBC_IDENTI, A.ASC_NUMERO FROM COBRANZASCAB C '
        'LEFT JOIN ASIENTOSCAB A ON A.ASC_SERVID = C.CBC_SERVID AND A.ASC_IDENTI = C.CBC_IDEASC '
        'WHERE C.CBC_SERVID = ${Config.servidorNro} AND '
        '${(iIdentificador > 0) ? 'C.CBC_IDENTI = $iIdentificador' : 'C.CBC_IDESUC = $iSucursal AND TRIM(C.CBC_RECIBO) = ${FirebirdService.escape(sRecibo)}'} '
        'ORDER BY C.CBC_IDENTI DESC',
      );
      if (lstGrabada.isEmpty) return _error(500, 'No se pudo recuperar la cobranza recién grabada');
      final int iIdCobranza = _toInt(lstGrabada.first['cbc_identi']);
      iNumeroAsiento = _toInt(lstGrabada.first['asc_numero']);
      return _json(<String, dynamic>{'identificador': iIdCobranza, 'numeroAsiento': iNumeroAsiento});
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('UQ_COBRANZASDET')) return _error(400, 'La misma cuenta no puede repetirse en dos filas del detalle');
      if (sMsg.contains('CHK_COBRANZASDET')) return _error(400, 'Cada fila de detalle debe tener importe solo en el Debe o solo en el Haber');
      if (sMsg.contains('UQ_COBRANZASCAB')) return _error(400, 'Ya existe una cobranza con ese Recibo N° en esta sucursal');
      if (sMsg.contains('CHK_COBRANZASCAB1')) return _error(400, 'El Monto cobrado debe ser mayor que cero');
      if (sMsg.contains('CHK_COBRANZASCAB')) return _error(400, 'El Recibo N° es obligatorio');
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La sucursal, la factura o una cuenta del detalle no existe');
      return _error(500, 'Error de BD: $oError');
    }
  }

  /// DELETE /api/conta/cobranzas/<servid>/<identi>. Borra el asiento de la cobranza (ASIENTOSDET y ASIENTOSCAB, si CBC_IDEASC apunta a uno), los detalles (COBRANZASDET)
  /// y la cabecera (COBRANZASCAB), todo en un solo script con SET BAIL ON. COBRANZASCAB.CBC_IDEASC no tiene FK: el asiento se borra a mano, igual que el de una compra,
  /// una venta o una retención.
  Future<Response> _borrarCobranza(Request req, String servid, String identi) async {
    final int iServidor = int.tryParse(servid) ?? 0;
    final int iIdenti   = int.tryParse(identi) ?? 0;
    if (iServidor != Config.servidorNro) return _error(400, 'Servidor inválido');
    if (iIdenti <= 0)                    return _error(400, 'Identificador inválido');

    final FirebirdService oDb = FirebirdService(databasePath: req.context['bdPath'] as String, user: Config.fbUser, password: Config.fbPassword, isqlPath: Config.isqlPath);
    try {
      // El asiento de la cobranza viaja por su identificador (CBC_IDEASC = ASC_IDENTI).
      final List<Map<String, dynamic>> lstCab = await oDb.query(
        'SELECT CBC_IDEASC FROM COBRANZASCAB WHERE CBC_SERVID = $iServidor AND CBC_IDENTI = $iIdenti',
      );
      final int iAsientoId = (lstCab.isEmpty) ? 0 : _toInt(lstCab.first['cbc_ideasc']);
      final StringBuffer oScript = StringBuffer('SET BAIL ON;\n');
      if (iAsientoId > 0) {
        oScript.write('DELETE FROM ASIENTOSDET WHERE ASI_SERVID = $iServidor AND ASI_IDECAB = $iAsientoId;\n');
        oScript.write('DELETE FROM ASIENTOSCAB WHERE ASC_SERVID = $iServidor AND ASC_IDENTI = $iAsientoId;\n');
      }
      oScript.write('DELETE FROM COBRANZASDET WHERE COB_SERVID = $iServidor AND COB_IDECAB = $iIdenti;\n');
      oScript.write('DELETE FROM COBRANZASCAB WHERE CBC_SERVID = $iServidor AND CBC_IDENTI = $iIdenti');
      await oDb.execute(oScript.toString());
      return _json(null);
    } on FirebirdException catch (oError) {
      final String sMsg = oError.message;
      if (sMsg.contains('FOREIGN KEY')) return _error(400, 'La cobranza está en uso y no se puede eliminar');
      return _error(500, 'Error de BD: $oError');
    }
  }

}