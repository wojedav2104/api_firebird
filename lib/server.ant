import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_cors_headers/shelf_cors_headers.dart';

import 'application/auth_middleware.dart';
import 'application/firebird_auth_service.dart';
import 'application/resolver_base_datos.dart';
import 'config/config.dart';
import 'db/firebird_service.dart';
import 'infrastructure/jwt_service.dart';
import 'infrastructure/password_hasher.dart';
import 'routes/auth_routes.dart';
import 'routes/conta_routes.dart';


class ApiServer {

  Future<HttpServer> start() async {
    // 1. Autenticación real contra Firebird: cada tenant tiene su BD de seguridad en databases/<tenant>/seguridad.fdb. El access token dura 15 minutos.
    final jwt          = JwtService(secret: Config.jwtSecret, accessTtl: const Duration(minutes: 15));
    final authService  = FirebirdAuthService(
      jwt    : jwt,
      hasher : PasswordHasher(),
      crearDb: (String sDbPath) => FirebirdService(
        databasePath: sDbPath,
        user        : Config.fbUser,
        password    : Config.fbPassword,
        isqlPath    : Config.isqlPath,
      ),
    );

    final authRoutes   = AuthRoutes(authService).router;
    final contaRoutes  = ContaRoutes().router;

    // 4. Router principal

    final router = Router()
      ..get('/api/health', (Request _) => Response.ok(
            '{"status":"ok"}',
            headers: {'Content-Type': 'application/json'},
          ))
      ..get('/api/whoami', (Request req) {
        // Echo de los claims ya verificados por el middleware: la app lo usa para comprobar su sesión (y de paso confirma que el token viaja y se valida bien). El header X-Empresa queda obsoleto: el tenant válido es el que viene 
        // firmado en el JWT.
        final clClaims = req.context['claims'] as JwtClaims?;
        return Response.ok(
          jsonEncode({
            'userId':   clClaims?.userId,
            'tenant':   clClaims?.tenant,
            'username': clClaims?.username,
            'esAdmin':  clClaims?.esAdmin,
          }),
          headers: {'Content-Type': 'application/json'},
        );
      })

      ..mount('/', authRoutes.call)
      ..mount('/', contaRoutes.call);

    // 5. Pipeline con middlewares en orden: logRequests → CORS → autenticación (JWT) → tenant → handler
    //    La autenticación va DESPUÉS de CORS a propósito: el preflight OPTIONS que manda el navegador antes de cada petición lo responde corsHeaders y nunca llega a exigir token.
    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(corsHeaders(
          headers: {
            ACCESS_CONTROL_ALLOW_ORIGIN: '*',
            ACCESS_CONTROL_ALLOW_METHODS: 'GET, POST, PUT, DELETE, OPTIONS',
            ACCESS_CONTROL_ALLOW_HEADERS: 'Content-Type, Authorization, X-BaseDatos',
          },
        ))
        .addMiddleware(autenticarJwt(
          jwt: jwt,
          // refresh y logout son públicas por diseño: se llaman justo cuando el access token ya expiró (refresh) o al descartar la sesión (logout, con el refresh token en el body).
          lstRutasPublicas: ['/api/auth/login', '/api/auth/refresh', '/api/auth/logout', '/api/health'],
        ))
        .addMiddleware(resolverBaseDatos(lstRutasConBD: ['api/conta']))
        .addMiddleware(_tenantMiddleware())
        .addHandler(router.call);
    // 6. Servir
    final server = await shelf_io.serve(
      handler,
      InternetAddress.anyIPv4,
      Config.port,
    );
    print('API escuchando en http://${server.address.host}:${server.port}');
    return server;
  }

  /// Middleware que logea el tenant (desde los claims del JWT, ya verificados) en cada request. El header X-Empresa quedó obsoleto: el tenant viaja firmado en el token.
  Middleware _tenantMiddleware() {
    return (inner) => (Request req) async {
          final JwtClaims? cl = req.context['claims'] as JwtClaims?;
          if (cl != null) print('[TENANT] ${cl.tenant}  ${req.method} ${req.requestedUri.path}');
          return inner(req);
        };
  }

}
