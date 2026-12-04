import 'dart:io';

import 'package:api_server/application/auth_service.dart';
import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/jwt_service.dart';
import 'package:api_server/infrastructure/password_hasher.dart';

/// Autenticación real contra <TENANTS_ROOT>/<tenant>/seguridad.fdb.
///
/// Reemplaza al MockAuthService del §11 del contexto. Contrato idéntico (AuthService), así que el resto del backend no se entera del cambio (DIP).
///
/// Flujo:
///   1. Valida el alias del tenant con TenantResolver (regex ^[a-z0-9_]{1,16}$).
///   2. Abre <TENANTS_ROOT>/<tenant>/seguridad.fdb.
///   3. SELECT USUARIOS por USR_NOMBRE (case-insensitive) con LEFT JOIN a BASES_DATOS.
///   4. Verifica USR_ACTIVO='T' y PasswordHasher.verify(contraseña, USR_PASSWO).
///   5. Arma JwtClaims con (USR_IDENTI, tenant firmado, USR_NOMBRE, USR_ADMINX='T').
///   6. Devuelve LoginResult (access token real; refresh sigue de mock hasta el hito 2).
///
/// Ante cualquier fallo (alias inválido, BD inaccesible, usuario inexistente, inactivo, password mala) devuelve null. La ruta traduce null → 401 "Credenciales inválidas" sin filtrar el motivo real
/// (buena práctica de seguridad: no revelar si el usuario existe o no).
class FirebirdAuthService implements AuthService {

  final JwtService                                jwt;
  final PasswordHasher                            hasher;
  final FirebirdService Function(String sDbPath) crearDb;

  FirebirdAuthService({
    required this.jwt,
    required this.hasher,
    required this.crearDb,
  });

  @override
  Future<LoginResult?> login({
    required String tenant,
    required String username,
    required String password,
  }) async {

    // 1. Alias de tenant
    final String sTenant;
    try {
      sTenant = TenantResolver.validar(tenant);
    } on FormatException {
      return null;
    }

    // 2. Abrir seguridad.fdb del tenant
    final FirebirdService oDb = crearDb(
      TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant)),
    );

    // 3. SELECT del usuario
    final String sUsuario = username.trim();
    final List<Map<String, dynamic>> lstFilas;
    try {
      lstFilas = await oDb.query(
        'SELECT '
          'USR_IDENTI, USR_NOMBRE, USR_PASSWO, USR_ACTIVO, USR_IDEBDD, USR_ADMINX, BDD_NOMBRE '
        'FROM '
          'USUARIOS '
        'LEFT JOIN BASES_DATOS '
          'ON USR_IDEBDD = BDD_IDENTI '
        'WHERE '
          'UPPER(USR_NOMBRE) = UPPER(${FirebirdService.escape(sUsuario)})',
      );
    } catch (oError) {
      // Fuera: 401 uniforme (anti-enumeración). Adentro: la causa real al journal del servicio, para diagnosticar caídas de Firebird sin exponerlas al cliente.
      stderr.writeln(
        '[login] ${DateTime.now().toIso8601String()} tenant=$sTenant error=$oError',
      );
      return null;
    }

    if (lstFilas.isEmpty) return null;
    final Map<String, dynamic> oFila = lstFilas.first;

    // 4. ¿Activo?
    if ((oFila['usr_activo'] as String?) != 'T') return null;

    // 5. Verificar contraseña contra el hash Argon2id
    final String? sHash = oFila['usr_passwo'] as String?;
    if (sHash == null || sHash.isEmpty) return null;
    final bool bOk = await hasher.verify(password, sHash);
    if (!bOk) return null;

    // BD inicial del usuario (TAREAS 2b): BDD_NOMBRE llega del LEFT JOIN a BASES_DATOS;
    // '' cuando no tiene una registrada (la app avisa "sin conexión a una BD").
    final String sBdInicial = '${oFila['bdd_nombre'] ?? ''}'.trim();

    // 6. Claims firmados
    final JwtClaims clClaims = JwtClaims(
      userId  : (oFila['usr_identi'] as num).toInt(),
      tenant  : sTenant,
      username: (oFila['usr_nombre'] as String?) ?? sUsuario,
      esAdmin : (oFila['usr_adminx'] as String?) == 'T',
    );

    // 7. Respuesta. El refreshToken sigue siendo de mock hasta el hito 2 (tabla REFRESH_TOKENS real).
    return LoginResult(
      accessToken : jwt.issueAccessToken(clClaims),
      refreshToken: 'mock-refresh-token',
      userId      : clClaims.userId,
      tenant      : clClaims.tenant,
      username    : clClaims.username,
      esAdmin     : clClaims.esAdmin,
      bdInicial   : sBdInicial,
    );

  }

}

