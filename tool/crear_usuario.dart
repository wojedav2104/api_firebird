import 'dart:io';

import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/password_hasher.dart';


/// CLI: crea o actualiza un usuario en <TENANTS_ROOT>/<tenant>/seguridad.fdb.
///
/// Uso:
///   dart run tool/crear_usuario.dart \
///     --tenant cluny --username FGONZALEZ --password Fidel1 \
///     --email fidel@hotmail.com --basedatos asuncion.fdb --admin \
///     [--mode upsert|insert|update]
///
/// Comportamiento:
///   --mode upsert (default): si el usuario existe → UPDATE; si no → INSERT.
///   --mode insert:            falla si ya existe.
///   --mode update:            falla si no existe.
///
/// Antes de tocar la BD verifica que:
///   - El alias del tenant cumple ^[a-z0-9_]{1,16}$.
///   - El tenant existe (fila en TENANT con TEN_NOMBRE coincidente).
///   - La base pedida existe (BDD_NOMBRE) y está ACTIVA (BDD_ACTIVA='T').
///   - El hash Argon2id cabe en USR_PASSWO (<=250).
///
/// Es la base del CLI del hito 5 (`dart run bin/vsconta.dart tenant create <nombre>`).
Future<void> main(List<String> lstArgs) async {
  final Map<String, dynamic> oArgs = _parsearArgumentos(lstArgs);

  final String sTenant    = (oArgs['tenant']    as String?)?.trim() ?? '';
  final String sUsername  = (oArgs['username']  as String?)?.trim() ?? '';
  final String sPassword  = (oArgs['password']  as String?) ?? '';
  final String sEmail     = (oArgs['email']     as String?)?.trim() ?? '';
  final String sBaseDatos = (oArgs['basedatos'] as String?)?.trim() ?? '';
  final bool   bAdmin     = oArgs['admin'] == true;
  final String sMode      = (oArgs['mode'] as String?)?.trim().toLowerCase() ?? 'upsert';

  if (sTenant.isEmpty || sUsername.isEmpty || sPassword.isEmpty || sEmail.isEmpty || sBaseDatos.isEmpty) {
    _error('Faltan argumentos obligatorios: --tenant --username --password --email --basedatos');
  }
  if (!<String>['upsert', 'insert', 'update'].contains(sMode)) {
    _error('--mode inválido: "$sMode" (debe ser upsert, insert o update)');
  }
  if (sEmail.length > 42)   _error('email demasiado largo para USR_EMAILX (${sEmail.length} > 42)');
  if (sUsername.length > 16) _error('username demasiado largo para USR_NOMBRE (${sUsername.length} > 16)');

  final String sTenantValido;
  try {
    sTenantValido = TenantResolver.validar(sTenant);
  } on FormatException catch (oError) {
    _error(oError.message);
  }

  // Abrir seguridad.fdb del tenant
  final FirebirdService oDb = FirebirdService(
    databasePath: TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenantValido)),
    user: Config.fbUser,
    password: Config.fbPassword,
    isqlPath: Config.isqlPath,
  );

  // Verificar TENANT en la BD (esquema 2026-12: PK (TEN_SERVID,TEN_IDENTI)).
  final List<Map<String, dynamic>> lstTenant = await oDb.query(
    'SELECT TEN_SERVID, TEN_IDENTI, TEN_NOMBRE FROM TENANT '
    'WHERE TEN_SERVID = ${Config.servidorNro}',
  );

  if (lstTenant.isEmpty) _error('La BD del tenant "$sTenantValido" no tiene fila en TENANT para SERVID=${Config.servidorNro}');

  final String sTenantEnBDD = (lstTenant.first['ten_nombre'] as String?) ?? '';

  if (sTenantEnBDD.toLowerCase() != sTenantValido) {
    _error('El TENANT en la BD dice "$sTenantEnBDD" pero se pidió "$sTenantValido"');
  }

  // Resolver BDD_IDENTI (con o sin .fdb)
  final String sNombreBDD = sBaseDatos.toLowerCase().endsWith('.fdb') ? sBaseDatos : '$sBaseDatos.fdb';
  final List<Map<String, dynamic>> lstBDD = await oDb.query(
    'SELECT BDD_SERVID, BDD_IDENTI, BDD_NOMBRE, BDD_ACTIVA FROM BASES_DATOS '
    'WHERE BDD_SERVID = ${Config.servidorNro} '
    'AND UPPER(BDD_NOMBRE) = UPPER(${FirebirdService.escape(sNombreBDD)})',
  );

  if (lstBDD.isEmpty) {
    _error('No existe BASES_DATOS con nombre "$sNombreBDD" en el tenant "$sTenantValido"');
  }
  final int iBDDIdentificador = (lstBDD.first['bdd_identi'] as num).toInt();
  final String sBDDActiva     = (lstBDD.first['bdd_activa'] as String?) ?? '';
  if (sBDDActiva != 'T') _error('La base "$sNombreBDD" está INACTIVA (BDD_ACTIVA=$sBDDActiva)');
  // ¿Existe el usuario? Esquema 2026-12: WHERE por (USR_SERVID, USR_NOMBRE).
  final List<Map<String, dynamic>> lstUsu = await oDb.query(
    'SELECT USR_SERVID, USR_IDENTI FROM USUARIOS '
    'WHERE USR_SERVID = ${Config.servidorNro} '
    'AND UPPER(USR_NOMBRE) = UPPER(${FirebirdService.escape(sUsername)})',
  );
  final bool bExiste = lstUsu.isNotEmpty;
  if (sMode == 'insert' && bExiste)  _error('El usuario "$sUsername" ya existe (mode=insert)');
  if (sMode == 'update' && !bExiste) _error('El usuario "$sUsername" no existe (mode=update)');

  // Hash Argon2id
  final String sHash = await PasswordHasher().hash(sPassword);
  if (sHash.length > 250) _error('Hash demasiado largo para USR_PASSWO (${sHash.length} > 250)');

  final String sAdmin = bAdmin ? 'T' : 'F';

  if (bExiste) {
    final int iUsrIdentificador = (lstUsu.first['usr_identi'] as num).toInt();
    await oDb.execute(
      'UPDATE USUARIOS SET '
      'USR_PASSWO = ${FirebirdService.escape(sHash)}, '
      'USR_EMAILX = ${FirebirdService.escape(sEmail)}, '
      'USR_ACTIVO = \'T\', '
      'USR_IDEBDI = $iBDDIdentificador, '
      'USR_ADMINX = \'$sAdmin\' '
      'WHERE USR_SERVID = ${Config.servidorNro} AND USR_IDENTI = $iUsrIdentificador',
    );
    _ok('usuario $sUsername (id=$iUsrIdentificador, base=$sNombreBDD, admin=$sAdmin) -> UPDATE');
  } else {
    // Esquema 2026-12: PK (USR_SERVID,USR_IDENTI). USR_IDENTI lo asigna
    // el trigger; USR_SERVID NO tiene trigger, hay que darlo explícito.
    await oDb.execute(
      'INSERT INTO USUARIOS (USR_SERVID, USR_NOMBRE, USR_PASSWO, USR_EMAILX, USR_ACTIVO, USR_IDEBDI, USR_ADMINX) '
      'VALUES ('
      '${Config.servidorNro}, '
      '${FirebirdService.escape(sUsername)}, '
      '${FirebirdService.escape(sHash)}, '
      '${FirebirdService.escape(sEmail)}, '
      '\'T\', '
      '$iBDDIdentificador, '
      '\'$sAdmin\''
      ')',
    );
    final List<Map<String, dynamic>> lstNuevo = await oDb.query(
      'SELECT USR_SERVID, USR_IDENTI FROM USUARIOS '
      'WHERE USR_SERVID = ${Config.servidorNro} '
      'AND UPPER(USR_NOMBRE) = UPPER(${FirebirdService.escape(sUsername)})',
    );
    final int iUsrIdentificador = lstNuevo.isEmpty ? 0 : (lstNuevo.first['usr_identi'] as num).toInt();
    _ok('usuario $sUsername (id=$iUsrIdentificador, base=$sNombreBDD, admin=$sAdmin) -> INSERT');
  }
}


Map<String, dynamic> _parsearArgumentos(List<String> lstArgs) {
  final Map<String, dynamic> oResultado = <String, dynamic>{};
  for (int i = 0; i < lstArgs.length; i++) {
    final String sArg = lstArgs[i];
    if (!sArg.startsWith('--')) continue;
    final String sClave = sArg.substring(2);
    if (sClave == 'admin') { oResultado[sClave] = true; continue; }
    if (i + 1 < lstArgs.length && !lstArgs[i + 1].startsWith('--')) {
      oResultado[sClave] = lstArgs[i + 1];
      i++;
    } else {
      oResultado[sClave] = true;
    }
  }
  return oResultado;
}


Never _error(String sMensaje) {
  stderr.writeln('ERR  $sMensaje');
  exit(1);
}

void _ok(String sMensaje) {
  stdout.writeln('OK   $sMensaje');
}