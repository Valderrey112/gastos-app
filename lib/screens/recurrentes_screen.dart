import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class RecurrentesScreen extends StatefulWidget {
  const RecurrentesScreen({super.key});

  @override
  State<RecurrentesScreen> createState() => _RecurrentesScreenState();
}

class _RecurrentesScreenState extends State<RecurrentesScreen> {
  List<Categoria> _cats = [];
  List<Recurrente> _lista = [];
  Map<int, bool> _capturado = {};
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cats = await DB.instance.getCategorias();
    final lista = await DB.instance.getRecurrentes();
    final ahora = DateTime.now();
    final mesActual = DateTime(ahora.year, ahora.month);
    final cap = <int, bool>{};
    for (final r in lista) {
      cap[r.id!] = await DB.instance.recurrenteCapturadoEnMes(r.id!, mesActual);
    }
    if (!mounted) return;
    setState(() {
      _cats = cats;
      _lista = lista;
      _capturado = cap;
      _cargando = false;
    });
  }

  Future<void> _editar([Recurrente? r]) async {
    final res = await showModalBottomSheet<Recurrente>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditorRecurrente(existente: r, cats: _cats),
    );
    if (res != null) {
      if (r == null) {
        await DB.instance.addRecurrente(res);
      } else {
        await DB.instance.updateRecurrente(res);
      }
      await _cargar();
    }
  }

  Future<void> _aplicarManual(Recurrente r) async {
    final hoy = DateTime.now();
    final fecha = DateTime(hoy.year, hoy.month, r.diaMes.clamp(1, 28));
    await DB.instance.addMovimiento(Movimiento(
      tipo: TipoMovimiento.gasto,
      importe: r.importe,
      categoriaId: r.categoriaId,
      fecha: fecha,
      nota: r.concepto,
      comercio: r.concepto,
      origen: 'recurrente',
      recurrenteId: r.id,
    ));
    await _cargar();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Aplicado: ${r.concepto}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalPrevisto =
        _lista.where((r) => r.activo).fold<double>(0, (s, r) => s + r.importe);
    final capturados = _lista
        .where((r) => r.activo && (_capturado[r.id!] ?? false))
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Recurrentes')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editar(),
        child: const Icon(Icons.add),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _lista.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.autorenew,
                            size: 56,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.4)),
                        const SizedBox(height: 16),
                        Text('Aún no tienes recurrentes',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(
                          'Añade tus gastos fijos (luz, internet, Netflix…). '
                          'Si tienes la captura Sabadell activa, la app los '
                          'marcará como cobrados automáticamente cuando el '
                          'banco los avise.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.cardTheme.color,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.05)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Previsto este mes',
                              style: theme.textTheme.bodySmall),
                          const SizedBox(height: 4),
                          Text(formatoEuro.format(totalPrevisto),
                              style: theme.textTheme.displayLarge
                                  ?.copyWith(fontSize: 28)),
                          const SizedBox(height: 4),
                          Text(
                            '$capturados de ${_lista.where((r) => r.activo).length} capturados',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._lista.map((r) => _tile(theme, r)),
                  ],
                ),
    );
  }

  Widget _tile(ThemeData theme, Recurrente r) {
    final cat = _cats.firstWhere(
      (c) => c.id == r.categoriaId,
      orElse: () => Categoria(
        nombre: '?',
        iconoCodePoint: Icons.help_outline.codePoint,
        colorValue: 0xFF9CA3AF,
      ),
    );
    final capturado = _capturado[r.id!] ?? false;
    final hoy = DateTime.now();
    final diaHoy = hoy.day;
    final vencido = !capturado && r.diaMes < diaHoy;

    IconData estadoIcon;
    Color estadoColor;
    String estadoLabel;
    if (capturado) {
      estadoIcon = Icons.check_circle;
      estadoColor = const Color(0xFF5C6B48);
      estadoLabel = 'Capturado';
    } else if (vencido) {
      estadoIcon = Icons.warning_amber_rounded;
      estadoColor = const Color(0xFFD9A05B);
      estadoLabel = 'No llegó';
    } else {
      estadoIcon = Icons.schedule;
      estadoColor = theme.colorScheme.onSurface.withValues(alpha: 0.5);
      estadoLabel = 'Pendiente';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _editar(r),
        borderRadius: BorderRadius.circular(14),
        child: Container(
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
                width: 44,
                height: 44,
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
                    Text(r.concepto, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(estadoIcon, size: 14, color: estadoColor),
                        const SizedBox(width: 4),
                        Text(estadoLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: estadoColor,
                                fontWeight: FontWeight.w500)),
                        Text(' · día ${r.diaMes}',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatoEuro.format(r.importe),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  if (!capturado)
                    InkWell(
                      onTap: () => _aplicarManual(r),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('Aplicar',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            )),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorRecurrente extends StatefulWidget {
  final Recurrente? existente;
  final List<Categoria> cats;
  const _EditorRecurrente({this.existente, required this.cats});

  @override
  State<_EditorRecurrente> createState() => _EditorRecurrenteState();
}

class _EditorRecurrenteState extends State<_EditorRecurrente> {
  late final TextEditingController _concepto;
  late final TextEditingController _importe;
  late final TextEditingController _palabras;
  late int _diaMes;
  int? _categoriaId;

  @override
  void initState() {
    super.initState();
    _concepto = TextEditingController(text: widget.existente?.concepto ?? '');
    _importe = TextEditingController(
      text: widget.existente?.importe
              .toStringAsFixed(2)
              .replaceAll('.', ',') ?? '',
    );
    _palabras =
        TextEditingController(text: widget.existente?.palabrasCruce ?? '');
    _diaMes = widget.existente?.diaMes ?? 1;
    final cats = widget.cats.where((c) => c.aceptaGasto).toList();
    _categoriaId = widget.existente?.categoriaId ??
        (cats.isNotEmpty ? cats.first.id : null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final catsGasto =
        widget.cats.where((c) => c.aceptaGasto).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(
              children: [
                Text(widget.existente == null ? 'Nuevo recurrente' : 'Editar',
                    style: theme.textTheme.titleLarge),
                const Spacer(),
                if (widget.existente != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        color: theme.colorScheme.error),
                    onPressed: () async {
                      await DB.instance.deleteRecurrente(widget.existente!.id!);
                      if (mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _concepto,
              decoration: const InputDecoration(
                  hintText: 'Ej. Netflix, Iberdrola Luz, Movistar'),
              maxLength: 40,
              autofocus: widget.existente == null,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _importe,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                hintText: 'Importe aproximado',
                suffixText: '€',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _palabras,
              decoration: const InputDecoration(
                labelText: 'Palabras de cruce (opcional)',
                hintText: 'Ej. NETFLIX. Si vacío, usa el concepto.',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Se usan para detectar en las notificaciones del Sabadell cuándo te han cobrado este recurrente.',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 16),
            Text('Día del mes', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            DropdownButtonFormField<int>(
              initialValue: _diaMes,
              items: List.generate(28, (i) => i + 1)
                  .map((d) => DropdownMenuItem(value: d, child: Text('Día $d')))
                  .toList(),
              onChanged: (v) => setState(() => _diaMes = v ?? 1),
            ),
            const SizedBox(height: 16),
            Text('Categoría', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: catsGasto.map((c) {
                final sel = c.id == _categoriaId;
                return GestureDetector(
                  onTap: () => setState(() => _categoriaId = c.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: sel
                          ? c.color.withValues(alpha: 0.18)
                          : theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: sel
                            ? c.color
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(c.icono, color: c.color, size: 16),
                        const SizedBox(width: 6),
                        Text(c.nombre,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight:
                                  sel ? FontWeight.w600 : FontWeight.w400,
                            )),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final concepto = _concepto.text.trim();
                final importe =
                    double.tryParse(_importe.text.replaceAll(',', '.'));
                if (concepto.isEmpty || importe == null || importe <= 0) return;
                if (_categoriaId == null) return;
                Navigator.pop(
                  context,
                  Recurrente(
                    id: widget.existente?.id,
                    concepto: concepto,
                    importe: importe,
                    categoriaId: _categoriaId!,
                    diaMes: _diaMes,
                    palabrasCruce: _palabras.text.trim().isEmpty
                        ? null
                        : _palabras.text.trim(),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
