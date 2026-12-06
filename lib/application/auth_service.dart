class LoginResult {

  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;
  final String bdInicial;     // Nombre de la BD contable inicial del usuario (USR_NOMBDI de V_SEGURIDAD_ABM_USUARIOS). Cuando no tiene ninguna registrada: la app avisa "sin conexión a una Base de Datos".
  final String sPaisInicial;  // Código ISO del país de la BD inicial (PAI_CODIGO). '' si la BD no tiene país asignado o el JOIN falla.

  const LoginResult({required this.accessToken, required this.refreshToken, required this.userId, required this.tenant, required this.username, required this.esAdmin, required this.bdInicial, required this.sPaisInicial});

}


abstract class AuthService {

  Future<LoginResult?> login({required String tenant, required String username, required String password});

  /// Hito 2: valida el refresh token (hash en REFRESH_TOKENS), lo rota y devuelve LoginResult con tokens nuevos. null si el token no existe, ya rotó, expiró, fue revocado o el usuario quedó inactivo.
  Future<LoginResult?> refrescarSesion({required String tenant, required String refreshToken});

  /// Hito 2: logout. Revoca el refresh token vigente (best-effort).
  Future<void> cerrarSesion({required String tenant, required String refreshToken});

}

