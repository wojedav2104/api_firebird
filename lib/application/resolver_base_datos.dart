import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/jwt_service.dart';

/// Middleware que valida el header X-BaseDatos contra PERMISOS_BD. Debe ir DESPUÉS de autenticarJwt (necesita req.context['claims']). Solo actúa sobre las rutas que empiezan con un prefijo de lstRutasConBD.
///
/// Inyecta en context: 'bdPath', 'bdNivel' (1=lectura+escritura, 2=solo lectura), 'bdNombre'.
/// Errores: 400 (header faltante o inválido), 403 (sin permiso / nivel 2 en escritura), 500 (fallo BD).
Middleware resolverBaseDatos({required List<String> lstRutasConBD}) {
  return (Handler innerHandler) {
    return (Request req) async {

      final bool bAplica = lstRutasConBD.any((String s) =>
          req.url.path == s || req.url.path.startsWith('$s/'));
      if (!bAplica) return innerHandler(req);

      final JwtClaims? oClaims = req.context['claims'] as JwtClaims?;
      if (oClaims == null) return _error(401, 'No autenticado');

      final String sBaseDatos = (req.headers['x-basedatos'] ?? '').trim();
      if (sBaseDatos.isEmpty) return _error(400, 'Falta el header X-BaseDatos');
      if (!RegExp(r'^[a-zA-Z0-9_\-]+\.fdb$').hasMatch(sBaseDatos)) {
        return _error(400, 'Nombre de Base de Datos inválido');
      }

      final FirebirdService oDbSeg = FirebirdService(
        databasePath: TenantResolver.prefijoLocal(
          TenantResolver.rutaSeguridad(oClaims.tenant)),
        user     : Config.fbUser,
        password : Config.fbPassword,
        isqlPath : Config.isqlPath,
      );

      final List<Map<String, dynamic>> lstPerm;
      try {
        lstPerm = await oDbSeg.query(
          'SELECT PBD_NIVELX, PBD_CONECT FROM PERMISOS_BD '
          'WHERE PBD_SERVID = ${Config.servidorNro} '
          'AND PBD_IDEUSU = ${oClaims.userId} '
          'AND PBD_IDEBDD = ('
            'SELECT BDD_IDENTI FROM BASES_DATOS '
            'WHERE BDD_SERVID = ${Config.servidorNro} '
            'AND UPPER(BDD_NOMBRE) = UPPER(${FirebirdService.escape(sBaseDatos)})'
          ')',
        );
      } on FirebirdException {
        return _error(500, 'Error de BD al validar permisos');
      }

      if (lstPerm.isEmpty) return _error(403, 'Sin permiso para esta base de datos');
      final int iNivel     = (lstPerm.first['pbd_nivelx'] as num).toInt();
      final String sConect = (lstPerm.first['pbd_conect'] as String?) ?? 'F';
      if (sConect != 'T') return _error(403, 'Acceso deshabilitado a esta base de datos');
      if (iNivel != 1 && iNivel != 2) return _error(403, 'Nivel de acceso inválido');
      if (iNivel == 2 && req.method != 'GET') return _error(403, 'Solo lectura en esta base de datos');

      return innerHandler(req.change(context: <String, Object>{
        ...req.context,
        'bdPath'  : '127.0.0.1:${Config.tenantsRoot}/${oClaims.tenant}/$sBaseDatos',
        'bdNivel' : iNivel,
        'bdNombre': sBaseDatos,
      }));
    };
  };
}

Response _error(int s, String m) => Response(s,
    body    : jsonEncode(<String, dynamic>{'error': m}),
    headers : <String, String>{'Content-Type': 'application/json; charset=utf-8'});

