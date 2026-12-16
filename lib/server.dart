import 'dart:convert';
import 'dart:io';

import 'package:api_server/application/auth_middleware.dart';
import 'package:api_server/application/firebird_auth_service.dart';
import 'package:api_server/application/resolver_base_datos.dart';
import 'package:api_server/config/config.dart';
import 'package:api_server/db/firebird_service.dart';
import 'package:api_server/db/sincronizador_esquema.dart';
import 'package:api_server/infrastructure/jwt_service.dart';
import 'package:api_server/infrastructure/password_hasher.dart';
import 'package:api_server/routes/auth_routes.dart';
import 'package:api_server/routes/conta_routes.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_cors_headers/shelf_cors_headers.dart';
import 'package:shelf_router/shelf_router.dart';


class ApiServer {
  Future<HttpServer> start() async {
    final jwt = JwtService(
      secret   : Config.jwtSecret,
      accessTtl: const Duration(minutes: 15),
    );

    FirebirdService crearDb(String sDbPath) => FirebirdService(
          databasePath: sDbPath,
          user        : Config.fbUser,
          password    : Config.fbPassword,
          isqlPath    : Config.isqlPath,
        );

    final sincronizador = SincronizadorEsquema(crearDb: crearDb);

    final authService = FirebirdAuthService(
      jwt          : jwt,
      hasher       : PasswordHasher(),
      crearDb      : crearDb,
      sincronizador: sincronizador,
    );

    final authRoutes  = AuthRoutes(authService).router;
    final contaRoutes = ContaRoutes().router;

    final router = Router()
      ..get(
        '/api/health',
        (Request _) => Response.ok(
          '{"status":"ok"}',
          headers: {'Content-Type': 'application/json'},
        ),
      )
      ..get('/api/whoami', (Request req) {
        final clClaims = req.context['claims'] as JwtClaims?;
        return Response.ok(
          jsonEncode({
            'userId'  : clClaims?.userId,
            'tenant'  : clClaims?.tenant,
            'username': clClaims?.username,
            'esAdmin' : clClaims?.esAdmin,
          }),
          headers: {'Content-Type': 'application/json'},
        );
      })
      ..mount('/', authRoutes.call)
      ..mount('/', contaRoutes.call);

    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(
          corsHeaders(
            headers: {
              ACCESS_CONTROL_ALLOW_ORIGIN : '*',
              ACCESS_CONTROL_ALLOW_METHODS: 'GET, POST, PUT, DELETE, OPTIONS',
              ACCESS_CONTROL_ALLOW_HEADERS: 'Content-Type, Authorization, X-BaseDatos',
            },
          ),
        )
        .addMiddleware(
          autenticarJwt(
            jwt             : jwt,
            lstRutasPublicas: [
              '/api/auth/login',
              '/api/auth/refresh',
              '/api/auth/logout',
              '/api/health',
            ],
          ),
        )
        .addMiddleware(
          resolverBaseDatos(
            lstRutasConBD: ['api/conta'],
            sincronizador: sincronizador,
          ),
        )
        .addMiddleware(_tenantMiddleware())
        .addHandler(router.call);

    final server = await shelf_io.serve(
      handler,
      InternetAddress.anyIPv4,
      Config.port,
    );
    print('API escuchando en http://${server.address.host}:${server.port}');
    return server;
  }

  Middleware _tenantMiddleware() {
    return (inner) => (Request req) async {
          final JwtClaims? cl = req.context['claims'] as JwtClaims?;
          if (cl != null) {
            print('[TENANT] ${cl.tenant}  ${req.method} ${req.requestedUri.path}');
          }
          return inner(req);
        };
  }

}
