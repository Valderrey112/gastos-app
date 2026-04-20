import 'package:flutter/material.dart';
import '../db/db.dart';
import '../models/models.dart';
import '../utils/format.dart';

class LogNotificacionesScreen extends StatefulWidget {
  const LogNotificacionesScreen({super.key});

  @override
  State<LogNotificacionesScreen> createState() =>
      _LogNotificacionesScreenState();
}

class _LogNotificacionesScreenState extends State<LogNotificacionesScreen> {
  late Future<List<LogNotificacion>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = DB.instance.getLogs(limite: 200);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registro'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Vaciar registro'),
                  content: const Text(
                      'Solo se borra el historial de notificaciones. Los movimientos creados se mantienen.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancelar')),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Vaciar')),
                  ],
                ),
              );
              if (ok == true) {
                await DB.instance.vaciarLogs();
                setState(() => _futuro = DB.instance.getLogs(limite: 200));
              }
            },
          ),
        ],
      ),
      body: FutureBuilder<List<LogNotificacion>>(
        future: _futuro,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final logs = snap.data!;
          if (logs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_off_outlined,
                        size: 56,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    Text('Sin notificaciones procesadas aún',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Cuando actives la captura del Sabadell y te llegue '
                      'alguna notificación, aparecerá aquí.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            itemCount: logs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _tile(theme, logs[i]),
          );
        },
      ),
    );
  }

  Widget _tile(ThemeData theme, LogNotificacion l) {
    final (color, icon, label) = _visualResultado(theme, l.resultado);
    return Container(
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
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: color, fontWeight: FontWeight.w600, fontSize: 13)),
              const Spacer(),
              Text(relativoDesde(l.recibida),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
            ],
          ),
          if (l.detalle != null) ...[
            const SizedBox(height: 6),
            Text(l.detalle!,
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              l.textoOriginal,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  (Color, IconData, String) _visualResultado(
      ThemeData theme, ResultadoNotificacion r) {
    switch (r) {
      case ResultadoNotificacion.movimientoCreado:
        return (const Color(0xFF5C6B48), Icons.check_circle, 'Creado');
      case ResultadoNotificacion.devolucionAplicada:
        return (const Color(0xFF7C8DA6), Icons.undo, 'Devolución');
      case ResultadoNotificacion.recurrenteMarcado:
        return (theme.colorScheme.primary, Icons.autorenew, 'Recurrente');
      case ResultadoNotificacion.duplicadoDescartado:
        return (const Color(0xFFD9A05B), Icons.content_copy, 'Duplicado');
      case ResultadoNotificacion.noReconocida:
        return (theme.colorScheme.error, Icons.help_outline, 'No reconocida');
      case ResultadoNotificacion.ignorada:
        return (
          theme.colorScheme.onSurface.withValues(alpha: 0.5),
          Icons.visibility_off_outlined,
          'Ignorada'
        );
    }
  }
}
