import 'package:flutter/material.dart';
import '../db/db.dart';
import '../insights/motor_insights.dart';
import '../models/models.dart';
import '../utils/format.dart';

class InicioScreen extends StatefulWidget {
  final VoidCallback onCambio;
  const InicioScreen({super.key, required this.onCambio});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<_Datos> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _cargar();
  }

  Future<_Datos> _cargar() async {
    final cats = await DB.instance.getCategorias();
    final mov = await DB.instance.getMovimientosDelMes(_mes);
    final totales = await DB.instance.totalGastosPorCategoriaMes(_mes);
    final presup = await DB.instance.getPresupuestos();
    final global = await DB.instance.getPresupuestoGlobal();
    final ig = await DB.instance.totalIngresosGastosMes(_mes);
    // Insights solo del mes actual
    List<Insight> insights = [];
    final ahora = DateTime.now();
    if (_mes.year == ahora.year && _mes.month == ahora.month) {
      insights = await MotorInsights.instance.generarInsights();
    }
    return _Datos(cats, mov, totales, presup, global, ig, insights);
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
        final balance = d.ingresosGastos.ingresos - d.ingresosGastos.gastos;

        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _futuro = _cargar());
            await _futuro;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              _cabeceraMes(theme),
              const SizedBox(height: 20),
              _tarjetaBalance(theme, d, balance),
              const SizedBox(height: 16),
              if (d.presupuestoGlobal != null)
                _tarjetaPresupuestoGlobal(theme, d),
              if (d.insights.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Para ti',
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 16)),
                const SizedBox(height: 10),
                ...d.insights.take(3).map((i) => _tarjetaInsight(theme, i)),
              ],
              const SizedBox(height: 24),
              Text('Por categoría',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 16)),
              const SizedBox(height: 12),
              if (d.totales.isEmpty)
                _vacio(theme, 'Aún no hay gastos este mes')
              else
                ..._listaCategorias(theme, d),
              const SizedBox(height: 24),
              Text('Últimos movimientos',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 16)),
              const SizedBox(height: 12),
              if (d.movimientos.isEmpty)
                _vacio(theme, 'Sin movimientos todavía')
              else
                ...d.movimientos.take(5).map((m) => _filaMovimiento(theme, m, d.cats)),
            ],
          ),
        );
      },
    );
  }

  Widget _cabeceraMes(ThemeData theme) {
    return Row(
      children: [
        IconButton(
            onPressed: () => _cambiarMes(-1),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: Center(
            child: Text(nombreMes(_mes),
                style: theme.textTheme.headlineMedium?.copyWith(fontSize: 22)),
          ),
        ),
        IconButton(
            onPressed: () => _cambiarMes(1),
            icon: const Icon(Icons.chevron_right)),
      ],
    );
  }

  Widget _tarjetaBalance(ThemeData theme, _Datos d, double balance) {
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
          Text('Balance del mes', style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            '${balance >= 0 ? '+' : ''}${formatoEuro.format(balance)}',
            style: theme.textTheme.displayLarge?.copyWith(
              fontSize: 36,
              color: balance >= 0
                  ? theme.colorScheme.primary
                  : theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _mini(
                    theme,
                    'Ingresos',
                    d.ingresosGastos.ingresos,
                    Icons.arrow_downward,
                    const Color(0xFF7A8C62)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _mini(
                    theme,
                    'Gastos',
                    d.ingresosGastos.gastos,
                    Icons.arrow_upward,
                    const Color(0xFFB4656F)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(ThemeData theme, String label, double importe, IconData icon,
      Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(label,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: color, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 4),
          Text(formatoEuro.format(importe),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _tarjetaPresupuestoGlobal(ThemeData theme, _Datos d) {
    final limite = d.presupuestoGlobal!.limite;
    final gastado = d.ingresosGastos.gastos;
    final ratio = limite > 0 ? (gastado / limite).clamp(0.0, 1.2) : 0.0;
    final superado = gastado > limite;
    final cercano = ratio >= 0.8 && !superado;

    Color color = theme.colorScheme.primary;
    if (superado) color = theme.colorScheme.error;
    else if (cercano) color = const Color(0xFFD9A05B);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Presupuesto global',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w500)),
              Text(
                superado
                    ? 'Superado ${formatoEuro.format(gastado - limite)}'
                    : '${(ratio * 100).toStringAsFixed(0)}%',
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio > 1 ? 1 : ratio,
              minHeight: 10,
              backgroundColor:
                  theme.colorScheme.onSurface.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 6),
          Text('${formatoEuro.format(gastado)} de ${formatoEuro.format(limite)}',
              style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _tarjetaInsight(ThemeData theme, Insight i) {
    Color bg;
    IconData icon;
    Color fg;
    switch (i.tipo) {
      case TipoInsight.alerta:
        bg = theme.colorScheme.error.withValues(alpha: 0.1);
        icon = Icons.warning_amber;
        fg = theme.colorScheme.error;
        break;
      case TipoInsight.logro:
        bg = const Color(0xFF7A8C62).withValues(alpha: 0.12);
        icon = Icons.check_circle_outline;
        fg = const Color(0xFF5C6B48);
        break;
      case TipoInsight.sugerencia:
        bg = const Color(0xFFD9A05B).withValues(alpha: 0.12);
        icon = Icons.lightbulb_outline;
        fg = const Color(0xFFB07A3A);
        break;
      case TipoInsight.informativo:
        bg = theme.colorScheme.primary.withValues(alpha: 0.08);
        icon = Icons.info_outline;
        fg = theme.colorScheme.primary;
        break;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.titulo,
                    style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: fg)),
                const SizedBox(height: 4),
                Text(i.mensaje,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontSize: 13, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _listaCategorias(ThemeData theme, _Datos d) {
    final entradas = d.totales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final presupMap = {
      for (final p in d.presupuestos.where((p) => !p.esGlobal))
        p.categoriaId: p.limite
    };
    final total = entradas.fold<double>(0, (s, e) => s + e.value);

    return entradas.take(6).map((e) {
      final cat = d.cats.firstWhere(
        (c) => c.id == e.key,
        orElse: () => Categoria(
          nombre: 'Sin categoría',
          iconoCodePoint: Icons.help_outline.codePoint,
          colorValue: 0xFF9CA3AF,
        ),
      );
      final limite = presupMap[e.key];
      final pct = total > 0 ? (e.value / total) : 0.0;
      final superado = limite != null && e.value > limite;

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: cat.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(cat.icono, color: cat.color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cat.nombre,
                      style:
                          theme.textTheme.titleMedium?.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    limite != null
                        ? '${formatoEuro.format(e.value)} de ${formatoEuro.format(limite)}'
                        : '${(pct * 100).toStringAsFixed(0)}% del total',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: superado ? theme.colorScheme.error : null,
                    ),
                  ),
                ],
              ),
            ),
            Text(formatoEuro.format(e.value),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }).toList();
  }

  Widget _filaMovimiento(ThemeData theme, Movimiento m, List<Categoria> cats) {
    final cat = cats.firstWhere(
      (c) => c.id == m.categoriaId,
      orElse: () => Categoria(
        nombre: 'Sin categoría',
        iconoCodePoint: Icons.help_outline.codePoint,
        colorValue: 0xFF9CA3AF,
      ),
    );
    final titulo = m.comercio.isNotEmpty
        ? m.comercio
        : (m.nota.isNotEmpty ? m.nota : cat.nombre);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Icon(
            m.esIngreso ? Icons.arrow_downward : cat.icono,
            color: m.esIngreso ? const Color(0xFF7A8C62) : cat.color,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      decoration:
                          m.compensado ? TextDecoration.lineThrough : null,
                    )),
                Text(
                  [
                    formatoFechaCorta.format(m.fecha),
                    if (m.origen == 'sabadell') 'Sabadell',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '${m.esIngreso ? '+' : '-'}${formatoEuro.format(m.importe)}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: m.esIngreso ? const Color(0xFF5C6B48) : null,
              decoration: m.compensado ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vacio(ThemeData theme, String texto) {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Text(texto,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 14)),
    );
  }
}

class _Datos {
  final List<Categoria> cats;
  final List<Movimiento> movimientos;
  final Map<int, double> totales;
  final List<Presupuesto> presupuestos;
  final Presupuesto? presupuestoGlobal;
  final ({double ingresos, double gastos}) ingresosGastos;
  final List<Insight> insights;
  _Datos(this.cats, this.movimientos, this.totales, this.presupuestos,
      this.presupuestoGlobal, this.ingresosGastos, this.insights);
}
