import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class MetasScreen extends StatefulWidget {
  const MetasScreen({super.key});

  @override
  State<MetasScreen> createState() => _MetasScreenState();
}

class _MetasScreenState extends State<MetasScreen> {
  List<Meta> _metas = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final m = await DB.instance.getMetas(soloActivas: false);
    if (!mounted) return;
    setState(() {
      _metas = m;
      _cargando = false;
    });
  }

  Future<void> _editar([Meta? m]) async {
    final res = await showModalBottomSheet<Meta>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditorMeta(existente: m),
    );
    if (res != null) {
      if (m == null) {
        await DB.instance.addMeta(res);
      } else {
        await DB.instance.updateMeta(res);
      }
      await _cargar();
    }
  }

  Future<void> _aportar(Meta m) async {
    final ctrl = TextEditingController();
    final res = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Aportar a ${m.nombre}'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cantidad',
            suffixText: '€',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (v != null) Navigator.pop(context, v);
            },
            child: const Text('Aportar'),
          ),
        ],
      ),
    );
    if (res != null && res > 0) {
      await DB.instance.aportarAMeta(m.id!, res);
      await _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Metas de ahorro')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editar(),
        child: const Icon(Icons.add),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _metas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flag_outlined,
                            size: 56,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.4)),
                        const SizedBox(height: 16),
                        Text('Sin metas aún',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(
                          'Crea una meta con importe, fecha y ve añadiendo '
                          'tus aportaciones. La app te dice cuánto deberías '
                          'ahorrar al mes para cumplirla.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  itemCount: _metas.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final m = _metas[i];
                    return _tarjetaMeta(theme, m);
                  },
                ),
    );
  }

  Widget _tarjetaMeta(ThemeData theme, Meta m) {
    return InkWell(
      onTap: () => _editar(m),
      borderRadius: BorderRadius.circular(16),
      child: Container(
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
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: m.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(m.icono, color: m.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.nombre, style: theme.textTheme.titleMedium),
                      Text(
                        m.diasRestantes > 0
                            ? 'Quedan ${m.diasRestantes} días · ${formatoFecha.format(m.fechaObjetivo)}'
                            : 'Plazo vencido',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: 'Aportar',
                  onPressed: () => _aportar(m),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: m.progreso,
                minHeight: 10,
                backgroundColor:
                    theme.colorScheme.onSurface.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation(m.color),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${formatoEuro.format(m.importeAhorrado)} de ${formatoEuro.format(m.importeObjetivo)}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                Text('${(m.progreso * 100).toStringAsFixed(0)}%',
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: m.color, fontWeight: FontWeight.w600)),
              ],
            ),
            if (m.restante > 0 && m.diasRestantes > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: m.color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Deberías ahorrar ${formatoEuro.format(m.mensualidadNecesaria)}/mes para cumplir a tiempo',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: m.color, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditorMeta extends StatefulWidget {
  final Meta? existente;
  const _EditorMeta({this.existente});

  @override
  State<_EditorMeta> createState() => _EditorMetaState();
}

class _EditorMetaState extends State<_EditorMeta> {
  late final TextEditingController _nombre;
  late final TextEditingController _objetivo;
  late final TextEditingController _ahorrado;
  late DateTime _fecha;
  late int _icono;
  late int _color;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    _nombre = TextEditingController(text: e?.nombre ?? '');
    _objetivo = TextEditingController(
      text: e?.importeObjetivo.toStringAsFixed(2).replaceAll('.', ',') ?? '',
    );
    _ahorrado = TextEditingController(
      text: e?.importeAhorrado.toStringAsFixed(2).replaceAll('.', ',') ?? '0',
    );
    _fecha = e?.fechaObjetivo ??
        DateTime.now().add(const Duration(days: 180));
    _icono = e?.iconoCodePoint ?? iconosDisponibles.first.codePoint;
    _color = e?.colorValue ?? coloresDisponibles.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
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
                Text(
                  widget.existente == null ? 'Nueva meta' : 'Editar meta',
                  style: theme.textTheme.titleLarge,
                ),
                const Spacer(),
                if (widget.existente != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        color: theme.colorScheme.error),
                    onPressed: () async {
                      await DB.instance.deleteMeta(widget.existente!.id!);
                      if (mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nombre,
              decoration: const InputDecoration(hintText: 'Nombre de la meta'),
              maxLength: 40,
              autofocus: widget.existente == null,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _objetivo,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Importe objetivo',
                suffixText: '€',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ahorrado,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Ya ahorrado',
                suffixText: '€',
              ),
            ),
            const SizedBox(height: 12),
            Text('Fecha objetivo', style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            InkWell(
              onTap: () async {
                final r = await showDatePicker(
                  context: context,
                  initialDate: _fecha,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                  locale: const Locale('es', 'ES'),
                );
                if (r != null) setState(() => _fecha = r);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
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
            const SizedBox(height: 14),
            Text('Color', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: coloresDisponibles.map((c) {
                final sel = c == _color;
                return GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: sel
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text('Icono', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 100,
              child: GridView.count(
                crossAxisCount: 6,
                children: iconosDisponibles.map((ic) {
                  final sel = ic.codePoint == _icono;
                  return GestureDetector(
                    onTap: () => setState(() => _icono = ic.codePoint),
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: sel
                            ? Color(_color).withValues(alpha: 0.2)
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: sel ? Color(_color) : Colors.transparent,
                        ),
                      ),
                      child:
                          Icon(ic, color: sel ? Color(_color) : null, size: 20),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final nombre = _nombre.text.trim();
                final obj = double.tryParse(_objetivo.text.replaceAll(',', '.'));
                final ah = double.tryParse(_ahorrado.text.replaceAll(',', '.')) ?? 0;
                if (nombre.isEmpty || obj == null || obj <= 0) return;
                Navigator.pop(
                  context,
                  Meta(
                    id: widget.existente?.id,
                    nombre: nombre,
                    importeObjetivo: obj,
                    importeAhorrado: ah,
                    fechaObjetivo: _fecha,
                    iconoCodePoint: _icono,
                    colorValue: _color,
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
