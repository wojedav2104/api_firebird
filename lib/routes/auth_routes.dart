import 'dart:convert';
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
    return r;
  }

  Future<Response> _login(Request req) async {
    try {
      final body = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
      final tenant   = (body['tenant']   as String?)?.trim() ?? '';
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
      });
    } on FirebirdException {
      return _error(500, 'Error de base de datos');
    } catch (_) {
      return _error(400, 'Solicitud inválida');
    }
  }

  Response _json(dynamic d, {int s = 200}) => Response(s, body: jsonEncode(d), headers: {'Content-Type': 'application/json; charset=utf-8'});
  Response _error(int s, String m)         => Response(s, body: jsonEncode({'error': m}), headers: {'Content-Type': 'application/json; charset=utf-8'});

}

