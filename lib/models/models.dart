import 'package:flutter/material.dart';

enum TipoMovimiento { gasto, ingreso }
enum TipoCategoria { gasto, ingreso, ambos }
enum EstadoRecurrente { pendiente, capturado, fallado, aplicadoManual }
enum ResultadoNotificacion {
  movimientoCreado,
  duplicadoDescartado,
  devolucionAplicada,
  recurrenteMarcado,
  noReconocida,
  ignorada,
}

class Categoria {
  final int? id;
  final String nombre;
  final int iconoCodePoint;
  final int colorValue;
  final TipoCategoria tipo;

  Categoria({
    this.id,
    required this.nombre,
    required this.iconoCodePoint,
    required this.colorValue,
    this.tipo = TipoCategoria.gasto,
  });

  IconData get icono => IconData(iconoCodePoint, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);

  bool get aceptaGasto => tipo == TipoCategoria.gasto || tipo == TipoCategoria.ambos;
  bool get aceptaIngreso => tipo == TipoCategoria.ingreso || tipo == TipoCategoria.ambos;

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'icono': iconoCodePoint,
        'color': colorValue,
        'tipo': tipo.index,
      };

  factory Categoria.fromMap(Map<String, dynamic> m) => Categoria(
        id: m['id'] as int?,
        nombre: m['nombre'] as String,
        iconoCodePoint: m['icono'] as int,
        colorValue: m['color'] as int,
        tipo: TipoCategoria.values[(m['tipo'] as int?) ?? 0],
      );

  Categoria copyWith({
    int? id,
    String? nombre,
    int? iconoCodePoint,
    int? colorValue,
    TipoCategoria? tipo,
  }) =>
      Categoria(
        id: id ?? this.id,
        nombre: nombre ?? this.nombre,
        iconoCodePoint: iconoCodePoint ?? this.iconoCodePoint,
        colorValue: colorValue ?? this.colorValue,
        tipo: tipo ?? this.tipo,
      );
}

class Movimiento {
  final int? id;
  final TipoMovimiento tipo;
  final double importe;
  final int categoriaId;
  final DateTime fecha;
  final String nota;
  final String comercio;
  final String origen; // 'manual' | 'sabadell' | 'recurrente'
  final int? recurrenteId;
  final String? hashOrigen; // para deduplicar notificaciones
  final bool compensado; // si una devolución lo anuló

  Movimiento({
    this.id,
    required this.tipo,
    required this.importe,
    required this.categoriaId,
    required this.fecha,
    this.nota = '',
    this.comercio = '',
    this.origen = 'manual',
    this.recurrenteId,
    this.hashOrigen,
    this.compensado = false,
  });

  bool get esGasto => tipo == TipoMovimiento.gasto;
  bool get esIngreso => tipo == TipoMovimiento.ingreso;

  double get importeSigno => esGasto ? -importe : importe;

  Map<String, dynamic> toMap() => {
        'id': id,
        'tipo': tipo.index,
        'importe': importe,
        'categoria_id': categoriaId,
        'fecha': fecha.toIso8601String(),
        'nota': nota,
        'comercio': comercio,
        'origen': origen,
        'recurrente_id': recurrenteId,
        'hash_origen': hashOrigen,
        'compensado': compensado ? 1 : 0,
      };

  factory Movimiento.fromMap(Map<String, dynamic> m) => Movimiento(
        id: m['id'] as int?,
        tipo: TipoMovimiento.values[(m['tipo'] as int?) ?? 0],
        importe: (m['importe'] as num).toDouble(),
        categoriaId: m['categoria_id'] as int,
        fecha: DateTime.parse(m['fecha'] as String),
        nota: (m['nota'] as String?) ?? '',
        comercio: (m['comercio'] as String?) ?? '',
        origen: (m['origen'] as String?) ?? 'manual',
        recurrenteId: m['recurrente_id'] as int?,
        hashOrigen: m['hash_origen'] as String?,
        compensado: ((m['compensado'] as int?) ?? 0) == 1,
      );

  Movimiento copyWith({
    int? id,
    TipoMovimiento? tipo,
    double? importe,
    int? categoriaId,
    DateTime? fecha,
    String? nota,
    String? comercio,
    String? origen,
    int? recurrenteId,
    String? hashOrigen,
    bool? compensado,
  }) =>
      Movimiento(
        id: id ?? this.id,
        tipo: tipo ?? this.tipo,
        importe: importe ?? this.importe,
        categoriaId: categoriaId ?? this.categoriaId,
        fecha: fecha ?? this.fecha,
        nota: nota ?? this.nota,
        comercio: comercio ?? this.comercio,
        origen: origen ?? this.origen,
        recurrenteId: recurrenteId ?? this.recurrenteId,
        hashOrigen: hashOrigen ?? this.hashOrigen,
        compensado: compensado ?? this.compensado,
      );
}

class Recurrente {
  final int? id;
  final String concepto;
  final double importe;
  final int categoriaId;
  final int diaMes;
  final bool activo;
  final String? palabrasCruce; // términos que usa el parser para identificar

  Recurrente({
    this.id,
    required this.concepto,
    required this.importe,
    required this.categoriaId,
    required this.diaMes,
    this.activo = true,
    this.palabrasCruce,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'concepto': concepto,
        'importe': importe,
        'categoria_id': categoriaId,
        'dia_mes': diaMes,
        'activo': activo ? 1 : 0,
        'palabras_cruce': palabrasCruce,
      };

  factory Recurrente.fromMap(Map<String, dynamic> m) => Recurrente(
        id: m['id'] as int?,
        concepto: m['concepto'] as String,
        importe: (m['importe'] as num).toDouble(),
        categoriaId: m['categoria_id'] as int,
        diaMes: m['dia_mes'] as int,
        activo: (m['activo'] as int) == 1,
        palabrasCruce: m['palabras_cruce'] as String?,
      );
}

class Presupuesto {
  final int? id;
  final int? categoriaId; // null = presupuesto global
  final double limite;
  final bool esGlobal;

  Presupuesto({
    this.id,
    this.categoriaId,
    required this.limite,
    this.esGlobal = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'categoria_id': categoriaId,
        'limite': limite,
        'es_global': esGlobal ? 1 : 0,
      };

  factory Presupuesto.fromMap(Map<String, dynamic> m) => Presupuesto(
        id: m['id'] as int?,
        categoriaId: m['categoria_id'] as int?,
        limite: (m['limite'] as num).toDouble(),
        esGlobal: ((m['es_global'] as int?) ?? 0) == 1,
      );
}

class ReglaCategoria {
  final int? id;
  final String patron; // texto a buscar en comercio (case-insensitive)
  final int categoriaId;
  final int vecesUsada;
  final DateTime creada;

  ReglaCategoria({
    this.id,
    required this.patron,
    required this.categoriaId,
    this.vecesUsada = 0,
    required this.creada,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'patron': patron,
        'categoria_id': categoriaId,
        'veces_usada': vecesUsada,
        'creada': creada.toIso8601String(),
      };

  factory ReglaCategoria.fromMap(Map<String, dynamic> m) => ReglaCategoria(
        id: m['id'] as int?,
        patron: m['patron'] as String,
        categoriaId: m['categoria_id'] as int,
        vecesUsada: (m['veces_usada'] as int?) ?? 0,
        creada: DateTime.parse(m['creada'] as String),
      );
}

class LogNotificacion {
  final int? id;
  final DateTime recibida;
  final String textoOriginal;
  final ResultadoNotificacion resultado;
  final String? detalle; // explicación de qué pasó
  final int? movimientoId;
  final String? hashContenido;

  LogNotificacion({
    this.id,
    required this.recibida,
    required this.textoOriginal,
    required this.resultado,
    this.detalle,
    this.movimientoId,
    this.hashContenido,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'recibida': recibida.toIso8601String(),
        'texto': textoOriginal,
        'resultado': resultado.index,
        'detalle': detalle,
        'movimiento_id': movimientoId,
        'hash_contenido': hashContenido,
      };

  factory LogNotificacion.fromMap(Map<String, dynamic> m) => LogNotificacion(
        id: m['id'] as int?,
        recibida: DateTime.parse(m['recibida'] as String),
        textoOriginal: m['texto'] as String,
        resultado: ResultadoNotificacion.values[m['resultado'] as int],
        detalle: m['detalle'] as String?,
        movimientoId: m['movimiento_id'] as int?,
        hashContenido: m['hash_contenido'] as String?,
      );
}

class Meta {
  final int? id;
  final String nombre;
  final double importeObjetivo;
  final double importeAhorrado; // se actualiza manualmente o con aportaciones
  final DateTime fechaObjetivo;
  final int iconoCodePoint;
  final int colorValue;
  final bool activa;

  Meta({
    this.id,
    required this.nombre,
    required this.importeObjetivo,
    this.importeAhorrado = 0,
    required this.fechaObjetivo,
    required this.iconoCodePoint,
    required this.colorValue,
    this.activa = true,
  });

  IconData get icono => IconData(iconoCodePoint, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);
  double get progreso =>
      importeObjetivo > 0 ? (importeAhorrado / importeObjetivo).clamp(0, 1) : 0;
  double get restante => (importeObjetivo - importeAhorrado).clamp(0, double.infinity);

  int get diasRestantes {
    final ahora = DateTime.now();
    return fechaObjetivo.difference(DateTime(ahora.year, ahora.month, ahora.day)).inDays;
  }

  double get mensualidadNecesaria {
    final meses = (diasRestantes / 30).ceil();
    if (meses <= 0) return restante;
    return restante / meses;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'importe_objetivo': importeObjetivo,
        'importe_ahorrado': importeAhorrado,
        'fecha_objetivo': fechaObjetivo.toIso8601String(),
        'icono': iconoCodePoint,
        'color': colorValue,
        'activa': activa ? 1 : 0,
      };

  factory Meta.fromMap(Map<String, dynamic> m) => Meta(
        id: m['id'] as int?,
        nombre: m['nombre'] as String,
        importeObjetivo: (m['importe_objetivo'] as num).toDouble(),
        importeAhorrado: (m['importe_ahorrado'] as num?)?.toDouble() ?? 0,
        fechaObjetivo: DateTime.parse(m['fecha_objetivo'] as String),
        iconoCodePoint: m['icono'] as int,
        colorValue: m['color'] as int,
        activa: ((m['activa'] as int?) ?? 1) == 1,
      );
}
