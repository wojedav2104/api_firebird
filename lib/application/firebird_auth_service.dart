import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:api_server/application/auth_service.dart';
import 'package:api_server/application/tenant_resolver.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/db/sincronizador_esquema.dart';
import 'package:api_server/infrastructure/jwt_service.dart';
import 'package:api_server/infrastructure/password_hasher.dart';
import 'package:cryptography/cryptography.dart';


class FirebirdAuthService implements AuthService {
  final JwtService jwt;
  final PasswordHasher hasher;
  final FirebirdService Function(String sDbPath) crearDb;
  final SincronizadorEsquema sincronizador;

  FirebirdAuthService({
    required this.jwt,
    required this.hasher,
    required this.crearDb,
    required this.sincronizador,
  });

  @override
  Future<LoginResult?> login({
    required String tenant,
    required String username,
    required String password,
  }) async {
    final String sTenant;
    try {
      sTenant = TenantResolver.validar(tenant);
    } on FormatException {
      return null;
    }

    final String sRutaTenant =
        TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant));
    final FirebirdService oDb = crearDb(sRutaTenant);

    final String sUsuario = username.trim();
    final List<Map<String, dynamic>> lstFilas;
    try {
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
      stderr.writeln(
        '[login] ${DateTime.now().toIso8601String()} tenant=$sTenant error=$oError',
      );
      return null;
    }

    if (lstFilas.isEmpty) return null;
    final Map<String, dynamic> oFila = lstFilas.first;

    if ((oFila['usr_activo'] as String?) != 'T') return null;

    final String? sHash = oFila['usr_passwo'] as String?;
    if (sHash == null || sHash.isEmpty) return null;
    final bool bOk = await hasher.verify(password, sHash);
    if (!bOk) return null;

    final String sBdInicial   = '${oFila['bdd_nombre'] ?? ''}'.trim();
    final String sPaisInicial = '${oFila['pai_codigo'] ?? ''}'.trim();

    // 1. Sincronizar seguridad.fdb del tenant frente a su plantilla maestra
    await sincronizador.sincronizar(
      SolicitudSincronizacion(
        rutaMaestra  : TenantResolver.prefijoLocal(Config.securityTemplate),
        rutaDestino  : sRutaTenant,
        prefijoBackup: 'seguridad_$sTenant',
        bestEffort   : true,
      ),
    );

    // 2. Sincronizar Base de Datos de trabajo del usuario si tiene asignada
    if (sBdInicial.isNotEmpty) {
      final String sRutaTrabajo = TenantResolver.prefijoLocal(
        TenantResolver.rutaContable(sTenant, sBdInicial),
      );
      await sincronizador.sincronizar(
        SolicitudSincronizacion(
          rutaMaestra  : TenantResolver.prefijoLocal(Config.businessTemplate),
          rutaDestino  : sRutaTrabajo,
          prefijoBackup: '${sTenant}_${sBdInicial.replaceAll(RegExp(r'\.fdb$', caseSensitive: false), '')}',
          bestEffort   : true,
        ),
      );
    }

    final JwtClaims clClaims = JwtClaims(
      userId  : (oFila['usr_identi'] as num).toInt(),
      tenant  : sTenant,
      username: (oFila['usr_nombre'] as String?) ?? sUsuario,
      esAdmin : (oFila['usr_adminx'] as String?) == 'T',
    );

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

  @override
  Future<LoginResult?> refrescarSesion({
    required String tenant,
    required String refreshToken,
  }) async {
    final String sTenant;
    try {
      sTenant = TenantResolver.validar(tenant);
    } on FormatException {
      return null;
    }

    final FirebirdService oDb = crearDb(
      TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant)),
    );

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

    if ((oFila['rft_vigent'] as String?) != 'T') return null;
    if ((oFila['usr_activo'] as String?) != 'T') return null;
    final String? sExpira = oFila['rft_expira'] as String?;
    final DateTime? dExpira = (sExpira == null)
        ? null
        : DateTime.tryParse(sExpira.split('.').first.replaceFirst(' ', 'T'));
    if (dExpira == null || dExpira.isBefore(DateTime.now())) return null;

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
    final String sTenant;
    try {
      sTenant = TenantResolver.validar(tenant);
    } on FormatException {
      return;
    }

    final FirebirdService oDb = crearDb(
      TenantResolver.prefijoLocal(TenantResolver.rutaSeguridad(sTenant)),
    );

    final String sTokenHash = await _hashToken(refreshToken);
    try {
      await oDb.execute(
        "UPDATE REFRESH_TOKENS SET RFT_VIGENT = 'F' "
        'WHERE RFT_SERVID = ${Config.servidorNro} AND RFT_TOKENH = ${FirebirdService.escape(sTokenHash)}',
      );
    } catch (_) {}
  }

  Future<String> _nuevaSesion(FirebirdService oDb, int nUserId) async {
    final String sToken = _tokenAleatorio();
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

  static String _tokenAleatorio() {
    final Random oAzar = Random.secure();
    return List<int>.generate(32, (_) => oAzar.nextInt(256))
        .map((int n) => n.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static Future<String> _hashToken(String sToken) async {
    final List<int> nDigest = (await Sha256().hash(utf8.encode(sToken))).bytes;
    return nDigest.map((int n) => n.toRadixString(16).padLeft(2, '0')).join();
  }

}
