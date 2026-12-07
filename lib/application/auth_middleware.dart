import 'dart:convert';

import 'package:api_server/infrastructure/jwt_service.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';


/// Middleware de autenticación. Exige "Authorization: Bearer <token>" con firma, expiración e issuer válidos en toda ruta fuera de [lstRutasPublicas] (login y health). Los claims verificados quedan disponibles en 
/// req.context['claims']: las rutas deben leer de ahí el tenant firmado — nunca el header X-Empresa, que cualquiera puede falsificar.
Middleware autenticarJwt({required JwtService jwt, required List<String> lstRutasPublicas}) {

  return (Handler inner) => (Request req) async {
        // 1. Rutas públicas: pasan sin token (comparación exacta o prefijo de carpeta).
        final sRuta = req.requestedUri.path;
        final bEsPublica = lstRutasPublicas
            .any((sPublica) => sRuta == sPublica || sRuta.startsWith('$sPublica/'));
        if (bEsPublica) return inner(req);

        // 2. El header Authorization debe venir como "Bearer <token>".
        final sAuth = req.headers['Authorization'] ?? '';
        if (!sAuth.toLowerCase().startsWith('bearer ')) {
          return _noAutorizado('Falta el token de acceso');
        }
        final sToken = sAuth.substring(7).trim();

        // 3. Verificación de firma, expiración e issuer (JwtService lanza JWTException si algo no cuadra; un token malformado puede lanzar FormatException). Ante cualquier fallo la puerta queda cerrada: se rechaza de más, nunca de menos.
        // El try/catch envuelve SOLO la verificación del token. inner(req) va FUERA a propósito: si un handler lanza FormatException (ej: un decoder que falla con un byte no-UTF-8), NO debe convertirse en 401 "Token inválido". Debe propagarse como error de handler (500) para que se diagnostique en su origen.
        final JwtClaims clClaims;
        try {
          clClaims = jwt.verifyAccessToken(sToken);
        } on JWTException {
          return _noAutorizado('Token inválido o expirado');
        } on FormatException {
          return _noAutorizado('Token inválido o expirado');
        }
        return await inner(req.change(context: {'claims': clClaims}));
      };

}

Response _noAutorizado(String sMensaje) => Response(401, body: jsonEncode({'error': sMensaje}), headers: {'Content-Type': 'application/json; charset=utf-8'});

