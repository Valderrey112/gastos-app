// Motor de insights automáticos a partir de los movimientos del usuario.
// Genera observaciones útiles sobre patrones de gasto: comparativas,
// proyecciones, gastos hormiga, suscripciones detectadas, anomalías.

import 'dart:math';
import '../db/db.dart';
import '../models/models.dart';
import '../parser/parser_sabadell.dart';

enum TipoInsight {
  informativo,
  alerta,
  logro,
  sugerencia,
}

class Insight {
  final String titulo;
  final String mensaje;
  final TipoInsight tipo;
  final String? accion; // texto del botón si aplica
  final int prioridad; // mayor = más arriba

  Insight({
    required this.titulo,
    required this.mensaje,
    this.tipo = TipoInsight.informativo,
    this.accion,
    this.prioridad = 0,
  });
}

class SuscripcionDetectada {
  final String comercio;
  final double importeAprox;
  final int ocurrenciasUltimos3Meses;
  final DateTime ultimaCobro;

  SuscripcionDetectada({
    required this.comercio,
    required this.importeAprox,
    required this.ocurrenciasUltimos3Meses,
    required this.ultimaCobro,
  });
}

class ProyeccionMes {
  final double gastadoHastaHoy;
  final double proyeccionFinMes;
  final int diaActual;
  final int diasTotales;
  final double? presupuesto;
  final double? diarioRestante;
  final bool superaraPresupuesto;

  ProyeccionMes({
    required this.gastadoHastaHoy,
    required this.proyeccionFinMes,
    required this.diaActual,
    required this.diasTotales,
    this.presupuesto,
    this.diarioRestante,
    required this.superaraPresupuesto,
  });
}

class ComparativaMes {
  final double gastoActual;
  final double gastoAnterior;
  final double diferencia;
  final double porcentaje;
  final List<({String categoria, double delta})> topSubidas;
  final List<({String categoria, double delta})> topBajadas;

  ComparativaMes({
    required this.gastoActual,
    required this.gastoAnterior,
    required this.diferencia,
    required this.porcentaje,
    required this.topSubidas,
    required this.topBajadas,
  });
}

class GastoHormiga {
  final String comercioOCategoria;
  final double totalMes;
  final int ocurrencias;
  final double importeMedio;

  GastoHormiga({
    required this.comercioOCategoria,
    required this.totalMes,
    required this.ocurrencias,
    required this.importeMedio,
  });
}

class MotorInsights {
  MotorInsights._();
  static final MotorInsights instance = MotorInsights._();

  /// Proyección del mes actual: a ritmo actual, cuánto vamos a gastar.
  Future<ProyeccionMes> proyeccion() async {
    final ahora = DateTime.now();
    final mov = await DB.instance.getMovimientosDelMes(ahora);
    final gasto = mov
        .where((m) => m.esGasto && !m.compensado)
        .fold<double>(0, (s, m) => s + m.importe);
    final diaActual = ahora.day;
    final diasTotales =
        DateTime(ahora.year, ahora.month + 1, 0).day;
    final proyeccion = diaActual > 0
        ? (gasto / diaActual) * diasTotales
        : 0.0;
    final presup = await DB.instance.getPresupuestoGlobal();
    double? diario;
    bool supera = false;
    if (presup != null && presup.limite > 0) {
      final restante = (presup.limite - gasto).clamp(0, double.infinity);
      final diasRestantes = (diasTotales - diaActual + 1).clamp(1, 31);
      diario = restante / diasRestantes;
      supera = proyeccion > presup.limite;
    }
    return ProyeccionMes(
      gastadoHastaHoy: gasto,
      proyeccionFinMes: proyeccion,
      diaActual: diaActual,
      diasTotales: diasTotales,
      presupuesto: presup?.limite,
      diarioRestante: diario,
      superaraPresupuesto: supera,
    );
  }

  /// Compara el mes actual con el anterior.
  Future<ComparativaMes> comparativa() async {
    final ahora = DateTime.now();
    final mesActual = DateTime(ahora.year, ahora.month);
    final mesAnterior = DateTime(ahora.year, ahora.month - 1);
    final cats = await DB.instance.getCategorias();
    final nombreCat = {for (final c in cats) c.id: c.nombre};

    final movAct = await DB.instance.getMovimientosDelMes(mesActual);
    final movAnt = await DB.instance.getMovimientosDelMes(mesAnterior);

    double totalAct = 0, totalAnt = 0;
    final porCatAct = <int, double>{};
    final porCatAnt = <int, double>{};
    for (final m in movAct) {
      if (!m.esGasto || m.compensado) continue;
      totalAct += m.importe;
      porCatAct[m.categoriaId] = (porCatAct[m.categoriaId] ?? 0) + m.importe;
    }
    for (final m in movAnt) {
      if (!m.esGasto || m.compensado) continue;
      totalAnt += m.importe;
      porCatAnt[m.categoriaId] = (porCatAnt[m.categoriaId] ?? 0) + m.importe;
    }
    final diff = totalAct - totalAnt;
    final pct = totalAnt > 0 ? (diff / totalAnt) * 100 : 0.0;

    final deltas = <({String categoria, double delta})>[];
    final todasCats = {...porCatAct.keys, ...porCatAnt.keys};
    for (final id in todasCats) {
      final d = (porCatAct[id] ?? 0) - (porCatAnt[id] ?? 0);
      if (d.abs() < 1) continue;
      deltas.add((categoria: nombreCat[id] ?? 'Sin nombre', delta: d));
    }
    deltas.sort((a, b) => b.delta.compareTo(a.delta));
    final subidas = deltas.where((e) => e.delta > 0).take(3).toList();
    final bajadas = deltas.where((e) => e.delta < 0).toList()
      ..sort((a, b) => a.delta.compareTo(b.delta));

    return ComparativaMes(
      gastoActual: totalAct,
      gastoAnterior: totalAnt,
      diferencia: diff,
      porcentaje: pct,
      topSubidas: subidas,
      topBajadas: bajadas.take(3).toList(),
    );
  }

  /// Gastos hormiga: micro-gastos (< 5€) repetitivos que suman mucho.
  Future<List<GastoHormiga>> gastosHormiga() async {
    final ahora = DateTime.now();
    final mov = await DB.instance.getMovimientosDelMes(ahora);
    final porComercio = <String, List<Movimiento>>{};
    for (final m in mov) {
      if (!m.esGasto || m.compensado) continue;
      if (m.importe >= 5) continue; // solo "hormiga"
      final key = m.comercio.isNotEmpty
          ? ParserSabadell.normalizarComercio(m.comercio)
          : 'Manual';
      porComercio.putIfAbsent(key, () => []).add(m);
    }
    final resultado = <GastoHormiga>[];
    porComercio.forEach((comercio, lista) {
      if (lista.length < 3) return; // al menos 3 para ser "hormiga"
      final total = lista.fold<double>(0, (s, m) => s + m.importe);
      if (total < 3) return; // descarta ruido
      resultado.add(GastoHormiga(
        comercioOCategoria: comercio,
        totalMes: total,
        ocurrencias: lista.length,
        importeMedio: total / lista.length,
      ));
    });
    resultado.sort((a, b) => b.totalMes.compareTo(a.totalMes));
    return resultado;
  }

  /// Detecta pagos mensuales recurrentes que el usuario NO ha dado de alta como recurrente.
  /// Busca cobros del mismo comercio e importe aproximado en al menos 2 de los últimos 3 meses.
  Future<List<SuscripcionDetectada>> suscripcionesFantasma() async {
    final recurrentes = await DB.instance.getRecurrentes();
    final conceptosRec = recurrentes
        .map((r) => r.concepto.toUpperCase())
        .toSet();

    final ahora = DateTime.now();
    final desde = DateTime(ahora.year, ahora.month - 3, 1);
    final todos = await DB.instance.getTodosMovimientos();
    final ultimos = todos
        .where((m) => m.esGasto && !m.compensado && m.fecha.isAfter(desde))
        .toList();

    // Agrupar por (comercio_normalizado, importe redondeado)
    final grupos = <String, List<Movimiento>>{};
    for (final m in ultimos) {
      if (m.comercio.isEmpty) continue;
      final key =
          '${ParserSabadell.normalizarComercio(m.comercio)}|${m.importe.toStringAsFixed(2)}';
      grupos.putIfAbsent(key, () => []).add(m);
    }

    final resultado = <SuscripcionDetectada>[];
    grupos.forEach((key, lista) {
      if (lista.length < 2) return;
      // Comprobar que son de meses distintos
      final mesesDistintos = lista
          .map((m) => '${m.fecha.year}-${m.fecha.month}')
          .toSet();
      if (mesesDistintos.length < 2) return;
      final comercio = lista.first.comercio;
      // Filtrar los que ya son recurrentes del usuario
      final comNorm = ParserSabadell.normalizarComercio(comercio);
      final yaRegistrado = conceptosRec.any((c) =>
          comNorm.contains(c) || c.contains(comNorm));
      if (yaRegistrado) return;
      lista.sort((a, b) => b.fecha.compareTo(a.fecha));
      resultado.add(SuscripcionDetectada(
        comercio: comercio,
        importeAprox: lista.first.importe,
        ocurrenciasUltimos3Meses: lista.length,
        ultimaCobro: lista.first.fecha,
      ));
    });
    resultado.sort((a, b) => b.importeAprox.compareTo(a.importeAprox));
    return resultado;
  }

  /// Genera una lista ordenada de insights para mostrar en el inicio.
  Future<List<Insight>> generarInsights() async {
    final insights = <Insight>[];
    final ahora = DateTime.now();

    // 1. Proyección del mes
    final proy = await proyeccion();
    if (proy.diaActual >= 5 && proy.gastadoHastaHoy > 0) {
      if (proy.presupuesto != null) {
        if (proy.superaraPresupuesto) {
          final exceso = proy.proyeccionFinMes - proy.presupuesto!;
          insights.add(Insight(
            titulo: 'Ritmo alto este mes',
            mensaje:
                'Al ritmo actual acabarás el mes en ${_eur(proy.proyeccionFinMes)}, '
                '${_eur(exceso)} por encima de tu presupuesto. '
                'Para cumplir, deberías bajar a ${_eur(proy.diarioRestante ?? 0)}/día.',
            tipo: TipoInsight.alerta,
            prioridad: 100,
          ));
        } else if (proy.diaActual >= 15) {
          insights.add(Insight(
            titulo: 'Vas bien este mes',
            mensaje:
                'Proyección fin de mes: ${_eur(proy.proyeccionFinMes)} de '
                '${_eur(proy.presupuesto!)}. Te quedan ${_eur(proy.diarioRestante ?? 0)}/día.',
            tipo: TipoInsight.logro,
            prioridad: 50,
          ));
        }
      } else {
        insights.add(Insight(
          titulo: 'Proyección del mes',
          mensaje:
              'Al ritmo actual gastarás ${_eur(proy.proyeccionFinMes)} este mes.',
          tipo: TipoInsight.informativo,
          prioridad: 30,
        ));
      }
    }

    // 2. Comparativa mes vs mes anterior
    if (ahora.day >= 7) {
      final comp = await comparativa();
      if (comp.gastoAnterior > 0 && comp.diferencia.abs() > 20) {
        final signo = comp.diferencia >= 0 ? '+' : '';
        final topDetalle = comp.topSubidas.isNotEmpty
            ? ' Principalmente en ${comp.topSubidas.first.categoria}.'
            : comp.topBajadas.isNotEmpty
                ? ' Gracias a bajar ${comp.topBajadas.first.categoria}.'
                : '';
        insights.add(Insight(
          titulo: 'Comparativa con el mes pasado',
          mensaje:
              'Llevas ${_eur(comp.diferencia.abs())} $signo${comp.porcentaje.abs().toStringAsFixed(0)}% '
              'que el mes pasado a estas alturas.$topDetalle',
          tipo: comp.diferencia > 0 ? TipoInsight.alerta : TipoInsight.logro,
          prioridad: comp.diferencia > 0 ? 80 : 60,
        ));
      }
    }

    // 3. Gastos hormiga
    final hormigas = await gastosHormiga();
    if (hormigas.isNotEmpty) {
      final top = hormigas.first;
      final totalHormigas = hormigas.fold<double>(0, (s, h) => s + h.totalMes);
      insights.add(Insight(
        titulo: 'Gastos hormiga detectados',
        mensaje:
            'Llevas ${_eur(totalHormigas)} este mes en micro-gastos. '
            'Destaca ${top.comercioOCategoria}: ${top.ocurrencias} compras '
            'de ~${_eur(top.importeMedio)}.',
        tipo: TipoInsight.sugerencia,
        accion: 'Ver detalle',
        prioridad: 70,
      ));
    }

    // 4. Suscripciones fantasma
    final fantasma = await suscripcionesFantasma();
    if (fantasma.isNotEmpty) {
      final top = fantasma.first;
      final totalMensual = fantasma.fold<double>(
          0, (s, f) => s + f.importeAprox);
      final extra = fantasma.length > 1
          ? ' y ${fantasma.length - 1} más (${_eur(totalMensual)}/mes en total)'
          : '';
      insights.add(Insight(
        titulo: 'Suscripciones detectadas',
        mensaje:
            '${top.comercio} te cobra ~${_eur(top.importeAprox)} al mes$extra. '
            '¿Quieres registrarlas como recurrentes?',
        tipo: TipoInsight.sugerencia,
        accion: 'Revisar',
        prioridad: 90,
      ));
    }

    // 5. Rachas buenas
    if (ahora.day <= 3) {
      // Recién empieza el mes, saludo
      insights.add(Insight(
        titulo: 'Nuevo mes',
        mensaje: 'Empieza ${_mes(ahora)}. Registra o captura tus gastos para '
            'ver insights a mitad de mes.',
        tipo: TipoInsight.informativo,
        prioridad: 20,
      ));
    }

    insights.sort((a, b) => b.prioridad.compareTo(a.prioridad));
    return insights;
  }

  String _eur(double v) {
    final abs = v.abs();
    if (abs < 10) return '${v.toStringAsFixed(2).replaceAll('.', ',')} €';
    return '${v.round()} €';
  }

  String _mes(DateTime d) {
    const meses = [
      'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
      'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
    ];
    return meses[d.month - 1];
  }
}
