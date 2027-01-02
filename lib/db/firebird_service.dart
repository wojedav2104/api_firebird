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
    final script = 'SET LIST ON;\nSET HEADING OFF;\nSET ECHO OFF;\nSET BLOB 1;\n$sql;\n';
    final output = await _runIsql(script);
    return _parseListOutput(output);
  }

  Future<String> execute(String sql) async {
    final trimmed = sql.trimRight().replaceFirst(RegExp(r';+\s*$'), '');
    final script = 'SET LIST ON;\nSET HEADING OFF;\nSET ECHO OFF;\n$trimmed;\nCOMMIT;\n';
    return _runIsql(script);
  }

  /// Ejecuta SQL y devuelve el stdout crudo, sin parsear. Pensado para BLOBs multilínea (RDB$VIEW_SOURCE, RDB$PROCEDURE_SOURCE, RDB$TRIGGER_SOURCE) cuya salida rompe el parser de LIST ON. Con SET LIST OFF + SET BLOB ALL,
  /// el stdout es el contenido literal del BLOB (con sus saltos de línea).
  Future<String> queryRaw(String sql) async {
    final script = 'SET LIST OFF;\nSET HEADING OFF;\nSET ECHO OFF;\n$sql;\n';
    return _runIsql(script);
  }

  Future<String> ejecutarArchivo(File oArchivo) async {
    String sScript;
    try {
      sScript = await oArchivo.readAsString(encoding: utf8);
    } on FormatException {
      throw FirebirdException('${oArchivo.path} no está en UTF-8');
    }
    if (sScript.startsWith('\uFEFF')) sScript = sScript.substring(1);
    return _runIsql('SET BAIL ON;\n$sScript\nCOMMIT;\n');
  }

  Future<int> insertReturningId(String sql) async {
    final output = await execute(sql);
    final matches = RegExp(r'(\d+)').allMatches(output).toList();
    if (matches.isEmpty) {
      throw FirebirdException('No se pudo obtener el ID devuelto.\nSalida de isql:\n$output');
    }
    return int.parse(matches.last.group(1)!);
  }

  Future<String> _runIsql(String script) async {
    final process = await Process.start(
      isqlPath,
      ['-q', databasePath],
      environment: {'ISC_USER': user, 'ISC_PASSWORD': password},
    );
    // Los lectores de stdout/stderr se enganchan ANTES de escribir en stdin y el cierre de stdin NO se espera:
    // si isql llena el buffer del pipe de salida (scripts con mucho SQL o mucha salida) nadie lee stdout, isql se
    // bloquea, deja de consumir stdin y `stdin.close()` no termina nunca (deadlock de pipes; el timeout no corría).
    final stdoutF = process.stdout.transform(latin1.decoder).join();
    final stderrF = process.stderr.transform(latin1.decoder).join();
    final exitF = process.exitCode;
    process.stdin.add(latin1.encode(script));
    unawaited(process.stdin.close().catchError((Object _) {}));
    String stdoutStr, stderrStr;
    int exitCode;
    try {
      final results = await Future.wait([stdoutF, stderrF, exitF]).timeout(timeout);
      stdoutStr = results[0] as String;
      stderrStr = results[1] as String;
      exitCode = results[2] as int;
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      throw FirebirdException('Timeout (${timeout.inSeconds}s) ejecutando isql');
    }
    if (exitCode != 0) {
      throw FirebirdException('isql falló (exit $exitCode).\nSTDERR: $stderrStr\nSTDOUT: $stdoutStr');
    }
    if (stdoutStr.contains('SQLSTATE') || stderrStr.contains('SQLSTATE')) {
      throw FirebirdException('Error SQL:\n$stdoutStr\n$stderrStr');
    }
    return stdoutStr;
  }

  List<Map<String, dynamic>> _parseListOutput(String output) {
    final rows = <Map<String, dynamic>>[];
    var current = <String, dynamic>{};
    String? lastKey;
    const blobKeys = {'view_src', 'proc_src', 'trg_src'};
    for (final rawLine in output.split('\n')) {
      final line = rawLine.replaceAll('\r', '');
      if (line.trim().isEmpty) {
        if (lastKey != null && blobKeys.contains(lastKey)) continue;
        if (current.isNotEmpty) {
          rows.add(current);
          current = {};
          lastKey = null;
        }
        continue;
      }
      if (line.length >= 32) {
        final name = line.substring(0, 32).trim().toLowerCase();
        final enCuerpoBlob = lastKey != null && blobKeys.contains(lastKey) && current.length > 1;
        if (!enCuerpoBlob && name.isNotEmpty && RegExp(r'^[a-z][a-z0-9_$#]*$').hasMatch(name)) {
          final value = line.substring(32).trim();
          current[name] = _parseValue(value);
          lastKey = name;
          continue;
        }
      }
      if (lastKey != null && current.containsKey(lastKey)) {
        final prev = current[lastKey];
        final prevStr = prev == null ? '' : prev.toString();
        final nextStr = line.trimRight();
        if (blobKeys.contains(lastKey) && RegExp(r'^[0-9a-fA-F]+:[0-9a-fA-F]+$').hasMatch(prevStr.trim())) {
          current[lastKey] = nextStr;
        } else {
          current[lastKey] = prevStr.isEmpty ? nextStr : '$prevStr\n$nextStr';
        }
      }
    }
    if (current.isNotEmpty) rows.add(current);
    return rows;
  }

  dynamic _parseValue(String value) {
    if (value == '<null>' || value == 'NULL' || value.isEmpty) return null;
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
