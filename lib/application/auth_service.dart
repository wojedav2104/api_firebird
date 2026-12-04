class LoginResult {

  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;

  const LoginResult({required this.accessToken, required this.refreshToken, required this.userId, required this.tenant, required this.username, required this.esAdmin});

}


abstract class AuthService {
  Future<LoginResult?> login({required String tenant, required String username, required String password});
}


