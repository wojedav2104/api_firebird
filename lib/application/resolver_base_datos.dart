import 'dart:convert';

import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/db/sincronizador_esquema.dart';
import 'package:api_server/infrastructure/jwt_service.dart';
import 'package:shelf/shelf.dart';


Middleware resolverBaseDatos({
  required List<String> lstRutasConBD,
  required SincronizadorEsquema sincronizador,
}) {
  return (Handler innerHandler) {
    return (Request req) async {
      final bool bAplica = lstRutasConBD.any(
        (String s) => req.url.path == s || req.url.path.startsWith('$s/'),
      );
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
          TenantResolver.rutaSeguridad(oClaims.tenant),
        ),
        user    : Config.fbUser,
        password: Config.fbPassword,
        isqlPath: Config.isqlPath,
      );

      final List <Map<String, dynamic>> lstPerm;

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
      final int iNivel = (lstPerm.first['pbd_nivelx'] as num).toInt();
      final String sConect = (lstPerm.first['pbd_conect'] as String?) ?? 'F';
      if (sConect != 'T') return _error(403, 'Acceso deshabilitado a esta base de datos');
      if (iNivel != 1 && iNivel != 2) return _error(403, 'Nivel de acceso inválido');
      if (iNivel == 2 && req.method != 'GET') {
        return _error(403, 'Solo lectura en esta base de datos');
      }

      final String sRutaSinPrefijo =
          TenantResolver.rutaContable(oClaims.tenant, sBaseDatos);
      final String sBdPath = TenantResolver.prefijoLocal(sRutaSinPrefijo);

      try {
        // El migrador está deshabilitado por flag en sincronizador_esquema.dart
        // (§125): si Config.migradorActivo es false (default), sincronizar()
        // retorna sin hacer nada. Cuando se reimplemente como CLI separado,
        // este bloque queda intacto.
        await sincronizador.sincronizar(
          SolicitudSincronizacion(
            rutaMaestra  : TenantResolver.prefijoLocal(Config.businessTemplate),
            rutaDestino  : sBdPath,
            prefijoBackup: '${oClaims.tenant}_${sBaseDatos.replaceAll(RegExp(r'\.fdb$', caseSensitive: false), '')}',
            bestEffort   : false,
          ),
        );
      } on FirebirdException catch (oError) {
        return _error(500, 'Error al sincronizar Base de Datos: $oError');
      }

      return innerHandler(
        req.change(
          context: <String, Object>{
            ...req.context,
            'bdPath'  : sBdPath,
            'bdNivel' : iNivel,
            'bdNombre': sBaseDatos,
          },
        ),
      );
    };
  };
}

Response _error(int s, String m) => Response(
      s,
      body   : jsonEncode(<String, dynamic>{'error': m}),
      headers: <String, String>{'Content-Type': 'application/json; charset=utf-8'},
    );

