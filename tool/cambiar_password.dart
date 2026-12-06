import 'dart:io';

import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/password_hasher.dart';


/// CLI: cambia la contraseña de un usuario existente en <TENANTS_ROOT>/<tenant>/seguridad.fdb.
///
/// Uso:
///   cambiar_password --tenant cluny --username FGONZALEZ (--password NuevaClave1 | --password-stdin) [--reset-tokens]
///
/// Comportamiento:
///   - --password:        la contraseña se pasa como argumento. Queda en el historial de bash y visible en `ps`.
///   - --password-stdin:  lee la contraseña de stdin (RECOMENDADO). Uso:
///                          read -s -p "Nueva contrasena: " NUEVA && echo
///                          echo "$NUEVA" | cambiar_password --tenant cluny --username FGONZALEZ --password-stdin
///   - --reset-tokens:    además del cambio de contraseña, borra los refresh tokens del usuario (lo desloguea de todos los dispositivos). Recomendado al cambiar por sospecha de robo; innecesario al cambiar por olvido.
///
/// NO modifica USR_EMAILX, USR_ACTIVO, USR_IDEBDD ni USR_ADMINX.
Future<void> main(List<String> lstArgs) async {
  final Map<String, dynamic> oArgs = _parsearArgumentos(lstArgs);

  final String sTenant   = (oArgs['tenant']   as String?)?.trim() ?? '';
  final String sUsername = (oArgs['username'] as String?)?.trim() ?? '';
  final bool   bStdin    = oArgs['password-stdin'] == true;
  final bool   bReset    = oArgs['reset-tokens']   == true;
  String       sPassword = (oArgs['password'] as String?) ?? '';

  if (sTenant.isEmpty || sUsername.isEmpty) {
    _error('Faltan argumentos obligatorios: --tenant --username');
  }
  if (!bStdin && sPassword.isEmpty) {
    _error('Falta --password o --password-stdin');
  }
  if (bStdin) {
    final String? sLinea = stdin.readLineSync();
    if (sLinea == null || sLinea.isEmpty) _error('No se recibio contrasena por stdin');
    sPassword = sLinea;
  }
  if (sPassword.length < 6) _error('La contrasena debe tener al menos 6 caracteres');

  final String sTenantValido;
  try {
    sTenantValido = TenantResolver.validar(sTenant);
  } on FormatException catch (oError) {
    _error(oError.message);
  }

  final FirebirdService oDb = FirebirdService(
    databasePath: TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenantValido)),
    user: Config.fbUser,
    password: Config.fbPassword,
    isqlPath: Config.isqlPath,
  );

  final List<Map<String, dynamic>> lstTenant = await oDb.query('SELECT TEN_NOMBRE FROM TENANT');
  if (lstTenant.isEmpty) _error('La BD del tenant "$sTenantValido" no tiene fila en TENANT');

  // Esquema 2026-12: WHERE por (USR_SERVID, USR_NOMBRE).
  final List<Map<String, dynamic>> lstUsu = await oDb.query(
    'SELECT USR_SERVID, USR_IDENTI, USR_NOMBRE FROM USUARIOS '
    'WHERE USR_SERVID = ${Config.servidorNro} '
    'AND UPPER(USR_NOMBRE) = UPPER(${FirebirdService.escape(sUsername)})',
  );
  if (lstUsu.isEmpty) _error('El usuario "$sUsername" no existe en el tenant "$sTenantValido"');
  final int iUsrIdentificador = (lstUsu.first['usr_identi'] as num).toInt();

  final String sHash = await PasswordHasher().hash(sPassword);
  if (sHash.length > 250) _error('Hash demasiado largo para USR_PASSWO (${sHash.length} > 250)');

  await oDb.execute(
    'UPDATE USUARIOS SET USR_PASSWO = ${FirebirdService.escape(sHash)} '
    'WHERE USR_SERVID = ${Config.servidorNro} AND USR_IDENTI = $iUsrIdentificador',
  );
  _ok('usuario $sUsername (id=$iUsrIdentificador) -> contrasena actualizada');

  if (bReset) {
    await oDb.execute(
      'DELETE FROM REFRESH_TOKENS '
      'WHERE RFT_SERVID = ${Config.servidorNro} AND RFT_IDEUSU = $iUsrIdentificador',
    );
    _ok('usuario $sUsername (id=$iUsrIdentificador) -> refresh tokens eliminados');
  }

}


Map<String, dynamic> _parsearArgumentos(List<String> lstArgs) {
  final Map<String, dynamic> oResultado = <String, dynamic>{};
  for (int i = 0; i < lstArgs.length; i++) {
    final String sArg = lstArgs[i];
    if (!sArg.startsWith('--')) continue;
    final String sClave = sArg.substring(2);
    if (sClave == 'password-stdin' || sClave == 'reset-tokens') {
      oResultado[sClave] = true;
      continue;
    }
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

