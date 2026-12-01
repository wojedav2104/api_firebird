import '../db/firebird_service.dart';
import '../models/producto.dart';

class ProductoRepository {
  final FirebirdService db;
  ProductoRepository(this.db);

  Future<List<Producto>> getAll() async {
    final lstFilas = await db.query(
        'SELECT PRD_IDENTI, PRD_CODIGO, PRD_NOMBRE, PRD_PRECIO, PRD_DESCRI '
        'FROM PRODUCTOS ORDER BY PRD_IDENTI');
    return lstFilas.map(Producto.fromMap).toList();
  }

  Future<Producto?> getById(int iId) async {
    final lstFilas = await db.query(
        'SELECT PRD_IDENTI, PRD_CODIGO, PRD_NOMBRE, PRD_PRECIO, PRD_DESCRI '
        'FROM PRODUCTOS WHERE PRD_IDENTI = $iId');
    if (lstFilas.isEmpty) return null;
    return Producto.fromMap(lstFilas.first);
  }

  Future<int> create(Producto miProducto) async {
    final lstCols = <String>['PRD_CODIGO', 'PRD_NOMBRE', 'PRD_PRECIO'];
    final lstVals = <String>[
      FirebirdService.escape(miProducto.s_codigo),
      FirebirdService.escape(miProducto.s_nombre),
      FirebirdService.escape(miProducto.d_precio),
    ];
    if (miProducto.s_descri != null) {
      lstCols.add('PRD_DESCRI');
      lstVals.add(FirebirdService.escape(miProducto.s_descri));
    }
    final sSql = 'INSERT INTO PRODUCTOS (${lstCols.join(', ')}) '
        'VALUES (${lstVals.join(', ')}) RETURNING PRD_IDENTI';
    return db.insertReturningId(sSql);
  }

  Future<bool> update(int iId, Producto miProducto) async {
    final lstSets = <String>[
      'PRD_CODIGO = ${FirebirdService.escape(miProducto.s_codigo)}',
      'PRD_NOMBRE = ${FirebirdService.escape(miProducto.s_nombre)}',
      'PRD_PRECIO = ${FirebirdService.escape(miProducto.d_precio)}',
    ];
    if (miProducto.s_descri != null) {
      lstSets.add('PRD_DESCRI = ${FirebirdService.escape(miProducto.s_descri)}');
    }
    await db.execute(
        'UPDATE PRODUCTOS SET ${lstSets.join(', ')} WHERE PRD_IDENTI = $iId');
    return true;
  }

  Future<void> delete(int iId) async {
    await db.execute('DELETE FROM PRODUCTOS WHERE PRD_IDENTI = $iId');
  }
}
