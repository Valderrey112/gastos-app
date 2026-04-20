import 'package:flutter/material.dart';
import '../db/db.dart';
import '../models/models.dart';

class ReglasScreen extends StatefulWidget {
  const ReglasScreen({super.key});

  @override
  State<ReglasScreen> createState() => _ReglasScreenState();
}

class _ReglasScreenState extends State<ReglasScreen> {
  List<ReglaCategoria> _reglas = [];
  List<Categoria> _cats = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final reglas = await DB.instance.getReglasCategoria();
    final cats = await DB.instance.getCategorias();
    if (!mounted) return;
    setState(() {
      _reglas = reglas;
      _cats = cats;
      _cargando = false;
    });
  }

  Future<void> _editar([ReglaCategoria? r]) async {
    final patronCtrl = TextEditingController(text: r?.patron ?? '');
    int? catId = r?.categoriaId ?? (_cats.isNotEmpty ? _cats.first.id : null);

    final res = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(r == null ? 'Nueva regla' : 'Editar regla'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: patronCtrl,
                decoration: const InputDecoration(
                  labelText: 'Texto en comercio',
                  hintText: 'Ej. MERCADONA',
                ),
                autofocus: r == null,
              ),
              const SizedBox(height: 14),
              Text('Categoría', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: catId,
                isExpanded: true,
                items: _cats
                    .map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(c.icono, color: c.color, size: 18),
                              const SizedBox(width: 8),
                              Text(c.nombre),
                            ],
                          ),
                        ))
                    .toList(),
                onChanged: (v) => setS(() => catId = v),
              ),
            ],
          ),
          actions: [
            if (r != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text('Eliminar'),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (res == null) return;
    if (res == false && r != null) {
      await DB.instance.deleteRegla(r.id!);
    } else if (res == true) {
      final patron = patronCtrl.text.trim().toUpperCase();
      if (patron.isEmpty || catId == null) return;
      if (r == null) {
        await DB.instance.addRegla(ReglaCategoria(
          patron: patron,
          categoriaId: catId!,
          creada: DateTime.now(),
        ));
      } else {
        await DB.instance.deleteRegla(r.id!);
        await DB.instance.addRegla(ReglaCategoria(
          patron: patron,
          categoriaId: catId!,
          creada: r.creada,
          vecesUsada: r.vecesUsada,
        ));
      }
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Reglas')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editar(),
        child: const Icon(Icons.add),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _reglas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Sin reglas. Las reglas se crean automáticamente cuando corriges la categoría de un movimiento capturado del Sabadell.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Cuando llegue una notificación del Sabadell, la app '
                        'busca estos textos en el nombre del comercio y asigna '
                        'la categoría automáticamente.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._reglas.map((r) {
                      final cat = _cats.firstWhere(
                        (c) => c.id == r.categoriaId,
                        orElse: () => Categoria(
                          nombre: '?',
                          iconoCodePoint: Icons.help_outline.codePoint,
                          colorValue: 0xFF9CA3AF,
                        ),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          onTap: () => _editar(r),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.cardTheme.color,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.05)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    r.patron,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(Icons.arrow_forward,
                                    size: 16,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.4)),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 4,
                                  child: Row(
                                    children: [
                                      Icon(cat.icono, color: cat.color, size: 18),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(cat.nombre,
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                    ],
                                  ),
                                ),
                                if (r.vecesUsada > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text('${r.vecesUsada}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.w600,
                                        )),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}
