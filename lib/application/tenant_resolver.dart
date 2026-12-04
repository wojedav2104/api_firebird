import 'package:api_server/config/config.dart';

/// Resuelve tenants y rutas de bases de datos de forma segura.
///
/// Regla §2 del contexto: el cliente envía un alias lógico, NUNCA una ruta. El alias se valida con regex estricta ^[a-z0-9_]{1,16}$ antes de tocar el disco. Cualquier alias fuera de esa forma se rechaza con FormatException
/// IMPORTANTE: nunca se arma una ruta con datos no validados (defensa contra path traversal).
class TenantResolver {

  static final RegExp _regex = RegExp(r'^[a-z0-9_]{1,16}$');

  /// Valida y normaliza el alias. Lanza FormatException si no cumple la regex.
  static String validar(String sAlias) {
    final String sLimpio = sAlias.trim().toLowerCase();
    if (!_regex.hasMatch(sLimpio)) {
      throw FormatException('Alias de tenant inválido: "$sAlias"');
    }
    return sLimpio;
  }

  /// Ruta absoluta (sin prefijo) al seguridad.fdb del tenant.
  static String rutaSeguridad(String sAlias) {
    final String sTenant = validar(sAlias);
    return '${Config.tenantsRoot}/$sTenant/seguridad.fdb';
  }

  /// Ruta absoluta (sin prefijo) a una base contable del tenant. Si sNombreBDD no termina en .fdb, se le añade (convención del §2: el disco siempre lleva .fdb).
  static String rutaContable(String sAlias, String sNombreBDD) {
    final String sTenant = validar(sAlias);
    final String sLimpio = sNombreBDD.trim();
    final String sBDD    = sLimpio.toLowerCase().endsWith('.fdb') ? sLimpio : '$sLimpio.fdb';
    return '${Config.tenantsRoot}/$sTenant/$sBDD';
  }

  /// Prefijo que espera FirebirdService como databasePath (127.0.0.1:<ruta>).
  static String prefijoLocal(String sRuta) => '127.0.0.1:$sRuta';

}