import 'dart:io';
import 'package:api_server/server.dart';


Future<void> main() async {

  final server = await ApiServer().start();

  // SIGINT llega con [CTRL] + [C] en consola; SIGTERM es lo que envía "systemctl stop" (systemd, Type=simple). Con este manejador el servidor cierra con orden en ambos casos.

  Future<void> funcCerrar() async {
    print('Cerrando...');
    await server.close(force: true);
    exit(0);
  }

  ProcessSignal.sigint.watch().listen((_) => funcCerrar());

  ProcessSignal.sigterm.watch().listen((_) => funcCerrar());

}
