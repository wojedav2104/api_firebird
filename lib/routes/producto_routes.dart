import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import '../models/producto.dart';
import '../repositories/producto_repository.dart';

class ProductoRoutes {
  final ProductoRepository repo;
  ProductoRoutes(this.repo);

  Router get router {
    final r = Router();
    r.get('/api/productos', _list);
    r.get('/api/productos/<id>', _getOne);
    r.post('/api/productos', _create);
    r.put('/api/productos/<id>', _update);
    r.delete('/api/productos/<id>', _delete);
    return r;
  }

  Future<Response> _list(Request req) => _wrap(() async {
        final lstItems = await repo.getAll();
        return _json(lstItems.map((miProducto) => miProducto.toJson()).toList());
      });

  Future<Response> _getOne(Request req, String sId) => _wrap(() async {
        final iId = _parseId(sId);
        if (iId == null) return _error(400, 'ID inválido');
        final miProducto = await repo.getById(iId);
        if (miProducto == null) return _error(404, 'Producto no encontrado');
        return _json(miProducto.toJson());
      });

  Future<Response> _create(Request req) => _wrap(() async {
        final miBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
        final miProducto = Producto.fromJson(miBody);
        final iNewId = await repo.create(miProducto);
        return _json({...miProducto.toJson(), 'PRD_IDENTI': iNewId}, iStatus: 201);
      });

  Future<Response> _update(Request req, String sId) => _wrap(() async {
        final iId = _parseId(sId);
        if (iId == null) return _error(400, 'ID inválido');
        final miExistente = await repo.getById(iId);
        if (miExistente == null) return _error(404, 'Producto no encontrado');
        final miBody = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
        await repo.update(iId, Producto.fromJson(miBody));
        return _json({'ok': true});
      });

  Future<Response> _delete(Request req, String sId) => _wrap(() async {
        final iId = _parseId(sId);
        if (iId == null) return _error(400, 'ID inválido');
        final miExistente = await repo.getById(iId);
        if (miExistente == null) return _error(404, 'Producto no encontrado');
        await repo.delete(iId);
        return Response(204);
      });

  int? _parseId(String sId) => int.tryParse(sId);

  Future<Response> _wrap(Future<Response> Function() fnAccion) async {
    try {
      return await fnAccion();
    } catch (e) {
      // El detalle del error va al log del servicio (journalctl -u dart_api ya agrega fecha y hora); al cliente solo
      // un mensaje genérico, para no filtrar SQL, rutas ni stderr hacia internet.
      print('[ERROR] ${e.toString()}');
      return _error(500, 'Error interno del servidor');
    }
  }

  Response _json(dynamic miData, {int iStatus = 200}) => Response(
        iStatus,
        body: jsonEncode(miData),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
      );

  Response _error(int iStatus, String sMsg) => Response(
        iStatus,
        body: jsonEncode({'error': sMsg}),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
      );
}
