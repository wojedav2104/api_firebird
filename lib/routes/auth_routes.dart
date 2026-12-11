import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:api_server/application/auth_service.dart';
import 'package:api_server/db/firebird_service.dart';


class AuthRoutes {

  final AuthService auth;
  AuthRoutes(this.auth);

  Router get router {
    final r = Router();
    r.post('/api/auth/login', _login);
    r.post('/api/auth/refresh', _refresh);
    r.post('/api/auth/logout', _logout);
    return r;
  }

  Future<Response> _login(Request req) async {
    // Fuera del try: el catch también lo necesita para el log (en Dart
    // las variables del try no son visibles en los handlers).
    String tenant = '';
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      tenant        = (body['tenant']   as String?)?.trim() ?? '';
      final username = (body['username'] as String?)?.trim() ?? '';
      final password =  body['password'] as String? ?? '';
      if (tenant.isEmpty || username.isEmpty || password.isEmpty) {
        return _error(400, 'Datos incompletos');
      }
      final res = await auth.login(tenant: tenant, username: username, password: password);
      if (res == null) return _error(401, 'Credenciales inválidas');
      return _json({
        'accessToken':  res.accessToken,
        'refreshToken': res.refreshToken,
        'userId':       res.userId,
        'tenant':       res.tenant,
        'username':     res.username,
        'esAdmin':      res.esAdmin,
        'bdInicial':    res.bdInicial,
        'paisInicial':  res.sPaisInicial,
      });
    } on FirebirdException catch (oError) {
      _logDbError('login', tenant, oError);
      return _error(500, 'Error de base de datos');
    } catch (_) {
      return _error(400, 'Solicitud inválida');
    }
  }

  /// Hito 2: renovación silenciosa. Se llama justo cuando el access token
  /// (15 minutos) ya expiró: por eso la ruta es pública. Devuelve el mismo
  /// JSON que el login, con tokens nuevos; el refresh presentado rota y
  /// deja de valer. null → mismo 401 que el login (uniforme).
  Future<Response> _refresh(Request req) async {
    // Fuera del try: mismo motivo que en _login (scope del catch).
    String tenant = '';
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      tenant        = (body['tenant']       as String?)?.trim() ?? '';
      final refreshToken =  body['refreshToken'] as String? ?? '';
      if (tenant.isEmpty || refreshToken.isEmpty) {
        return _error(400, 'Datos incompletos');
      }
      final res = await auth.refrescarSesion(tenant: tenant, refreshToken: refreshToken);
      if (res == null) return _error(401, 'Credenciales inválidas');
      return _json({
        'accessToken':  res.accessToken,
        'refreshToken': res.refreshToken,
        'userId':       res.userId,
        'tenant':       res.tenant,
        'username':     res.username,
        'esAdmin':      res.esAdmin,
        'bdInicial':    res.bdInicial,
        'paisInicial':  res.sPaisInicial,
      });
    } on FirebirdException catch (oError) {
      _logDbError('refresh', tenant, oError);
      return _error(500, 'Error de base de datos');
    } catch (_) {
      return _error(400, 'Solicitud inválida');
    }
  }

  /// Hito 2: logout. Revoca el refresh token (RFT_VIGENT='F'); el access token muere solo en minutos. Idempotente: si el token ya no existe, también responde 200.
  Future<Response> _logout(Request req) async {
    // Fuera del try: mismo motivo que en _login (scope del catch).
    String tenant = '';
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      tenant        = (body['tenant']       as String?)?.trim() ?? '';
      final refreshToken =  body['refreshToken'] as String? ?? '';
      if (tenant.isEmpty || refreshToken.isEmpty) {
        return _error(400, 'Datos incompletos');
      }
      await auth.cerrarSesion(tenant: tenant, refreshToken: refreshToken);
      return _json({'ok': true});
    } on FirebirdException catch (oError) {
      _logDbError('logout', tenant, oError);
      return _error(500, 'Error de base de datos');
    } catch (_) {
      return _error(400, 'Solicitud inválida');
    }
  }

  Response _json(dynamic d, {int s = 200}) => Response(s, body: jsonEncode(d), headers: {'Content-Type': 'application/json; charset=utf-8'});

  Response _error(int s, String m)         => Response(s, body: jsonEncode({'error': m}), headers: {'Content-Type': 'application/json; charset=utf-8'});

  /// Causa real del 500 al journal (anti-enumeración hacia afuera:
  /// el cliente solo ve "Error de base de datos"). Mismo formato que
  /// el [login] de FirebirdAuthService, para que el journal tenga una
  /// sola pauta de lectura.
  void _logDbError(String sRuta, String sTenant, Object oError) {
    stderr.writeln(
      '[$sRuta] ${DateTime.now().toIso8601String()} '
      'tenant=$sTenant error=$oError',
    );
  }

}

