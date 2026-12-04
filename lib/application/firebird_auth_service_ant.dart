import 'dart:io';
import 'dart:math';

import 'package:api_server/application/auth_service.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/infrastructure/jwt_service.dart';


/// Login real contra Firebird: valida usuario y contraseña en la tabla USUARIOS de databases/<tenant>/seguridad.fdb y emite el par de tokens definitivo.
///
/// El nombre del tenant arma una ruta de archivo, así que se valida con una whitelist estricta (la misma que verificar_credenciales.sh) y la BD de seguridad debe existir. Ante tenant inválido, tenant sin BD, usuario inexistente, 
/// contraseña incorrecta o usuario inactivo se devuelve siempre null: la API responde el mismo 401 para todos los casos y no le revela a un extraño cuál de los datos falló.
///
/// La contraseña se compara en texto plano porque la tabla aún guarda texto plano (etapa de pruebas): USR_PASSWO es VARCHAR(250) y ya está previsto guardar el hash. PasswordHasher/Argon2id entra cuando se migren los datos.
/// El refresh token se emite aleatorio pero todavía no se persiste en REFRESH_TOKENS: la renovación se implementa cuando la app la use.
class FirebirdAuthService implements AuthService {

  /// Whitelist del tenant (anti path-traversal): minúscula inicial + minúsculas/números/_.
  static final RegExp _reTenant = RegExp(r'^[a-z][a-z0-9_]{0,29}$');

  final JwtService jwt;
  final String     databasesRoot;
  final String     dbUser;
  final String     dbPassword;
  final String     isqlPath;

  FirebirdAuthService({
    required this.jwt,
    required this.databasesRoot,
    required this.dbUser,
    required this.dbPassword,
    required this.isqlPath,
  });

  @override
  Future<LoginResult?> login({
    required String tenant,
    required String username,
    required String password,
  }) async {

    // 1) El tenant arma una ruta: whitelist estricta y BD de seguridad existente.
    if (!_reTenant.hasMatch(tenant)) return null;
    final String sBd = '$databasesRoot/$tenant/seguridad.fdb';
    if (!File(sBd).existsSync()) return null;

    // 2) La misma consulta que validó verificar_credenciales.sh en el VPS: el
    //    usuario se compara insensible a mayúsculas (UPPER + TRIM, opción B) y la
    //    contraseña exacta. USR_IDEBDD queda seleccionado para mantener la consulta
    //    idéntica a la validada; se usará cuando la app conecte a la BD del usuario.
    final FirebirdService db = FirebirdService(
      databasePath: '127.0.0.1:$sBd',
      user:         dbUser,
      password:     dbPassword,
      isqlPath:     isqlPath,
    );
    final String sSql =
        'SELECT USR_IDENTI, USR_ACTIVO, USR_ADMINX, USR_IDEBDD, '
        "CASE WHEN USR_PASSWO = ${FirebirdService.escape(password)} THEN 'S' ELSE 'N' END AS COINCIDE "
        'FROM USUARIOS '
        'WHERE UPPER(USR_NOMBRE) = UPPER(TRIM(${FirebirdService.escape(username)}))';

    // 3) Si isql/Firebird falla, FirebirdException se propaga y la ruta la mapea
    //    a 500: un problema del servidor no debe disfrazarse de 401.
    final List<Map<String, dynamic>> lstFilas = await db.query(sSql);
    if (lstFilas.isEmpty) return null;
    final Map<String, dynamic> mFila = lstFilas.first;

    // 4) Contraseña y estado del usuario; un mismo null (401) para todo.
    if ('${mFila['coincide']}'.trim().toUpperCase()   != 'S') return null;
    if ('${mFila['usr_activo']}'.trim().toUpperCase() != 'T') return null;

    final int  iUserId = (mFila['usr_identi'] as num?)?.toInt() ?? 0;
    final bool bAdmin  = '${mFila['usr_adminx']}'.trim().toUpperCase() == 'T';

    final JwtClaims clClaims = JwtClaims(
      userId:   iUserId,
      tenant:   tenant,
      username: username,
      esAdmin:  bAdmin,
    );

    return LoginResult(
      accessToken:  jwt.issueAccessToken(clClaims),
      refreshToken: _nuevoRefreshToken(),
      userId:       iUserId,
      tenant:       tenant,
      username:     username,
      esAdmin:      bAdmin,
    );

  }

  /// Refresh token aleatorio: 64 caracteres hexadecimales (32 bytes al azar).
  String _nuevoRefreshToken() {
    final Random oAzar = Random.secure();
    return List<int>.generate(32, (_) => oAzar.nextInt(256))
        .map((int iByte) => iByte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

}

