// Servicio central que procesa notificaciones del Sabadell.
// Lógica:
//   1. Parsea
//   2. Si es compra Bizum con comercio truncado, espera 30s por si llega el "No dejes..." complementario
//   3. Deduplica por hash (mismo importe + comercio + fecha/hora)
//   4. Si es devolución, busca compra reciente del mismo comercio y la compensa
//   5. Si encaja con un recurrente del mes, marca el recurrente como capturado (sin duplicar gasto)
//   6. Aplica regla de auto-categorización por comercio
//   7. Crea el movimiento
//   8. Registra en log_notificaciones
//   9. Si no había categoría conocida, envía notificación interna pidiendo categorizar

import 'dart:async';
import '../db/db.dart';
import '../models/models.dart';
import '../parser/parser_sabadell.dart';

class ResultadoProcesado {
  final bool creado;
  final Movimiento? movimiento;
  final ResultadoNotificacion resultado;
  final String detalle;
  final LogNotificacion log;

  ResultadoProcesado({
    required this.creado,
    this.movimiento,
    required this.resultado,
    required this.detalle,
    required this.log,
  });
}

class ServicioMovimientos {
  ServicioMovimientos._();
  static final ServicioMovimientos instance = ServicioMovimientos._();

  // Buffer temporal para cruzar compras Bizum con recordatorios "No dejes..."
  final _pendientesBizum = <_PendienteBizum>[];

  // Categoría "Sin clasificar" - se crea si no existe
  int? _idSinClasificar;

  Future<int> _getIdSinClasificar() async {
    if (_idSinClasificar != null) return _idSinClasificar!;
    final cats = await DB.instance.getCategorias();
    final existente = cats.where((c) => c.nombre == 'Sin clasificar').toList();
    if (existente.isNotEmpty) {
      _idSinClasificar = existente.first.id;
      return _idSinClasificar!;
    }
    _idSinClasificar = await DB.instance.addCategoria(Categoria(
      nombre: 'Sin clasificar',
      iconoCodePoint: 0xe148, // help_outline
      colorValue: 0xFF9CA3AF,
      tipo: TipoCategoria.ambos,
    ));
    return _idSinClasificar!;
  }

  /// Procesa un texto de notificación del Sabadell.
  Future<ResultadoProcesado> procesar(String texto) async {
    final parse = ParserSabadell.parsear(texto);
    final ahora = DateTime.now();

    // Caso "No dejes tu compra a medias": puede completar una compra Bizum reciente
    if (parse.tipo == TipoParseo.ignorado) {
      final comercio = ParserSabadell.extraerComercioDeRecordatorio(texto);
      if (comercio != null) {
        await _completarBizumPendiente(comercio);
      }
      final log = LogNotificacion(
        recibida: ahora,
        textoOriginal: texto,
        resultado: ResultadoNotificacion.ignorada,
        detalle: parse.motivoIgnorado ?? 'Notificación sin valor económico',
      );
      final id = await DB.instance.addLog(log);
      return ResultadoProcesado(
        creado: false,
        resultado: ResultadoNotificacion.ignorada,
        detalle: log.detalle!,
        log: log,
      );
    }

    if (parse.tipo == TipoParseo.desconocido) {
      final log = LogNotificacion(
        recibida: ahora,
        textoOriginal: texto,
        resultado: ResultadoNotificacion.noReconocida,
        detalle: 'Formato no reconocido por el parser',
      );
      await DB.instance.addLog(log);
      return ResultadoProcesado(
        creado: false,
        resultado: ResultadoNotificacion.noReconocida,
        detalle: log.detalle!,
        log: log,
      );
    }

    // Compra Bizum con comercio truncado -> esperamos el complementario
    final comercioTruncado =
        parse.tipo == TipoParseo.compraBizum && _pareceTruncado(parse.comercio);
    if (comercioTruncado) {
      final pendiente = _PendienteBizum(
        importe: parse.importe!,
        prefijoComercio: parse.comercio!,
        textoOriginal: texto,
        momento: ahora,
        completer: Completer<ResultadoProcesado>(),
      );
      _pendientesBizum.add(pendiente);
      // Lo resolvemos en 30s máximo; si no llega el complementario, lo creamos con lo que tenemos
      Future.delayed(const Duration(seconds: 30), () async {
        if (_pendientesBizum.remove(pendiente)) {
          final r = await _crearMovimiento(parse, texto);
          if (!pendiente.completer.isCompleted) {
            pendiente.completer.complete(r);
          }
        }
      });
      return pendiente.completer.future;
    }

    return _crearMovimiento(parse, texto);
  }

  Future<ResultadoProcesado> _crearMovimiento(
      ResultadoParser parse, String textoOriginal) async {
    final fecha = parse.fecha ?? DateTime.now();
    final hash = ParserSabadell.generarHash(parse.importe!, parse.comercio!, fecha);

    // Deduplicación
    final existe = await DB.instance.existeMovimientoPorHash(hash);
    if (existe) {
      final log = LogNotificacion(
        recibida: DateTime.now(),
        textoOriginal: textoOriginal,
        resultado: ResultadoNotificacion.duplicadoDescartado,
        detalle: 'Duplicado: ya hay un movimiento con mismo importe, comercio y fecha',
        hashContenido: hash,
      );
      await DB.instance.addLog(log);
      return ResultadoProcesado(
        creado: false,
        resultado: ResultadoNotificacion.duplicadoDescartado,
        detalle: log.detalle!,
        log: log,
      );
    }

    // Devolución: buscar compra reciente del mismo comercio (últimos 60 días)
    if (parse.esDevolucion) {
      final compensado = await _intentarCompensarDevolucion(parse);
      if (compensado != null) {
        // Creamos un ingreso por la devolución + marcamos el gasto original
        final catId = await _categoriaParaComercio(parse.comercio!, TipoMovimiento.ingreso);
        final movimiento = Movimiento(
          tipo: TipoMovimiento.ingreso,
          importe: parse.importe!,
          categoriaId: catId,
          fecha: fecha,
          comercio: parse.comercio!,
          nota: 'Devolución de ${parse.comercio}',
          origen: 'sabadell',
          hashOrigen: hash,
        );
        final movId = await DB.instance.addMovimiento(movimiento);
        await DB.instance.marcarCompensado(compensado.id!);
        final log = LogNotificacion(
          recibida: DateTime.now(),
          textoOriginal: textoOriginal,
          resultado: ResultadoNotificacion.devolucionAplicada,
          detalle: 'Devolución de ${parse.importe!.toStringAsFixed(2)}€ en '
              '${parse.comercio} compensa gasto #${compensado.id}',
          movimientoId: movId,
          hashContenido: hash,
        );
        await DB.instance.addLog(log);
        return ResultadoProcesado(
          creado: true,
          movimiento: movimiento.copyWith(id: movId),
          resultado: ResultadoNotificacion.devolucionAplicada,
          detalle: log.detalle!,
          log: log,
        );
      }
      // Si no encontramos el gasto original, igual lo registramos como ingreso normal
    }

    // Cruce con recurrentes: ¿coincide con alguno activo del mes actual?
    final recurrente = await _buscarRecurrenteCoincidente(parse);
    if (recurrente != null && parse.movimiento == TipoMovimiento.gasto) {
      // Marcamos el recurrente como capturado en este mes, pero el movimiento se crea igualmente
      // con referencia al recurrente (para la pantalla de previsión)
      final catId = await _categoriaParaComercio(parse.comercio!, parse.movimiento!);
      final movimiento = Movimiento(
        tipo: parse.movimiento!,
        importe: parse.importe!,
        categoriaId: recurrente.categoriaId, // usamos categoría del recurrente
        fecha: fecha,
        comercio: parse.comercio!,
        nota: recurrente.concepto,
        origen: 'sabadell',
        recurrenteId: recurrente.id,
        hashOrigen: hash,
      );
      final movId = await DB.instance.addMovimiento(movimiento);
      final log = LogNotificacion(
        recibida: DateTime.now(),
        textoOriginal: textoOriginal,
        resultado: ResultadoNotificacion.recurrenteMarcado,
        detalle: 'Cobro asociado al recurrente "${recurrente.concepto}"',
        movimientoId: movId,
        hashContenido: hash,
      );
      await DB.instance.addLog(log);
      return ResultadoProcesado(
        creado: true,
        movimiento: movimiento.copyWith(id: movId),
        resultado: ResultadoNotificacion.recurrenteMarcado,
        detalle: log.detalle!,
        log: log,
      );
    }

    // Caso normal: creamos movimiento
    final catId = await _categoriaParaComercio(parse.comercio!, parse.movimiento!);
    final movimiento = Movimiento(
      tipo: parse.movimiento!,
      importe: parse.importe!,
      categoriaId: catId,
      fecha: fecha,
      comercio: parse.comercio!,
      nota: '',
      origen: 'sabadell',
      hashOrigen: hash,
    );
    final movId = await DB.instance.addMovimiento(movimiento);
    final log = LogNotificacion(
      recibida: DateTime.now(),
      textoOriginal: textoOriginal,
      resultado: ResultadoNotificacion.movimientoCreado,
      detalle: 'Movimiento creado (${parse.movimiento!.name})',
      movimientoId: movId,
      hashContenido: hash,
    );
    await DB.instance.addLog(log);
    return ResultadoProcesado(
      creado: true,
      movimiento: movimiento.copyWith(id: movId),
      resultado: ResultadoNotificacion.movimientoCreado,
      detalle: log.detalle!,
      log: log,
    );
  }

  Future<void> _completarBizumPendiente(String comercio) async {
    // El comercio completo lo podemos usar para cualquier pendiente cuyo prefijo coincida
    final prefijoComercio = comercio.toUpperCase();
    final match = _pendientesBizum.where((p) {
      final prefi = p.prefijoComercio.toUpperCase().trim();
      if (prefi.isEmpty) return true; // comercio totalmente vacío
      return prefijoComercio.startsWith(prefi) || prefi.startsWith(prefijoComercio);
    }).toList();
    for (final p in match) {
      _pendientesBizum.remove(p);
      // Reconstruir parse con el comercio completo
      final nuevoParse = ResultadoParser(
        tipo: TipoParseo.compraBizum,
        importe: p.importe,
        comercio: comercio,
        fecha: DateTime.now(),
        movimiento: TipoMovimiento.gasto,
        textoOriginal: p.textoOriginal,
      );
      final r = await _crearMovimiento(nuevoParse, p.textoOriginal);
      if (!p.completer.isCompleted) p.completer.complete(r);
    }
  }

  bool _pareceTruncado(String? comercio) {
    if (comercio == null) return true;
    final c = comercio.trim();
    // Si es muy corto (1-3 letras) o vacío, considerarlo truncado
    return c.isEmpty || c.length <= 3;
  }

  Future<Movimiento?> _intentarCompensarDevolucion(ResultadoParser parse) async {
    final desde = DateTime.now().subtract(const Duration(days: 60));
    final comerciosNorm = ParserSabadell.normalizarComercio(parse.comercio!);
    final candidatos = await DB.instance.buscarGastosPorComercio(comerciosNorm, desde);
    for (final c in candidatos) {
      if (c.compensado) continue;
      // Preferimos match por importe exacto
      if ((c.importe - parse.importe!).abs() < 0.01) return c;
    }
    // Si no hay match exacto, no compensamos (sería especular)
    return null;
  }

  Future<Recurrente?> _buscarRecurrenteCoincidente(ResultadoParser parse) async {
    if (parse.comercio == null) return null;
    final recurrentes = await DB.instance.getRecurrentesActivos();
    final comNorm = ParserSabadell.normalizarComercio(parse.comercio!);
    final ahora = DateTime.now();

    for (final r in recurrentes) {
      // ¿ya lo capturamos este mes?
      final yaCapturado = await DB.instance.recurrenteCapturadoEnMes(
          r.id!, DateTime(ahora.year, ahora.month));
      if (yaCapturado) continue;

      // ¿importe en rango ±20%?
      final diff = (parse.importe! - r.importe).abs() / r.importe;
      if (diff > 0.20) continue;

      // ¿coincide el comercio con concepto o palabras_cruce?
      final palabras = (r.palabrasCruce ?? r.concepto)
          .toUpperCase()
          .split(RegExp(r'[,;\s]+'))
          .where((p) => p.length >= 3);
      for (final p in palabras) {
        if (comNorm.contains(p)) return r;
      }
    }
    return null;
  }

  Future<int> _categoriaParaComercio(String comercio, TipoMovimiento tipo) async {
    final comNorm = ParserSabadell.normalizarComercio(comercio);
    final reglas = await DB.instance.getReglasCategoria();
    // Ordenadas por patrón más largo primero (más específico gana)
    reglas.sort((a, b) => b.patron.length.compareTo(a.patron.length));
    for (final r in reglas) {
      if (comNorm.contains(r.patron.toUpperCase())) {
        await DB.instance.incrementarUsoRegla(r.id!);
        return r.categoriaId;
      }
    }
    return _getIdSinClasificar();
  }

  /// Asocia un comercio a una categoría creando o actualizando la regla.
  Future<void> aprenderCategoria(String comercio, int categoriaId) async {
    final comNorm = ParserSabadell.normalizarComercio(comercio);
    final reglas = await DB.instance.getReglasCategoria();
    final existente = reglas.where((r) => r.patron == comNorm).toList();
    if (existente.isNotEmpty) {
      await DB.instance.actualizarCategoriaRegla(existente.first.id!, categoriaId);
    } else {
      await DB.instance.addRegla(ReglaCategoria(
        patron: comNorm,
        categoriaId: categoriaId,
        creada: DateTime.now(),
      ));
    }
  }
}

class _PendienteBizum {
  final double importe;
  final String prefijoComercio;
  final String textoOriginal;
  final DateTime momento;
  final Completer<ResultadoProcesado> completer;
  _PendienteBizum({
    required this.importe,
    required this.prefijoComercio,
    required this.textoOriginal,
    required this.momento,
    required this.completer,
  });
}
