import 'package:api_server/infrastructure/jwt_service.dart';

class LoginResult {
  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;

  const LoginResult({required this.accessToken, required this.refreshToken, required this.userId,
    required this.tenant, required this.username, required this.esAdmin});
}

abstract class AuthService {
  Future<LoginResult?> login({required String tenant, required String username, required String password});
}

/// Etapa de pruebas: credenciales fijas cluny/admin/1234. El contrato con Flutter es idéntico al real,
/// así que al pasar a FirebirdAuthService solo cambia esta implementación (DIP).
class MockAuthService implements AuthService {
  final JwtService jwt;
  final String    tenantMock;
  final String    userMock;
  final String    passMock;

  MockAuthService({required this.jwt, required this.tenantMock, required this.userMock, required this.passMock});

  @override
  Future<LoginResult?> login({required String tenant, required String username, required String password}) async {
    if (tenant != tenantMock || username != userMock || password != passMock) return null;
    final claims = JwtClaims(userId: 1, tenant: tenant, username: username, esAdmin: true);
    return LoginResult(
      accessToken:  jwt.issueAccessToken(claims),
      refreshToken: 'mock-refresh-token',
      userId:       1,
      tenant:       tenant,
      username:     username,
      esAdmin:      true,
    );
  }
}

