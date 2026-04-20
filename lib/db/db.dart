import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class DB {
  DB._();
  static final DB instance = DB._();
  static Database? _db;

  Future<Database> get database async {
    _db ??= await _init();
    return _db!;
  }

  Future<Database> _init() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'gastos_v2.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
    );
  }

  Future<void> _onCreate(Database db, int v) async {
    await db.execute('''
      CREATE TABLE categorias (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL UNIQUE,
        icono INTEGER NOT NULL,
        color INTEGER NOT NULL,
        tipo INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE movimientos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tipo INTEGER NOT NULL DEFAULT 0,
        importe REAL NOT NULL,
        categoria_id INTEGER NOT NULL,
        fecha TEXT NOT NULL,
        nota TEXT,
        comercio TEXT,
        origen TEXT NOT NULL DEFAULT 'manual',
        recurrente_id INTEGER,
        hash_origen TEXT,
        compensado INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE RESTRICT,
        FOREIGN KEY (recurrente_id) REFERENCES recurrentes(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_mov_fecha ON movimientos(fecha)');
    await db.execute('CREATE INDEX idx_mov_hash ON movimientos(hash_origen)');
    await db.execute('CREATE INDEX idx_mov_comercio ON movimientos(comercio)');

    await db.execute('''
      CREATE TABLE recurrentes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        concepto TEXT NOT NULL,
        importe REAL NOT NULL,
        categoria_id INTEGER NOT NULL,
        dia_mes INTEGER NOT NULL,
        activo INTEGER NOT NULL DEFAULT 1,
        palabras_cruce TEXT,
        FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE presupuestos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        categoria_id INTEGER UNIQUE,
        limite REAL NOT NULL,
        es_global INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE reglas_categoria (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patron TEXT NOT NULL UNIQUE,
        categoria_id INTEGER NOT NULL,
        veces_usada INTEGER NOT NULL DEFAULT 0,
        creada TEXT NOT NULL,
        FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE log_notificaciones (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recibida TEXT NOT NULL,
        texto TEXT NOT NULL,
        resultado INTEGER NOT NULL,
        detalle TEXT,
        movimiento_id INTEGER,
        hash_contenido TEXT
      )
    ''');
    await db.execute('CREATE INDEX idx_log_fecha ON log_notificaciones(recibida)');

    await db.execute('''
      CREATE TABLE metas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        importe_objetivo REAL NOT NULL,
        importe_ahorrado REAL NOT NULL DEFAULT 0,
        fecha_objetivo TEXT NOT NULL,
        icono INTEGER NOT NULL,
        color INTEGER NOT NULL,
        activa INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // Categorías semilla con tipo
    final catsGasto = [
      {'nombre': 'Alimentación', 'icono': Icons.restaurant.codePoint, 'color': 0xFFD97757, 'tipo': 0},
      {'nombre': 'Hogar', 'icono': Icons.home_outlined.codePoint, 'color': 0xFF7A8C62, 'tipo': 0},
      {'nombre': 'Transporte', 'icono': Icons.directions_car_outlined.codePoint, 'color': 0xFF5B7C99, 'tipo': 0},
      {'nombre': 'Ocio digital', 'icono': Icons.sports_esports_outlined.codePoint, 'color': 0xFF8B6F8E, 'tipo': 0},
      {'nombre': 'Suscripciones', 'icono': Icons.subscriptions_outlined.codePoint, 'color': 0xFFB4656F, 'tipo': 0},
      {'nombre': 'Compras online', 'icono': Icons.shopping_bag_outlined.codePoint, 'color': 0xFFC4756B, 'tipo': 0},
      {'nombre': 'Ropa', 'icono': Icons.checkroom_outlined.codePoint, 'color': 0xFFA68B5B, 'tipo': 0},
      {'nombre': 'Salud', 'icono': Icons.favorite_outline.codePoint, 'color': 0xFFC4756B, 'tipo': 0},
      {'nombre': 'Facturas', 'icono': Icons.receipt_long_outlined.codePoint, 'color': 0xFF6B7280, 'tipo': 0},
      {'nombre': 'Mascotas', 'icono': Icons.pets_outlined.codePoint, 'color': 0xFFA68B5B, 'tipo': 0},
      {'nombre': 'Otros gastos', 'icono': Icons.more_horiz.codePoint, 'color': 0xFF9CA3AF, 'tipo': 0},
    ];
    final catsIngreso = [
      {'nombre': 'Nómina', 'icono': Icons.work_outline.codePoint, 'color': 0xFF5C6B48, 'tipo': 1},
      {'nombre': 'Bizum recibido', 'icono': Icons.arrow_downward.codePoint, 'color': 0xFF7A8C62, 'tipo': 1},
      {'nombre': 'Devoluciones', 'icono': Icons.undo.codePoint, 'color': 0xFF7C8DA6, 'tipo': 1},
      {'nombre': 'Otros ingresos', 'icono': Icons.savings_outlined.codePoint, 'color': 0xFF9CA3AF, 'tipo': 1},
    ];
    for (final c in [...catsGasto, ...catsIngreso]) {
      await db.insert('categorias', c);
    }

    // Reglas de auto-categorización basadas en el patrón de gasto real del usuario
    final cats = await db.query('categorias');
    int idDe(String nombre) => (cats.firstWhere((c) => c['nombre'] == nombre)['id']) as int;

    final reglasSemilla = [
      // Ocio digital
      ('STEAM', idDe('Ocio digital')),
      ('SUPERCELL', idDe('Ocio digital')),
      ('GOOGLE PLAY', idDe('Ocio digital')),
      // Suscripciones
      ('SPOTIFY', idDe('Suscripciones')),
      ('YOUTUBE', idDe('Suscripciones')),
      ('AMAZON PRIME', idDe('Suscripciones')),
      ('CLAUDE', idDe('Suscripciones')),
      ('ANTHROPIC', idDe('Suscripciones')),
      ('NETFLIX', idDe('Suscripciones')),
      ('HBO', idDe('Suscripciones')),
      ('DISNEY', idDe('Suscripciones')),
      // Alimentación
      ('MERCADONA', idDe('Alimentación')),
      ('CARREFOUR', idDe('Alimentación')),
      ('LIDL', idDe('Alimentación')),
      ('DIA', idDe('Alimentación')),
      ('ALCAMPO', idDe('Alimentación')),
      ('EROSKI', idDe('Alimentación')),
      ('CASA DE LAS GOLOSINAS', idDe('Alimentación')),
      // Transporte
      ('TELPARK', idDe('Transporte')),
      ('REPSOL', idDe('Transporte')),
      ('CEPSA', idDe('Transporte')),
      ('E.S.', idDe('Transporte')), // estaciones de servicio
      ('RENFE', idDe('Transporte')),
      ('ALSA', idDe('Transporte')),
      // Hogar
      ('LEROY MERLIN', idDe('Hogar')),
      ('IKEA', idDe('Hogar')),
      ('MEDIA MARKT', idDe('Hogar')),
      // Compras online
      ('AMAZON', idDe('Compras online')),
      // Ropa
      ('MAYORAL', idDe('Ropa')),
      ('ZARA', idDe('Ropa')),
      // Facturas
      ('AYTO', idDe('Facturas')),
      ('IBERDROLA', idDe('Facturas')),
      ('ENDESA', idDe('Facturas')),
      ('MOVISTAR', idDe('Facturas')),
      ('VODAFONE', idDe('Facturas')),
      ('ORANGE', idDe('Facturas')),
      ('MASMOVIL', idDe('Facturas')),
      // Ingresos
      ('DEVOLUCION', idDe('Devoluciones')),
    ];
    final ahora = DateTime.now().toIso8601String();
    for (final (patron, catId) in reglasSemilla) {
      await db.insert('reglas_categoria', {
        'patron': patron,
        'categoria_id': catId,
        'veces_usada': 0,
        'creada': ahora,
      });
    }
  }

  // ---------- Categorías ----------
  Future<List<Categoria>> getCategorias() async {
    final d = await database;
    final rows = await d.query('categorias', orderBy: 'tipo ASC, nombre ASC');
    return rows.map(Categoria.fromMap).toList();
  }

  Future<List<Categoria>> getCategoriasPorTipo(TipoMovimiento tipo) async {
    final cats = await getCategorias();
    if (tipo == TipoMovimiento.gasto) {
      return cats.where((c) => c.aceptaGasto).toList();
    }
    return cats.where((c) => c.aceptaIngreso).toList();
  }

  Future<int> addCategoria(Categoria c) async {
    final d = await database;
    return d.insert('categorias', c.toMap()..remove('id'));
  }

  Future<int> updateCategoria(Categoria c) async {
    final d = await database;
    return d.update('categorias', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  Future<int> deleteCategoria(int id) async {
    final d = await database;
    return d.delete('categorias', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Movimientos ----------
  Future<int> addMovimiento(Movimiento m) async {
    final d = await database;
    return d.insert('movimientos', m.toMap()..remove('id'));
  }

  Future<int> updateMovimiento(Movimiento m) async {
    final d = await database;
    return d.update('movimientos', m.toMap(),
        where: 'id = ?', whereArgs: [m.id]);
  }

  Future<int> deleteMovimiento(int id) async {
    final d = await database;
    return d.delete('movimientos', where: 'id = ?', whereArgs: [id]);
  }

  Future<Movimiento?> getMovimiento(int id) async {
    final d = await database;
    final rows = await d.query('movimientos', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Movimiento.fromMap(rows.first);
  }

  Future<bool> existeMovimientoPorHash(String hash) async {
    final d = await database;
    final rows = await d.query('movimientos',
        where: 'hash_origen = ?', whereArgs: [hash], limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> marcarCompensado(int movimientoId) async {
    final d = await database;
    await d.update('movimientos', {'compensado': 1},
        where: 'id = ?', whereArgs: [movimientoId]);
  }

  Future<List<Movimiento>> buscarGastosPorComercio(
      String comercioNormalizado, DateTime desde) async {
    final d = await database;
    final rows = await d.query(
      'movimientos',
      where: 'tipo = 0 AND fecha >= ? AND UPPER(comercio) LIKE ?',
      whereArgs: [desde.toIso8601String(), '%$comercioNormalizado%'],
      orderBy: 'fecha DESC',
    );
    return rows.map(Movimiento.fromMap).toList();
  }

  Future<List<Movimiento>> buscarMovimientos(String consulta) async {
    final d = await database;
    final q = consulta.toLowerCase();
    final rows = await d.rawQuery('''
      SELECT * FROM movimientos
      WHERE LOWER(nota) LIKE ? OR LOWER(comercio) LIKE ?
      ORDER BY fecha DESC
      LIMIT 500
    ''', ['%$q%', '%$q%']);
    return rows.map(Movimiento.fromMap).toList();
  }

  Future<List<Movimiento>> getMovimientosDelMes(DateTime ref) async {
    final d = await database;
    final ini = DateTime(ref.year, ref.month, 1);
    final fin = DateTime(ref.year, ref.month + 1, 1);
    final rows = await d.query(
      'movimientos',
      where: 'fecha >= ? AND fecha < ?',
      whereArgs: [ini.toIso8601String(), fin.toIso8601String()],
      orderBy: 'fecha DESC',
    );
    return rows.map(Movimiento.fromMap).toList();
  }

  Future<List<Movimiento>> getTodosMovimientos({int? limite}) async {
    final d = await database;
    final rows = await d.query('movimientos',
        orderBy: 'fecha DESC', limit: limite);
    return rows.map(Movimiento.fromMap).toList();
  }

  Future<Map<int, double>> totalGastosPorCategoriaMes(DateTime ref) async {
    final d = await database;
    final ini = DateTime(ref.year, ref.month, 1);
    final fin = DateTime(ref.year, ref.month + 1, 1);
    final rows = await d.rawQuery('''
      SELECT categoria_id, SUM(importe) as total
      FROM movimientos
      WHERE tipo = 0 AND compensado = 0 AND fecha >= ? AND fecha < ?
      GROUP BY categoria_id
    ''', [ini.toIso8601String(), fin.toIso8601String()]);
    return {
      for (final r in rows)
        r['categoria_id'] as int: (r['total'] as num).toDouble()
    };
  }

  Future<({double ingresos, double gastos})> totalIngresosGastosMes(
      DateTime ref) async {
    final d = await database;
    final ini = DateTime(ref.year, ref.month, 1);
    final fin = DateTime(ref.year, ref.month + 1, 1);
    final rows = await d.rawQuery('''
      SELECT tipo, SUM(importe) as total
      FROM movimientos
      WHERE compensado = 0 AND fecha >= ? AND fecha < ?
      GROUP BY tipo
    ''', [ini.toIso8601String(), fin.toIso8601String()]);
    double g = 0, i = 0;
    for (final r in rows) {
      final t = r['tipo'] as int;
      final total = (r['total'] as num).toDouble();
      if (t == 0) g = total;
      else i = total;
    }
    return (ingresos: i, gastos: g);
  }

  Future<List<MapEntry<DateTime, ({double ingresos, double gastos})>>>
      totalPorMesUltimos(int meses) async {
    final d = await database;
    final ahora = DateTime.now();
    final desde = DateTime(ahora.year, ahora.month - (meses - 1), 1);
    final rows = await d.query(
      'movimientos',
      where: 'fecha >= ? AND compensado = 0',
      whereArgs: [desde.toIso8601String()],
    );
    final mapG = <String, double>{};
    final mapI = <String, double>{};
    for (final r in rows) {
      final f = DateTime.parse(r['fecha'] as String);
      final key = '${f.year}-${f.month.toString().padLeft(2, '0')}';
      final imp = (r['importe'] as num).toDouble();
      final tipo = r['tipo'] as int;
      if (tipo == 0) {
        mapG[key] = (mapG[key] ?? 0) + imp;
      } else {
        mapI[key] = (mapI[key] ?? 0) + imp;
      }
    }
    final out = <MapEntry<DateTime, ({double ingresos, double gastos})>>[];
    for (int i = 0; i < meses; i++) {
      final dt = DateTime(desde.year, desde.month + i, 1);
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      out.add(MapEntry(dt,
          (ingresos: mapI[key] ?? 0, gastos: mapG[key] ?? 0)));
    }
    return out;
  }

  // ---------- Recurrentes ----------
  Future<List<Recurrente>> getRecurrentes() async {
    final d = await database;
    final rows = await d.query('recurrentes', orderBy: 'dia_mes ASC');
    return rows.map(Recurrente.fromMap).toList();
  }

  Future<List<Recurrente>> getRecurrentesActivos() async {
    final d = await database;
    final rows = await d.query('recurrentes',
        where: 'activo = 1', orderBy: 'dia_mes ASC');
    return rows.map(Recurrente.fromMap).toList();
  }

  Future<int> addRecurrente(Recurrente r) async {
    final d = await database;
    return d.insert('recurrentes', r.toMap()..remove('id'));
  }

  Future<int> updateRecurrente(Recurrente r) async {
    final d = await database;
    return d.update('recurrentes', r.toMap(),
        where: 'id = ?', whereArgs: [r.id]);
  }

  Future<int> deleteRecurrente(int id) async {
    final d = await database;
    return d.delete('recurrentes', where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> recurrenteCapturadoEnMes(int recurrenteId, DateTime mes) async {
    final d = await database;
    final ini = DateTime(mes.year, mes.month, 1);
    final fin = DateTime(mes.year, mes.month + 1, 1);
    final rows = await d.query(
      'movimientos',
      where: 'recurrente_id = ? AND fecha >= ? AND fecha < ?',
      whereArgs: [recurrenteId, ini.toIso8601String(), fin.toIso8601String()],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  // ---------- Presupuestos ----------
  Future<List<Presupuesto>> getPresupuestos() async {
    final d = await database;
    final rows = await d.query('presupuestos');
    return rows.map(Presupuesto.fromMap).toList();
  }

  Future<Presupuesto?> getPresupuestoGlobal() async {
    final d = await database;
    final rows = await d.query('presupuestos',
        where: 'es_global = 1', limit: 1);
    if (rows.isEmpty) return null;
    return Presupuesto.fromMap(rows.first);
  }

  Future<void> setPresupuesto(int categoriaId, double limite) async {
    final d = await database;
    final existing = await d.query('presupuestos',
        where: 'categoria_id = ?', whereArgs: [categoriaId]);
    if (existing.isEmpty) {
      await d.insert('presupuestos',
          {'categoria_id': categoriaId, 'limite': limite, 'es_global': 0});
    } else {
      await d.update('presupuestos', {'limite': limite},
          where: 'categoria_id = ?', whereArgs: [categoriaId]);
    }
  }

  Future<void> setPresupuestoGlobal(double limite) async {
    final d = await database;
    final existing = await d.query('presupuestos', where: 'es_global = 1');
    if (existing.isEmpty) {
      await d.insert('presupuestos',
          {'categoria_id': null, 'limite': limite, 'es_global': 1});
    } else {
      await d.update('presupuestos', {'limite': limite},
          where: 'es_global = 1');
    }
  }

  Future<void> quitarPresupuestoGlobal() async {
    final d = await database;
    await d.delete('presupuestos', where: 'es_global = 1');
  }

  Future<int> deletePresupuesto(int categoriaId) async {
    final d = await database;
    return d.delete('presupuestos',
        where: 'categoria_id = ?', whereArgs: [categoriaId]);
  }

  // ---------- Reglas de categorización ----------
  Future<List<ReglaCategoria>> getReglasCategoria() async {
    final d = await database;
    final rows = await d.query('reglas_categoria', orderBy: 'veces_usada DESC');
    return rows.map(ReglaCategoria.fromMap).toList();
  }

  Future<int> addRegla(ReglaCategoria r) async {
    final d = await database;
    return d.insert('reglas_categoria', r.toMap()..remove('id'));
  }

  Future<void> actualizarCategoriaRegla(int reglaId, int categoriaId) async {
    final d = await database;
    await d.update('reglas_categoria', {'categoria_id': categoriaId},
        where: 'id = ?', whereArgs: [reglaId]);
  }

  Future<void> incrementarUsoRegla(int reglaId) async {
    final d = await database;
    await d.rawUpdate(
        'UPDATE reglas_categoria SET veces_usada = veces_usada + 1 WHERE id = ?',
        [reglaId]);
  }

  Future<int> deleteRegla(int id) async {
    final d = await database;
    return d.delete('reglas_categoria', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Log de notificaciones ----------
  Future<int> addLog(LogNotificacion l) async {
    final d = await database;
    final id = await d.insert('log_notificaciones', l.toMap()..remove('id'));
    // Mantener solo los últimos 500 registros
    await d.rawDelete('''
      DELETE FROM log_notificaciones
      WHERE id NOT IN (
        SELECT id FROM log_notificaciones ORDER BY recibida DESC LIMIT 500
      )
    ''');
    return id;
  }

  Future<List<LogNotificacion>> getLogs({int limite = 100}) async {
    final d = await database;
    final rows = await d.query('log_notificaciones',
        orderBy: 'recibida DESC', limit: limite);
    return rows.map(LogNotificacion.fromMap).toList();
  }

  Future<int> deleteLog(int id) async {
    final d = await database;
    return d.delete('log_notificaciones', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> vaciarLogs() async {
    final d = await database;
    await d.delete('log_notificaciones');
  }

  // ---------- Metas ----------
  Future<List<Meta>> getMetas({bool soloActivas = true}) async {
    final d = await database;
    final rows = await d.query(
      'metas',
      where: soloActivas ? 'activa = 1' : null,
      orderBy: 'fecha_objetivo ASC',
    );
    return rows.map(Meta.fromMap).toList();
  }

  Future<int> addMeta(Meta m) async {
    final d = await database;
    return d.insert('metas', m.toMap()..remove('id'));
  }

  Future<int> updateMeta(Meta m) async {
    final d = await database;
    return d.update('metas', m.toMap(), where: 'id = ?', whereArgs: [m.id]);
  }

  Future<int> deleteMeta(int id) async {
    final d = await database;
    return d.delete('metas', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> aportarAMeta(int metaId, double cantidad) async {
    final d = await database;
    await d.rawUpdate(
        'UPDATE metas SET importe_ahorrado = importe_ahorrado + ? WHERE id = ?',
        [cantidad, metaId]);
  }
}
