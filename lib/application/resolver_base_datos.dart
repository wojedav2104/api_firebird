import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/jwt_service.dart';


/// Middleware que valida el header X-BaseDatos contra PERMISOS_BD.
/// Debe ir DESPUÉS de autenticarJwt (necesita req.context['claims']).
///
/// Solo se aplica a las rutas cuyo prefijo esté en lstRutasConBD
/// (ej: ['api/conta']); las demás pasan sin tocar.
///
/// Inyecta en el context:
///   - 'bdPath'   : '127.0.0.1:$TENANTS_ROOT/$tenant/$baseDatos'
///   - 'bdNivel'  : 1 (lectura+escritura) | 2 (solo lectura)
///   - 'bdNombre' : el nombre tal cual vino (ej: 'comedor.fdb')
///
/// Respuestas de error:
///   - 400 si falta X-BaseDatos o el nombre no cumple el regex
///   - 401 si no hay claims (no debería: autenticarJwt ya filtró)
///   - 403 si no hay fila en PERMISOS_BD, o PBD_CONECT='F', o nivel 2
///         con método distinto de GET
///   - 500 si falla Firebird al consultar PERMISOS_BD
Middleware resolverBaseDatos({required List<String> lstRutasConBD}) {
  return (Handler innerHandler) {
    return (Request req) async {

      // ¿La ruta requiere BD? (exacto o prefijo de carpeta)
      final bool bEsRutaConBD = lstRutasConBD.any(
        (String sPrefijo) =>
            req.url.path == sPrefijo ||
            req.url.path.startsWith('$sPrefijo/'),
      );
      if (!bEsRutaConBD) return innerHandler(req);

      final JwtClaims? oClaims = req.context['claims'] as JwtClaims?;
      if (oClaims == null) {
        return Response(401,
            body: jsonEncode(<String, dynamic>{'error': 'No autenticado'}),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      // 1. Header X-BaseDatos obligatorio
      final String sBaseDatos = (req.headers['x-basedatos'] ?? '').trim();
      if (sBaseDatos.isEmpty) {
        return Response(400,
            body: jsonEncode(<String, dynamic>{'error': 'Falta el header X-BaseDatos'}),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      // 2. Validar nombre (anti path traversal)
      if (!RegExp(r'^[a-zA-Z0-9_\-]+\.fdb$').hasMatch(sBaseDatos)) {
        return Response(400,
            body: jsonEncode(<String, dynamic>{'error': 'Nombre de Base de Datos inválido'}),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      // 3. Consultar PERMISOS_BD en el seguridad.fdb del tenant
      final FirebirdService oDbSeg = FirebirdService(
        databasePath: TenantResolver.prefijoLocal(
          TenantResolver.rutaSeguridad(oClaims.tenant),
        ),
        user: Config.fbUser,
        password: Config.fbPassword,
        isqlPath: Config.isqlPath,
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
        return Response(500,
            body: jsonEncode(<String, dynamic>{'error': 'Error de BD al validar permisos'}),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      if (lstPerm.isEmpty) {
        return Response(403,
            body: jsonEncode(<String, dynamic>{
              'error': 'Sin permiso para acceder a esta base de datos',
            }),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      final int iNivel = (lstPerm.first['pbd_nivelx'] as num).toInt();
      final String sConect = (lstPerm.first['pbd_conect'] as String?) ?? 'F';

      if (sConect != 'T') {
        return Response(403,
            body: jsonEncode(<String, dynamic>{
              'error': 'Acceso deshabilitado a esta base de datos',
            }),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }
      if (iNivel < 1 || iNivel > 2) {
        return Response(403,
            body: jsonEncode(<String, dynamic>{'error': 'Nivel de acceso inválido'}),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }
      if (iNivel == 2 && req.method != 'GET') {
        return Response(403,
            body: jsonEncode(<String, dynamic>{
              'error': 'Solo lectura en esta base de datos',
            }),
            headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'});
      }

      // 4. Inyectar contexto y seguir
      final String sBdPath = '127.0.0.1:${Config.tenantsRoot}/${oClaims.tenant}/$sBaseDatos';
      return innerHandler(req.change(context: <String, Object>{
        ...req.context,
        'bdPath'  : sBdPath,
        'bdNivel' : iNivel,
        'bdNombre': sBaseDatos,
      }));
    };
  };
}