import 'dart:async';
import 'dart:convert';
import 'dart:io';


class FirebirdException implements Exception {

  final String message;

  FirebirdException(this.message);

  @override
  String toString() => 'FirebirdException: $message';

}


class FirebirdService {

  final String databasePath;
  final String user;
  final String password;
  final String isqlPath;
  final Duration timeout;

  FirebirdService({
    required this.databasePath,
    required this.user,
    required this.password,
    required this.isqlPath,
    this.timeout = const Duration(seconds: 30),
  });

  Future<List<Map<String, dynamic>>> query(String sql) async {
    final script = 'SET LIST ON;\nSET HEADING OFF;\nSET ECHO OFF;\n$sql;\n';
    final output = await _runIsql(script);
    return _parseListOutput(output);
  }

  Future<String> execute(String sql) async {
    final trimmed = sql.trimRight().replaceFirst(RegExp(r';+\s*$'), '');
    final script =
        'SET LIST ON;\nSET HEADING OFF;\nSET ECHO OFF;\n$trimmed;\nCOMMIT;\n';
    return _runIsql(script);
  }

  /// Hito 3 (migraciones): ejecuta un archivo .sql completo (varias
  /// sentencias separadas por ";"). SET BAIL ON corta en el primer error
  /// (sin él, isql sigue corriendo y devuelve exit 0 como si nada);
  /// en Firebird 2.5 cada DDL comitea solo, por eso el migrador respalda
  /// con gbak antes de aplicar nada.
  Future<String> ejecutarArchivo(File oArchivo) async {
    String sScript;
    try {
      sScript = await oArchivo.readAsString(encoding: utf8);
    } on FormatException {
      throw FirebirdException(
        '${oArchivo.path} no está en UTF-8 (EMS guarda en UTF-16: '
        're-guardalo con VS Code → "Guardar con codificación → UTF-8")',
      );
    }
    // BOM UTF-8 (VS Code a veces lo agrega): isql no lo digiere.
    if (sScript.startsWith('\uFEFF')) sScript = sScript.substring(1);
    return _runIsql('SET BAIL ON;\n$sScript\nCOMMIT;\n');
  }

  Future<int> insertReturningId(String sql) async {
    final output = await execute(sql);
    final matches = RegExp(r'(\d+)').allMatches(output).toList();
    if (matches.isEmpty) {
      throw FirebirdException(
          'No se pudo obtener el ID devuelto.\nSalida de isql:\n$output');
    }
    return int.parse(matches.last.group(1)!);
  }

  Future<String> _runIsql(String script) async {
    // CRÍTICO: isql autentica por variables de entorno cuando corre como subprocess desde un usuario distinto al dueño de la DB.
    final process = await Process.start(
      isqlPath,
      ['-q', databasePath],
      environment: {
        'ISC_USER': user,
        'ISC_PASSWORD': password,
      },
    );

    // Latin-1 para el stdin: las columnas de texto son ISO8859_1 (D_NOMBRE_060, D_NOMBRE_030, etc). Si enviamos UTF-8, 'España' viaja como 0xC3 0xB1 (2 bytes) y Firebird, al interpretarlos como Latin-1, guarda dos chars 'Ã±' en lugar 
    // de 'ñ'. Latin-1 mapea 1:1 con la columna. Límite conocido: caracteres fuera de Latin-1 (emoji, chino, €) fallan al codificar; para este dominio (español) no aplica.
    process.stdin.add(latin1.encode(script));
    await process.stdin.close();

    // Latin-1 en vez de UTF-8: los dominios *_NOMBRE_* y *_CODIGO_* son ISO8859_1 en Firebird y devuelven 'Perú', 'Ñandú', etc. como bytes 0xFA, 0xD1 que no son UTF-8 válidos y hacían lanzar FormatException al decoder. 
    // Latin-1 mapea 1:1 cada byte 0-255, nunca falla. El envío (stdin) sigue en UTF-8 por ahora; si en el futuro se insertan caracteres fuera de Latin-1 habrá que revisar ambos lados.
    final stdoutF = process.stdout.transform(latin1.decoder).join();
    final stderrF = process.stderr.transform(latin1.decoder).join();

    String stdout, stderr;
    int exitCode;

    try {
      final results = await Future.wait([stdoutF, stderrF, process.exitCode])
          .timeout(timeout);
      stdout = results[0] as String;
      stderr = results[1] as String;
      exitCode = results[2] as int;
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      throw FirebirdException('Timeout (${timeout.inSeconds}s) ejecutando isql');
    }

    if (exitCode != 0) {
      throw FirebirdException(
          'isql falló (exit $exitCode).\nSTDERR: $stderr\nSTDOUT: $stdout');
    }
    if (stdout.contains('SQLSTATE') || stderr.contains('SQLSTATE')) {
      throw FirebirdException('Error SQL:\n$stdout\n$stderr');
    }
    return stdout;
  }

  List<Map<String, dynamic>> _parseListOutput(String output) {

    final rows = <Map<String, dynamic>>[];
    var current = <String, dynamic>{};

    for (final rawLine in output.split('\n')) {
      final line = rawLine.replaceAll('\r', '');
      if (line.trim().isEmpty) {
        if (current.isNotEmpty) {
          rows.add(current);
          current = {};
        }
        continue;
      }
      if (line.length < 32) continue;
      final name = line.substring(0, 32).trim().toLowerCase();
      if (name.isEmpty) continue;
      final value = line.substring(32).trim();
      current[name] = _parseValue(value);
    }
    if (current.isNotEmpty) rows.add(current);
    return rows;
  }

  dynamic _parseValue(String value) {
    if (value == '<null>' || value == 'NULL' || value.isEmpty) return null;
    // Ceros a la izquierda: son códigos, teléfonos, RUCs o cuentas, NO números. Ej: '021500400' (teléfono) y '01' (código de departamento) deben seguir siendo string. Solo los números sin padding se convierten (IDs, importes).
    if (value.length > 1 && value[0] == '0') return value;
    final n = num.tryParse(value);
    if (n != null) return n;
    return value;
  }

  static String escape(dynamic value) {

    if (value == null) return 'NULL';
    if (value is num) return value.toString();
    if (value is bool) return value ? '1' : '0';
    if (value is DateTime) {
      final iso = value.toIso8601String().replaceFirst('T', ' ');
      return "'${iso.split('.').first}'";
    }
    return "'${value.toString().replaceAll("'", "''")}'";
  }
}
