class Producto {
  final int?    i_identi;
  final String  s_codigo;
  final String  s_nombre;
  final double  d_precio;
  final String? s_descri;

  Producto({
    this.i_identi,
    required this.s_codigo,
    required this.s_nombre,
    required this.d_precio,
    this.s_descri,
  });

  /// Para filas que vienen de la DB (claves en minúscula, ya normalizadas
  /// por FirebirdService._parseListOutput).
  factory Producto.fromMap(Map<String, dynamic> miMap) {
    return Producto(
      i_identi: miMap['prd_identi'] is num ? (miMap['prd_identi'] as num).toInt() : null,
      s_codigo: miMap['prd_codigo'] as String? ?? '',
      s_nombre: miMap['prd_nombre'] as String? ?? '',
      d_precio: (miMap['prd_precio'] as num?)?.toDouble() ?? 0.0,
      s_descri: miMap['prd_descri'] as String?,
    );
  }

  /// Para cuerpos JSON que llegan por HTTP (claves en MAYÚSCULA, como las
  /// emite `toJson()`, para que el cliente Flutter hable el mismo dialecto
  /// que Firebird).
  factory Producto.fromJson(Map<String, dynamic> miJson) {
    return Producto(
      i_identi: (miJson['PRD_IDENTI'] as num?)?.toInt(),
      s_codigo: miJson['PRD_CODIGO'] as String? ?? '',
      s_nombre: miJson['PRD_NOMBRE'] as String? ?? '',
      d_precio: (miJson['PRD_PRECIO'] as num?)?.toDouble() ?? 0.0,
      s_descri: miJson['PRD_DESCRI'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (i_identi != null) 'PRD_IDENTI': i_identi,
        'PRD_CODIGO': s_codigo,
        'PRD_NOMBRE': s_nombre,
        'PRD_PRECIO': d_precio,
        if (s_descri != null) 'PRD_DESCRI': s_descri,
      };
}
