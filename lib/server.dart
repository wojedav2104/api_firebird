import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_cors_headers/shelf_cors_headers.dart';

import 'application/auth_service.dart';
import 'config/config.dart';
import 'db/firebird_service.dart';
import 'infrastructure/jwt_service.dart';
import 'repositories/producto_repository.dart';
import 'routes/auth_routes.dart';
import 'routes/producto_routes.dart';


class ApiServer {
  Future<HttpServer> start() async {
    // 1. Servicio de base de datos
    final db = FirebirdService(
      databasePath: Config.fbDatabase,
      user: Config.fbUser,
      password: Config.fbPassword,
      isqlPath: Config.isqlPath,
    );

    // 2. Autenticación. Etapa de pruebas: MockAuthService con credenciales fijas (cluny/admin/1234); el contrato con
    //    Flutter ya es el definitivo (tenant/username/password → tokens), así que cuando exista FirebirdAuthService
    //    solo cambia esta línea (DIP). El access token dura 15 minutos.
    final jwt          = JwtService(secret: Config.jwtSecret, accessTtl: const Duration(minutes: 15));
    final authService  = MockAuthService(jwt: jwt, tenantMock: 'cluny', userMock: 'admin', passMock: '1234');
    final authRoutes   = AuthRoutes(authService).router;

    // 3. Rutas de productos (CRUD)
    final productoRoutes = ProductoRoutes(ProductoRepository(db)).router;

    // 4. Router principal
    final router = Router()
      ..get('/api/health', (Request _) => Response.ok(
            '{"status":"ok"}',
            headers: {'Content-Type': 'application/json'},
          ))
      ..get('/api/whoami', (Request req) {
        final empresa = req.headers['X-Empresa'] ?? '(sin tenant)';
        return Response.ok(
          jsonEncode({'empresa': empresa}),
          headers: {'Content-Type': 'application/json'},
        );
      })
      ..mount('/', authRoutes.call)
      ..mount('/', productoRoutes.call);

    // 5. Pipeline con middlewares en orden:
    //    logRequests → CORS → tenant → handler
    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(corsHeaders(
          headers: {
            ACCESS_CONTROL_ALLOW_ORIGIN: '*',
            ACCESS_CONTROL_ALLOW_METHODS: 'GET, POST, PUT, DELETE, OPTIONS',
            ACCESS_CONTROL_ALLOW_HEADERS: 'Content-Type, X-Empresa, Authorization',
          },
        ))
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

  /// Middleware que logea el tenant en cada request.
  Middleware _tenantMiddleware() {
    return (inner) => (Request req) async {
          final empresa = req.headers['X-Empresa'];
          if (empresa != null && empresa.isNotEmpty) {
            print('[TENANT] $empresa  ${req.method} ${req.requestedUri.path}');
          }
          return inner(req);
        };
  }
}
