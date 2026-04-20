import 'package:flutter/material.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';
import 'agregar_movimiento_screen.dart';

enum _Filtro { todos, gastos, ingresos }

class MovimientosScreen extends StatefulWidget {
  final VoidCallback onCambio;
  const MovimientosScreen({super.key, required this.onCambio});

  @override
  State<MovimientosScreen> createState() => _MovimientosScreenState();
}

class _MovimientosScreenState extends State<MovimientosScreen> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  int? _filtroCategoria;
  _Filtro _filtroTipo = _Filtro.todos;
  String _busqueda = '';
  final _busquedaCtrl = TextEditingController();
  bool _buscando = false;
  late Future<_Datos> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _cargar();
  }

  Future<_Datos> _cargar() async {
    final cats = await DB.instance.getCategorias();
    final mov = _busqueda.isNotEmpty
        ? await DB.instance.buscarMovimientos(_busqueda)
        : await DB.instance.getMovimientosDelMes(_mes);
    return _Datos(cats, mov);
  }

  void _refrescar() {
    setState(() => _futuro = _cargar());
  }

  void _cambiarMes(int delta) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + delta);
      _futuro = _cargar();
    });
  }

  Future<void> _editar(Movimiento m) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => AgregarMovimientoScreen(existente: m)),
    );
    if (ok == true) {
      _refrescar();
      widget.onCambio();
    }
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
        // Aplicar filtros
        var filtrados = d.movimientos;
        if (_filtroTipo == _Filtro.gastos) {
          filtrados = filtrados.where((m) => m.esGasto).toList();
        } else if (_filtroTipo == _Filtro.ingresos) {
          filtrados = filtrados.where((m) => m.esIngreso).toList();
        }
        if (_filtroCategoria != null) {
          filtrados = filtrados
              .where((m) => m.categoriaId == _filtroCategoria)
              .toList();
        }
        final totalGastos = filtrados
            .where((m) => m.esGasto && !m.compensado)
            .fold<double>(0, (s, m) => s + m.importe);
        final totalIngresos = filtrados
            .where((m) => m.esIngreso && !m.compensado)
            .fold<double>(0, (s, m) => s + m.importe);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: _buscando
                  ? Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () {
                            setState(() {
                              _buscando = false;
                              _busqueda = '';
                              _busquedaCtrl.clear();
                              _futuro = _cargar();
                            });
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _busquedaCtrl,
                            autofocus: true,
                            decoration: const InputDecoration(
                              hintText: 'Buscar en comercios y notas…',
                              border: InputBorder.none,
                              filled: false,
                            ),
                            onChanged: (v) {
                              _busqueda = v;
                              _futuro = _cargar();
                              setState(() {});
                            },
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        IconButton(
                          onPressed: () => _cambiarMes(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(nombreMes(_mes),
                                style: theme.textTheme.titleLarge),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _cambiarMes(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                        IconButton(
                          icon: const Icon(Icons.search),
                          onPressed: () =>
                              setState(() => _buscando = true),
                        ),
                      ],
                    ),
            ),
            if (!_buscando)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _chipTipo(theme, _Filtro.todos, 'Todos'),
                    const SizedBox(width: 8),
                    _chipTipo(theme, _Filtro.gastos, 'Gastos'),
                    const SizedBox(width: 8),
                    _chipTipo(theme, _Filtro.ingresos, 'Ingresos'),
                  ],
                ),
              ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chipCat(theme, 'Todas', null),
                  ...d.cats
                      .where((c) {
                        if (_filtroTipo == _Filtro.gastos) return c.aceptaGasto;
                        if (_filtroTipo == _Filtro.ingresos) return c.aceptaIngreso;
                        return true;
                      })
                      .map((c) => _chipCat(theme, c.nombre, c.id, color: c.color)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${filtrados.length} movimientos',
                      style: theme.textTheme.bodySmall),
                  Row(
                    children: [
                      if (totalIngresos > 0) ...[
                        Text('+${formatoEuro.format(totalIngresos)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF5C6B48),
                                fontWeight: FontWeight.w600)),
                        const SizedBox(width: 10),
                      ],
                      if (totalGastos > 0)
                        Text('-${formatoEuro.format(totalGastos)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtrados.isEmpty
                  ? Center(
                      child: Text(
                          _busqueda.isNotEmpty
                              ? 'Sin resultados'
                              : 'Sin movimientos en este periodo',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(fontSize: 14)),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                      itemCount: filtrados.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = filtrados[i];
                        final cat = d.cats.firstWhere(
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
                        return InkWell(
                          onTap: () => _editar(m),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.cardTheme.color,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.05),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: (m.esIngreso
                                            ? const Color(0xFF7A8C62)
                                            : cat.color)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    m.esIngreso
                                        ? Icons.arrow_downward
                                        : cat.icono,
                                    color: m.esIngreso
                                        ? const Color(0xFF5C6B48)
                                        : cat.color,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        titulo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                          decoration: m.compensado
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Text(
                                            '${cat.nombre} · ${formatoFechaCorta.format(m.fecha)}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          if (m.origen == 'sabadell') ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1),
                                              decoration: BoxDecoration(
                                                color: theme
                                                    .colorScheme.primary
                                                    .withValues(alpha: 0.15),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text('Auto',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: theme
                                                        .colorScheme.primary,
                                                    fontWeight: FontWeight.w600,
                                                  )),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${m.esIngreso ? '+' : '-'}${formatoEuro.format(m.importe)}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: m.esIngreso
                                        ? const Color(0xFF5C6B48)
                                        : null,
                                    decoration: m.compensado
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _chipTipo(ThemeData theme, _Filtro f, String label) {
    final sel = _filtroTipo == f;
    return GestureDetector(
      onTap: () => setState(() {
        _filtroTipo = f;
        _filtroCategoria = null;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: sel
              ? theme.colorScheme.primary.withValues(alpha: 0.18)
              : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: sel
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: sel ? FontWeight.w600 : FontWeight.w400),
        ),
      ),
    );
  }

  Widget _chipCat(ThemeData theme, String label, int? id, {Color? color}) {
    final sel = _filtroCategoria == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _filtroCategoria = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: sel
                ? (color ?? theme.colorScheme.primary)
                    .withValues(alpha: 0.18)
                : theme.cardTheme.color,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: sel
                  ? (color ?? theme.colorScheme.primary)
                  : theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
          child: Text(label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
              )),
        ),
      ),
    );
  }
}

class _Datos {
  final List<Categoria> cats;
  final List<Movimiento> movimientos;
  _Datos(this.cats, this.movimientos);
}
