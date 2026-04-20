import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key});

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  late Future<_Datos> _futuro;
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _futuro = _cargar();
  }

  Future<_Datos> _cargar() async {
    final cats = await DB.instance.getCategorias();
    final totales = await DB.instance.totalGastosPorCategoriaMes(_mes);
    final historico = await DB.instance.totalPorMesUltimos(6);
    return _Datos(cats, totales, historico);
  }

  void _cambiarMes(int delta) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + delta);
      _futuro = _cargar();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<_Datos>(
      future: _futuro,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final d = snap.data!;
        final total = d.totales.values.fold<double>(0, (s, v) => s + v);

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            Row(
              children: [
                IconButton(
                    onPressed: () => _cambiarMes(-1),
                    icon: const Icon(Icons.chevron_left)),
                Expanded(
                  child: Center(
                    child: Text(nombreMes(_mes),
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontSize: 22)),
                  ),
                ),
                IconButton(
                    onPressed: () => _cambiarMes(1),
                    icon: const Icon(Icons.chevron_right)),
              ],
            ),
            const SizedBox(height: 16),
            _tarjetaPie(theme, d, total),
            const SizedBox(height: 20),
            _tarjetaBarrasIngGas(theme, d),
          ],
        );
      },
    );
  }

  Widget _tarjetaPie(ThemeData theme, _Datos d, double total) {
    if (d.totales.isEmpty) {
      return Container(
        height: 200,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('Sin datos de gastos en este mes',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 14)),
      );
    }

    final entradas = d.totales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final secciones = entradas.map((e) {
      final cat = d.cats.firstWhere(
        (c) => c.id == e.key,
        orElse: () => Categoria(
          nombre: 'Sin categoría',
          iconoCodePoint: Icons.help_outline.codePoint,
          colorValue: 0xFF9CA3AF,
        ),
      );
      final pct = (e.value / total) * 100;
      return PieChartSectionData(
        value: e.value,
        color: cat.color,
        title: pct >= 8 ? '${pct.toStringAsFixed(0)}%' : '',
        radius: 60,
        titleStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Distribución de gastos', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Total: ${formatoEuro.format(total)}',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sections: secciones,
                sectionsSpace: 2,
                centerSpaceRadius: 48,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...entradas.map((e) {
            final cat = d.cats.firstWhere(
              (c) => c.id == e.key,
              orElse: () => Categoria(
                nombre: 'Sin categoría',
                iconoCodePoint: Icons.help_outline.codePoint,
                colorValue: 0xFF9CA3AF,
              ),
            );
            final pct = (e.value / total) * 100;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: cat.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(cat.nombre)),
                  Text('${pct.toStringAsFixed(1)}%',
                      style: theme.textTheme.bodySmall),
                  const SizedBox(width: 12),
                  Text(formatoEuro.format(e.value),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _tarjetaBarrasIngGas(ThemeData theme, _Datos d) {
    final maxVal = d.historico
        .map((e) => [e.value.ingresos, e.value.gastos])
        .expand((v) => v)
        .fold<double>(0, (m, v) => v > m ? v : m);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ingresos vs Gastos · últimos 6 meses',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              _leyenda(theme, const Color(0xFF7A8C62), 'Ingresos'),
              const SizedBox(width: 14),
              _leyenda(theme, const Color(0xFFB4656F), 'Gastos'),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxVal > 0 ? maxVal * 1.2 : 100,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) =>
                        theme.colorScheme.onSurface.withValues(alpha: 0.9),
                    getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                      formatoEuro.format(rod.toY),
                      TextStyle(
                        color: theme.colorScheme.surface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= d.historico.length) {
                          return const SizedBox();
                        }
                        final dt = d.historico[i].key;
                        const m = [
                          'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
                          'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'
                        ];
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(m[dt.month - 1],
                              style: theme.textTheme.bodySmall),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (int i = 0; i < d.historico.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: d.historico[i].value.ingresos,
                          color: const Color(0xFF7A8C62),
                          width: 8,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                        BarChartRodData(
                          toY: d.historico[i].value.gastos,
                          color: const Color(0xFFB4656F),
                          width: 8,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leyenda(ThemeData theme, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Datos {
  final List<Categoria> cats;
  final Map<int, double> totales;
  final List<MapEntry<DateTime, ({double ingresos, double gastos})>> historico;
  _Datos(this.cats, this.totales, this.historico);
}
