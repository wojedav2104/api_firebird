import 'dart:io';
import 'package:api_server/server.dart';

Future<void> main() async {
  final server = await ApiServer().start();
  ProcessSignal.sigint.watch().listen((_) async {
    print('Cerrando...');
    await server.close(force: true);
    exit(0);
  });
}
