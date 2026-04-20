import 'package:flutter/material.dart';
import '../services/servicio_captura.dart';
import '../services/servicio_movimientos.dart';

class CapturaScreen extends StatefulWidget {
  const CapturaScreen({super.key});

  @override
  State<CapturaScreen> createState() => _CapturaScreenState();
}

class _CapturaScreenState extends State<CapturaScreen>
    with WidgetsBindingObserver {
  bool _permiso = false;
  bool _activada = false;
  bool _cargando = true;
  final _testCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refrescar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _testCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Cuando el usuario vuelve de Ajustes de Android, refrescamos
    if (state == AppLifecycleState.resumed) _refrescar();
  }

  Future<void> _refrescar() async {
    final p = await ServicioCaptura.instance.tienePermiso();
    final a = await ServicioCaptura.instance.estaActivada();
    if (!mounted) return;
    setState(() {
      _permiso = p;
      _activada = a;
      _cargando = false;
    });
  }

  Future<void> _toggle(bool v) async {
    if (v && !_permiso) {
      await ServicioCaptura.instance.solicitarPermiso();
      await Future.delayed(const Duration(milliseconds: 500));
      await _refrescar();
      if (!_permiso) return;
    }
    await ServicioCaptura.instance.setActivada(v);
    await _refrescar();
  }

  Future<void> _probarTexto() async {
    final texto = _testCtrl.text.trim();
    if (texto.isEmpty) return;
    await ServicioMovimientos.instance.procesar(texto);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Procesado. Revisa el Registro de notificaciones.')),
    );
    _testCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Captura Sabadell')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _activada && _permiso
                        ? const Color(0xFF7A8C62).withValues(alpha: 0.12)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _activada && _permiso
                            ? Icons.check_circle
                            : Icons.pause_circle_outline,
                        color: _activada && _permiso
                            ? const Color(0xFF5C6B48)
                            : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _activada && _permiso
                              ? 'Capturando notificaciones del Sabadell'
                              : _permiso
                                  ? 'Captura pausada'
                                  : 'Sin permiso para leer notificaciones',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Activar captura automática'),
                  subtitle: Text(
                    _permiso
                        ? 'La app procesará las notificaciones del Sabadell'
                        : 'Primero debes conceder el permiso',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _activada,
                  onChanged: _toggle,
                ),
                if (!_permiso) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.settings),
                    label: const Text('Abrir ajustes del sistema'),
                    onPressed: () async {
                      await ServicioCaptura.instance.solicitarPermiso();
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Android pedirá permiso para que la app acceda a las '
                    'notificaciones. Busca "Gastos" en la lista y actívalo.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 28),
                _seccion(theme, 'Cómo funciona'),
                const SizedBox(height: 8),
                _bullet(theme,
                    'Solo se leen notificaciones cuyo paquete es del Sabadell.'),
                _bullet(theme,
                    'El texto no sale del móvil. Todo se procesa en local.'),
                _bullet(theme,
                    'Los duplicados se descartan automáticamente.'),
                _bullet(theme,
                    'Las devoluciones se asocian al gasto original si el importe coincide.'),
                _bullet(theme,
                    'Los cobros que encajan con un recurrente se marcan como tal.'),
                const SizedBox(height: 28),
                _seccion(theme, 'Probar el parser manualmente'),
                const SizedBox(height: 8),
                Text(
                  'Pega aquí el texto de una notificación para ver cómo la '
                  'procesa la app. Útil si te llega una noti nueva y quieres '
                  'comprobar que se captura bien.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _testCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText:
                        'Ej: Nueva compra de 34,50 EUR MERCADONA, ES, realizada el 19/ABR a las 20:43 h.',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _probarTexto,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Procesar'),
                ),
              ],
            ),
    );
  }

  Widget _seccion(ThemeData theme, String t) => Text(
        t.toUpperCase(),
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      );

  Widget _bullet(ThemeData theme, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(t,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontSize: 14, height: 1.4)),
            ),
          ],
        ),
      );
}
