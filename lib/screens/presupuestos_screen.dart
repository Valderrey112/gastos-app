import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class PresupuestosScreen extends StatefulWidget {
  const PresupuestosScreen({super.key});

  @override
  State<PresupuestosScreen> createState() => _PresupuestosScreenState();
}

class _PresupuestosScreenState extends State<PresupuestosScreen> {
  List<Categoria> _cats = [];
  Map<int, double> _limites = {};
  Map<int, double> _gastados = {};
  Presupuesto? _global;
  double _gastoTotalMes = 0;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cats = await DB.instance.getCategorias();
    final pres = await DB.instance.getPresupuestos();
    final global = await DB.instance.getPresupuestoGlobal();
    final ahora = DateTime.now();
    final mesActual = DateTime(ahora.year, ahora.month);
    final gast = await DB.instance.totalGastosPorCategoriaMes(mesActual);
    final ig = await DB.instance.totalIngresosGastosMes(mesActual);
    if (!mounted) return;
    setState(() {
      _cats = cats.where((c) => c.aceptaGasto).toList();
      _limites = {
        for (final p in pres.where((p) => !p.esGlobal && p.categoriaId != null))
          p.categoriaId!: p.limite
      };
      _gastados = gast;
      _global = global;
      _gastoTotalMes = ig.gastos;
      _cargando = false;
    });
  }

  Future<void> _editarCat(Categoria c) async {
    final ctrl = TextEditingController(
      text: _limites[c.id]?.toStringAsFixed(2).replaceAll('.', ',') ?? '',
    );
    final res = await showDialog<double?>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(children: [
          Icon(c.icono, color: c.color),
          const SizedBox(width: 10),
          Expanded(child: Text(c.nombre)),
        ]),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Límite mensual',
            suffixText: '€',
          ),
        ),
        actions: [
          if (_limites.containsKey(c.id))
            TextButton(
              onPressed: () => Navigator.pop(context, -1.0),
              child: const Text('Quitar'),
            ),
          TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
              Navigator.pop(context, v);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (res == null) return;
    if (res < 0) {
      await DB.instance.deletePresupuesto(c.id!);
    } else if (res > 0) {
      await DB.instance.setPresupuesto(c.id!, res);
    }
    await _cargar();
  }

  Future<void> _editarGlobal() async {
    final ctrl = TextEditingController(
      text: _global?.limite.toStringAsFixed(2).replaceAll('.', ',') ?? '',
    );
    final res = await showDialog<double?>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Presupuesto global'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Límite total del mes',
            suffixText: '€',
          ),
        ),
        actions: [
          if (_global != null)
            TextButton(
              onPressed: () => Navigator.pop(context, -1.0),
              child: const Text('Quitar'),
            ),
          TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
              Navigator.pop(context, v);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (res == null) return;
    if (res < 0) {
      await DB.instance.quitarPresupuestoGlobal();
    } else if (res > 0) {
      await DB.instance.setPresupuestoGlobal(res);
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Presupuestos')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                _seccion(theme, 'Global'),
                const SizedBox(height: 8),
                _barraGlobal(theme),
                const SizedBox(height: 24),
                _seccion(theme, 'Por categoría'),
                const SizedBox(height: 8),
                Text('Pulsa una categoría para fijar o modificar su límite',
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
                ..._cats.map((c) => _barraCat(theme, c)),
              ],
            ),
    );
  }

  Widget _seccion(ThemeData theme, String s) => Text(s.toUpperCase(),
      style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.2));

  Widget _barraGlobal(ThemeData theme) {
    final limite = _global?.limite ?? 0;
    final ratio = limite > 0 ? (_gastoTotalMes / limite).clamp(0.0, 1.2) : 0.0;
    final superado = limite > 0 && _gastoTotalMes > limite;
    final cercano = limite > 0 && ratio >= 0.8 && !superado;
    Color color = theme.colorScheme.primary;
    if (superado) color = theme.colorScheme.error;
    else if (cercano) color = const Color(0xFFD9A05B);

    return InkWell(
      onTap: _editarGlobal,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Total mensual',
                    style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  _global == null ? 'Sin definir' : formatoEuro.format(limite),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _global == null
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                        : null,
                  ),
                ),
              ],
            ),
            if (_global != null) ...[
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Gastado ${formatoEuro.format(_gastoTotalMes)}',
                      style: theme.textTheme.bodySmall),
                  Text(
                    superado
                        ? 'Excedido ${formatoEuro.format(_gastoTotalMes - limite)}'
                        : '${(ratio * 100).toStringAsFixed(0)}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: superado
                          ? theme.colorScheme.error
                          : cercano
                              ? const Color(0xFFD9A05B)
                              : null,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _barraCat(ThemeData theme, Categoria c) {
    final limite = _limites[c.id];
    final gastado = _gastados[c.id] ?? 0;
    final ratio =
        limite != null && limite > 0 ? (gastado / limite).clamp(0.0, 1.2) : 0.0;
    final superado = limite != null && gastado > limite;
    final cercano = limite != null && ratio >= 0.8 && !superado;
    Color color = theme.colorScheme.primary;
    if (superado) color = theme.colorScheme.error;
    else if (cercano) color = const Color(0xFFD9A05B);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _editarCat(c),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(c.icono, color: c.color),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(c.nombre, style: theme.textTheme.titleMedium)),
                  Text(
                    limite == null ? 'Sin límite' : formatoEuro.format(limite),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: limite == null
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                          : null,
                    ),
                  ),
                ],
              ),
              if (limite != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio > 1 ? 1 : ratio,
                    minHeight: 8,
                    backgroundColor:
                        theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Gastado ${formatoEuro.format(gastado)}',
                        style: theme.textTheme.bodySmall),
                    Text(
                      superado
                          ? 'Excedido ${formatoEuro.format(gastado - limite)}'
                          : '${(ratio * 100).toStringAsFixed(0)}%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: superado
                            ? theme.colorScheme.error
                            : cercano
                                ? const Color(0xFFD9A05B)
                                : null,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
