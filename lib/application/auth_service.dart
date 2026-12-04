class LoginResult {

  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;
  final String bdInicial;     // Nombre de la BD contable inicial del usuario (USR_NOMBDD de V_SEGURIDAD_ABM_USUARIOS). Cuando no tiene ninguna registrada: la app avisa "sin conexión a una Base de Datos".

  const LoginResult({required this.accessToken, required this.refreshToken, required this.userId, required this.tenant, required this.username, required this.esAdmin, required this.bdInicial});

}


abstract class AuthService {
  Future<LoginResult?> login({required String tenant, required String username, required String password});
}


