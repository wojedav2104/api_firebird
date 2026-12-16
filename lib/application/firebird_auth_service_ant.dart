import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:api_server/application/auth_service.dart';
import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:cryptography/cryptography.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/db/migrador_esquema.dart';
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

  /// Hito 3: sincroniza la estructura de la seguridad.fdb del tenant con
  /// la del modelo (scripts numerados) antes de emitir la sesión.
  late final MigradorEsquema migrador;

  FirebirdAuthService({
    required this.jwt,
    required this.hasher,
    required this.crearDb,
  }) {
    migrador = MigradorEsquema(
      crearDb: crearDb,
      rutaMaster: TenantResolver.prefijoLocal(Config.securityTemplate),
    );
  }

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
    final String sRutaTenant =
        TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant));
    final FirebirdService oDb = crearDb(sRutaTenant);

    // 3. SELECT del usuario
    final String sUsuario = username.trim();
    final List<Map<String, dynamic>> lstFilas;
    try {
      // Esquema 2026-12: PK compuesta (SERVID, IDENTI); USR_IDEBDI (una D).
      // SERVID sale de config.json (Config.servidorNro); todos los usuarios
      // de esta instancia del backend viven en ese SERVID.
      lstFilas = await oDb.query(
        'SELECT '
          'USR_SERVID, USR_IDENTI, USR_NOMBRE, USR_PASSWO, USR_ACTIVO, USR_IDEBDI, USR_ADMINX, '
          'BDD_NOMBRE, PAI_CODIGO '
        'FROM '
          'USUARIOS '
        'LEFT JOIN BASES_DATOS '
          'ON USR_SERVID = BDD_SERVID AND USR_IDEBDI = BDD_IDENTI '
        'LEFT JOIN PAISES '
          'ON BDD_SERVID = PAI_SERVID AND BDD_IDEPAI = PAI_IDENTI '
        'WHERE '
          'USR_SERVID = ${Config.servidorNro} AND '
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

    // 5b. Hito 3: credenciales correctas → intenta dejar la estructura
    //     al día antes de emitir la sesión. Al día cuesta dos SELECT
    //     livianos (versión del tenant + versión del modelo). Hito 3c:
    //     si algo falla, queda en el journal y el login CONTINÚA con la
    //     estructura vigente — un fallo de migración no puede dejar a
    //     todos los usuarios fuera. Solo en login: el refresh corre
    //     cada 15 minutos por sesión activa y no debe pagar esto.
    await migrador.sincronizarTenant(sRutaTenant);

    // BD inicial del usuario (TAREAS 2b): BDD_NOMBRE llega del LEFT JOIN a BASES_DATOS;
    // '' cuando no tiene una registrada (la app avisa "sin conexión a una BD").
    final String sBdInicial   = '${oFila['bdd_nombre'] ?? ''}'.trim();
    final String sPaisInicial = '${oFila['pai_codigo'] ?? ''}'.trim();

    // 6. Claims firmados
    final JwtClaims clClaims = JwtClaims(
      userId  : (oFila['usr_identi'] as num).toInt(),
      tenant  : sTenant,
      username: (oFila['usr_nombre'] as String?) ?? sUsuario,
      esAdmin : (oFila['usr_adminx'] as String?) == 'T',
    );

    // 7. Tokens. El access firma los claims; el refresh se graba como sesión única del usuario en REFRESH_TOKENS (solo su hash). Si isql falla al grabar, FirebirdException sube hasta la ruta y se reporta como 500: es un problema de 
    //    infra, no de credenciales.
    final String sRefreshToken = await _nuevaSesion(oDb, clClaims.userId);
    return LoginResult(
      accessToken : jwt.issueAccessToken(clClaims),
      refreshToken: sRefreshToken,
      userId      : clClaims.userId,
      tenant      : clClaims.tenant,
      username    : clClaims.username,
      esAdmin     : clClaims.esAdmin,
      bdInicial   : sBdInicial,
      sPaisInicial: sPaisInicial,
    );

  }

  // ── Hito 2: sesión única por usuario (REFRESH_TOKENS) ─────────────────

  @override
  Future<LoginResult?> refrescarSesion({
    required String tenant,
    required String refreshToken,
  }) async {

    // 1. Alias de tenant (mismo criterio que login)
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

    // 3. Buscar la sesión por el hash del token presentado. El JOIN re-valida al usuario: si se borró, la sesión muere aquí.
    final String sTokenHash = await _hashToken(refreshToken);
    final List<Map<String, dynamic>> lstFilas;
    try {
      lstFilas = await oDb.query(
        'SELECT '
          'RFT_SERVID, RFT_EXPIRA, RFT_VIGENT, USR_SERVID, USR_IDENTI, USR_NOMBRE, USR_ACTIVO, USR_ADMINX, '
          'BDD_NOMBRE, PAI_CODIGO '
        'FROM '
          'REFRESH_TOKENS '
          'JOIN USUARIOS '
            'ON RFT_SERVID = USR_SERVID AND RFT_IDEUSU = USR_IDENTI '
          'LEFT JOIN BASES_DATOS '
            'ON USR_SERVID = BDD_SERVID AND USR_IDEBDI = BDD_IDENTI '
          'LEFT JOIN PAISES '
            'ON BDD_SERVID = PAI_SERVID AND BDD_IDEPAI = PAI_IDENTI '
        'WHERE '
          'RFT_SERVID = ${Config.servidorNro} AND RFT_TOKENH = ${FirebirdService.escape(sTokenHash)}',
      );
    } catch (_) {
      return null;
    }
    if (lstFilas.isEmpty) return null;
    final Map<String, dynamic> oFila = lstFilas.first;

    // 4. Vigencia: token activo, no expirado y usuario activo.
    if ((oFila['rft_vigent'] as String?) != 'T') return null;
    if ((oFila['usr_activo'] as String?) != 'T') return null;
    final String? sExpira = oFila['rft_expira'] as String?;
    final DateTime? dExpira = (sExpira == null)
        ? null
        : DateTime.tryParse(sExpira.split('.').first.replaceFirst(' ', 'T'));
    if (dExpira == null || dExpira.isBefore(DateTime.now())) return null;

    // 5. Claims y sesión nueva. La rotación es inmediata: el token que se
    //    presentó deja de valer (su hash ya no está en la BD).
    final JwtClaims clClaims = JwtClaims(
      userId  : (oFila['usr_identi'] as num).toInt(),
      tenant  : sTenant,
      username: (oFila['usr_nombre'] as String?) ?? '',
      esAdmin : (oFila['usr_adminx'] as String?) == 'T',
    );
    final String sRefreshNuevo = await _nuevaSesion(oDb, clClaims.userId);

    return LoginResult(
      accessToken : jwt.issueAccessToken(clClaims),
      refreshToken: sRefreshNuevo,
      userId      : clClaims.userId,
      tenant      : clClaims.tenant,
      username    : clClaims.username,
      esAdmin     : clClaims.esAdmin,
      bdInicial   : '${oFila['bdd_nombre'] ?? ''}'.trim(),
      sPaisInicial: '${oFila['pai_codigo'] ?? ''}'.trim(),
    );

  }

  @override
  Future<void> cerrarSesion({
    required String tenant,
    required String refreshToken,
  }) async {

    // 1. Alias de tenant
    final String sTenant;
    try {
      sTenant = TenantResolver.validar(tenant);
    } on FormatException {
      return;
    }

    // 2. Abrir seguridad.fdb del tenant
    final FirebirdService oDb = crearDb(
      TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant)),
    );

    // 3. Revocar: la fila del token presentado queda RFT_VIGENT='F'. Si el
    //    token ya no existe (rotado o revocado antes), no hay nada que hacer.
    final String sTokenHash = await _hashToken(refreshToken);
    try {
      await oDb.execute(
        "UPDATE REFRESH_TOKENS SET RFT_VIGENT = 'F' "
        'WHERE RFT_SERVID = ${Config.servidorNro} AND RFT_TOKENH = ${FirebirdService.escape(sTokenHash)}',
      );
    } catch (_) {
      // Logout best-effort: un problema de BD no debe impedir salir.
    }

  }

  /// Deja al usuario con una única sesión nueva: elimina la fila anterior y graba el hash del token recién generado. El trigger asigna RFT_IDENTI, RFT_CREADO usa su default y DATEADD toma la hora del servidor Firebird.
  /// Devuelve el token completo: el hash es lo único que queda en la BD.
  Future<String> _nuevaSesion(FirebirdService oDb, int nUserId) async {
    final String sToken     = _tokenAleatorio();
    final String sTokenHash = await _hashToken(sToken);
    await oDb.execute(
      'DELETE FROM REFRESH_TOKENS WHERE RFT_SERVID = ${Config.servidorNro} AND RFT_IDEUSU = $nUserId',
    );
    await oDb.execute(
      'INSERT INTO REFRESH_TOKENS (RFT_SERVID, RFT_IDEUSU, RFT_TOKENH, RFT_EXPIRA, RFT_VIGENT) '
      'VALUES (${Config.servidorNro}, $nUserId, ${FirebirdService.escape(sTokenHash)}, '
      "DATEADD(${Config.refreshTokenDias} DAY TO CURRENT_TIMESTAMP), 'T')",
    );
    return sToken;
  }

  /// 32 bytes criptográficamente aleatorios → 64 caracteres hex.
  static String _tokenAleatorio() {
    final Random oAzar = Random.secure();
    return List<int>.generate(32, (_) => oAzar.nextInt(256))
        .map((n) => n.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  /// SHA-256 del token en hex (64 caracteres: justo D_NOMBRE_064). Así un volcado de seguridad.fdb no expone tokens utilizables.
  static Future<String> _hashToken(String sToken) async {
    final List<int> nDigest = (await Sha256().hash(utf8.encode(sToken))).bytes;
    return nDigest.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  }

}