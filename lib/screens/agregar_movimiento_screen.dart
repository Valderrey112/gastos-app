import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../services/servicio_movimientos.dart';
import '../utils/format.dart';

class AgregarMovimientoScreen extends StatefulWidget {
  final Movimiento? existente;
  const AgregarMovimientoScreen({super.key, this.existente});

  @override
  State<AgregarMovimientoScreen> createState() =>
      _AgregarMovimientoScreenState();
}

class _AgregarMovimientoScreenState extends State<AgregarMovimientoScreen> {
  final _importeCtrl = TextEditingController();
  final _notaCtrl = TextEditingController();
  final _comercioCtrl = TextEditingController();
  DateTime _fecha = DateTime.now();
  int? _categoriaId;
  TipoMovimiento _tipo = TipoMovimiento.gasto;
  List<Categoria> _cats = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cats = await DB.instance.getCategorias();
    setState(() {
      _cats = cats;
      if (widget.existente != null) {
        final e = widget.existente!;
        _importeCtrl.text =
            e.importe.toStringAsFixed(2).replaceAll('.', ',');
        _notaCtrl.text = e.nota;
        _comercioCtrl.text = e.comercio;
        _fecha = e.fecha;
        _categoriaId = e.categoriaId;
        _tipo = e.tipo;
      } else {
        final gastoCats =
            cats.where((c) => c.aceptaGasto).toList();
        _categoriaId = gastoCats.isNotEmpty ? gastoCats.first.id : null;
      }
      _cargando = false;
    });
  }

  List<Categoria> get _catsFiltradas {
    if (_tipo == TipoMovimiento.gasto) {
      return _cats.where((c) => c.aceptaGasto).toList();
    }
    return _cats.where((c) => c.aceptaIngreso).toList();
  }

  void _cambiarTipo(TipoMovimiento t) {
    setState(() {
      _tipo = t;
      // Si la categoría actual no es válida para el nuevo tipo, resetea
      final cat = _cats.firstWhere((c) => c.id == _categoriaId,
          orElse: () => _cats.first);
      final ok = (t == TipoMovimiento.gasto && cat.aceptaGasto) ||
          (t == TipoMovimiento.ingreso && cat.aceptaIngreso);
      if (!ok) {
        _categoriaId =
            _catsFiltradas.isNotEmpty ? _catsFiltradas.first.id : null;
      }
    });
  }

  Future<void> _guardar() async {
    final texto = _importeCtrl.text.replaceAll(',', '.').trim();
    final importe = double.tryParse(texto);
    if (importe == null || importe <= 0) {
      _toast('Introduce un importe válido');
      return;
    }
    if (_categoriaId == null) {
      _toast('Selecciona una categoría');
      return;
    }
    final mov = Movimiento(
      id: widget.existente?.id,
      tipo: _tipo,
      importe: importe,
      categoriaId: _categoriaId!,
      fecha: _fecha,
      nota: _notaCtrl.text.trim(),
      comercio: _comercioCtrl.text.trim(),
      origen: widget.existente?.origen ?? 'manual',
      recurrenteId: widget.existente?.recurrenteId,
      hashOrigen: widget.existente?.hashOrigen,
      compensado: widget.existente?.compensado ?? false,
    );
    if (widget.existente == null) {
      await DB.instance.addMovimiento(mov);
    } else {
      await DB.instance.updateMovimiento(mov);
      // Si el usuario cambió la categoría de un movimiento Sabadell, aprendemos
      if (mov.origen == 'sabadell' &&
          mov.comercio.isNotEmpty &&
          mov.categoriaId != widget.existente!.categoriaId) {
        await ServicioMovimientos.instance
            .aprenderCategoria(mov.comercio, mov.categoriaId);
      }
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _elegirFecha() async {
    final res = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      locale: const Locale('es', 'ES'),
    );
    if (res != null) setState(() => _fecha = res);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.existente == null ? 'Nuevo movimiento' : 'Editar movimiento'),
        actions: [
          if (widget.existente != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Eliminar movimiento'),
                    content: const Text('¿Seguro que quieres borrarlo?'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancelar')),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Eliminar')),
                    ],
                  ),
                );
                if (ok == true) {
                  await DB.instance.deleteMovimiento(widget.existente!.id!);
                  if (mounted) Navigator.of(context).pop(true);
                }
              },
            ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _selectorTipo(
                          theme, TipoMovimiento.gasto, 'Gasto',
                          Icons.arrow_upward, const Color(0xFFB4656F)),
                      _selectorTipo(
                          theme, TipoMovimiento.ingreso, 'Ingreso',
                          Icons.arrow_downward, const Color(0xFF7A8C62)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text('Importe', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                TextField(
                  controller: _importeCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  style: theme.textTheme.displayLarge?.copyWith(fontSize: 32),
                  decoration: const InputDecoration(
                    hintText: '0,00',
                    suffixText: '€',
                  ),
                  autofocus: widget.existente == null,
                ),
                const SizedBox(height: 20),
                Text('Categoría', style: theme.textTheme.bodySmall),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _catsFiltradas.map((c) {
                    final sel = c.id == _categoriaId;
                    return GestureDetector(
                      onTap: () => setState(() => _categoriaId = c.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: sel
                              ? c.color.withValues(alpha: 0.18)
                              : theme.cardTheme.color,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: sel
                                ? c.color
                                : theme.colorScheme.onSurface
                                    .withValues(alpha: 0.08),
                            width: sel ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(c.icono, color: c.color, size: 18),
                            const SizedBox(width: 6),
                            Text(c.nombre,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: sel
                                        ? FontWeight.w600
                                        : FontWeight.w400)),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                Text('Fecha', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                InkWell(
                  onTap: _elegirFecha,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 18),
                        const SizedBox(width: 10),
                        Text(formatoFecha.format(_fecha)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Comercio (opcional)', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                TextField(
                  controller: _comercioCtrl,
                  decoration: const InputDecoration(hintText: 'Ej. Mercadona'),
                  maxLength: 60,
                ),
                const SizedBox(height: 12),
                Text('Nota (opcional)', style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                TextField(
                  controller: _notaCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Ej. Compra semanal',
                  ),
                  maxLength: 100,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _guardar,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    backgroundColor: _tipo == TipoMovimiento.ingreso
                        ? const Color(0xFF5C6B48)
                        : null,
                  ),
                  child: Text(
                    widget.existente == null
                        ? (_tipo == TipoMovimiento.gasto
                            ? 'Guardar gasto'
                            : 'Guardar ingreso')
                        : 'Guardar cambios',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _selectorTipo(
      ThemeData theme, TipoMovimiento t, String label, IconData icon, Color color) {
    final sel = _tipo == t;
    return Expanded(
      child: GestureDetector(
        onTap: () => _cambiarTipo(t),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? theme.cardTheme.color : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: sel
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 1),
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: sel ? color : null),
              const SizedBox(width: 8),
              Text(label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                    color: sel ? color : null,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
