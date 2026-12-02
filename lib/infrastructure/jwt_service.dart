import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';


/// Claims firmados dentro del access token. El tenant va firmado aquí y es la ÚNICA fuente de verdad para saber a qué seguridad_<tenant>.fdb apuntar.
class JwtClaims {

  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;

  const JwtClaims({
    required this.userId,
    required this.tenant,
    required this.username,
    required this.esAdmin,
  });

  Map<String, dynamic> toMap() => {
        'sub':      userId,
        'tenant':   tenant,
        'username': username,
        'admin':    esAdmin,
      };

  factory JwtClaims.fromMap(Map<String, dynamic> m) => JwtClaims(
        userId:   (m['sub'] as num).toInt(),
        tenant:   m['tenant']   as String,
        username: m['username'] as String,
        esAdmin:  m['admin'] == true,
      );

}


class JwtService {

  final String   secret;
  final Duration accessTtl;

  JwtService({required this.secret, required this.accessTtl});

  String issueAccessToken(JwtClaims claims) {
    final jwt = JWT(claims.toMap(), issuer: 'vsconta');
    return jwt.sign(SecretKey(secret), expiresIn: accessTtl);
  }

  /// Lanza `JWTException` si firma/expiración/issuer no son válidos.
  JwtClaims verifyAccessToken(String token) {
    final jwt = JWT.verify(token, SecretKey(secret), issuer: 'vsconta');
    return JwtClaims.fromMap(jwt.payload as Map<String, dynamic>);
  }

}

