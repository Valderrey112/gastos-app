import 'package:flutter/material.dart';
import 'inicio_screen.dart';
import 'movimientos_screen.dart';
import 'estadisticas_screen.dart';
import 'ajustes_screen.dart';
import 'agregar_movimiento_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _refreshKey = 0;

  void _refrescar() => setState(() => _refreshKey++);

  @override
  Widget build(BuildContext context) {
    final pantallas = [
      InicioScreen(key: ValueKey('i$_refreshKey'), onCambio: _refrescar),
      MovimientosScreen(key: ValueKey('m$_refreshKey'), onCambio: _refrescar),
      EstadisticasScreen(key: ValueKey('e$_refreshKey')),
      AjustesScreen(key: ValueKey('a$_refreshKey'), onCambio: _refrescar),
    ];

    return Scaffold(
      body: SafeArea(child: pantallas[_index]),
      floatingActionButton: _index == 0 || _index == 1
          ? FloatingActionButton.extended(
              onPressed: () async {
                final ok = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                      builder: (_) => const AgregarMovimientoScreen()),
                );
                if (ok == true) _refrescar();
              },
              icon: const Icon(Icons.add),
              label: const Text('Nuevo'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt),
            label: 'Movimientos',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Estadísticas',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
