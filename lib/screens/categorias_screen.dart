import 'package:flutter/material.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key});

  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen> {
  List<Categoria> _cats = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final cats = await DB.instance.getCategorias();
    if (mounted) setState(() { _cats = cats; _cargando = false; });
  }

  Future<void> _editar([Categoria? cat]) async {
    final res = await showModalBottomSheet<Categoria>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditorCategoria(existente: cat),
    );
    if (res != null) {
      if (cat == null) {
        await DB.instance.addCategoria(res);
      } else {
        await DB.instance.updateCategoria(res);
      }
      await _cargar();
    }
  }

  Future<void> _eliminar(Categoria c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar categoría'),
        content: Text('¿Eliminar "${c.nombre}"?'),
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
    if (ok != true) return;
    try {
      await DB.instance.deleteCategoria(c.id!);
      await _cargar();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No se puede: hay movimientos usándola')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gastos = _cats.where((c) => c.tipo == TipoCategoria.gasto).toList();
    final ingresos = _cats.where((c) => c.tipo == TipoCategoria.ingreso).toList();
    final ambos = _cats.where((c) => c.tipo == TipoCategoria.ambos).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editar(),
        child: const Icon(Icons.add),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                if (gastos.isNotEmpty) ...[
                  _seccion(theme, 'Gastos'),
                  ...gastos.map((c) => _tileCat(theme, c)),
                  const SizedBox(height: 16),
                ],
                if (ingresos.isNotEmpty) ...[
                  _seccion(theme, 'Ingresos'),
                  ...ingresos.map((c) => _tileCat(theme, c)),
                  const SizedBox(height: 16),
                ],
                if (ambos.isNotEmpty) ...[
                  _seccion(theme, 'Ambos'),
                  ...ambos.map((c) => _tileCat(theme, c)),
                ],
              ],
            ),
    );
  }

  Widget _seccion(ThemeData theme, String s) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 0, 8),
        child: Text(s.toUpperCase(),
            style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2)),
      );

  Widget _tileCat(ThemeData theme, Categoria c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(c.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          await _eliminar(c);
          return false;
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: theme.colorScheme.error,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        child: InkWell(
          onTap: () => _editar(c),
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
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(c.icono, color: c.color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(c.nombre, style: theme.textTheme.titleMedium)),
                Icon(Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorCategoria extends StatefulWidget {
  final Categoria? existente;
  const _EditorCategoria({this.existente});

  @override
  State<_EditorCategoria> createState() => _EditorCategoriaState();
}

class _EditorCategoriaState extends State<_EditorCategoria> {
  late final TextEditingController _nombre;
  late int _icono;
  late int _color;
  late TipoCategoria _tipo;

  @override
  void initState() {
    super.initState();
    _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
    _icono = widget.existente?.iconoCodePoint ?? iconosDisponibles.first.codePoint;
    _color = widget.existente?.colorValue ?? coloresDisponibles.first;
    _tipo = widget.existente?.tipo ?? TipoCategoria.gasto;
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
            Text(widget.existente == null ? 'Nueva categoría' : 'Editar categoría',
                style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _nombre,
              decoration: const InputDecoration(hintText: 'Nombre'),
              autofocus: widget.existente == null,
              maxLength: 30,
            ),
            const SizedBox(height: 10),
            Text('Tipo', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            SegmentedButton<TipoCategoria>(
              segments: const [
                ButtonSegment(value: TipoCategoria.gasto, label: Text('Gasto')),
                ButtonSegment(value: TipoCategoria.ingreso, label: Text('Ingreso')),
                ButtonSegment(value: TipoCategoria.ambos, label: Text('Ambos')),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            const SizedBox(height: 16),
            Text('Color', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: coloresDisponibles.map((c) {
                final sel = c == _color;
                return GestureDetector(
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? theme.colorScheme.onSurface : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: sel
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text('Icono', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 110,
              child: GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                children: iconosDisponibles.map((ic) {
                  final sel = ic.codePoint == _icono;
                  return GestureDetector(
                    onTap: () => setState(() => _icono = ic.codePoint),
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: sel
                            ? Color(_color).withValues(alpha: 0.2)
                            : theme.colorScheme.onSurface.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: sel ? Color(_color) : Colors.transparent,
                        ),
                      ),
                      child: Icon(ic, color: sel ? Color(_color) : null, size: 22),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final nombre = _nombre.text.trim();
                if (nombre.isEmpty) return;
                Navigator.pop(
                  context,
                  Categoria(
                    id: widget.existente?.id,
                    nombre: nombre,
                    iconoCodePoint: _icono,
                    colorValue: _color,
                    tipo: _tipo,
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
