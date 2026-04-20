import 'package:flutter/material.dart';
import 'categorias_screen.dart';
import 'presupuestos_screen.dart';
import 'recurrentes_screen.dart';
import 'reglas_screen.dart';
import 'log_notificaciones_screen.dart';
import 'captura_screen.dart';
import 'metas_screen.dart';

class AjustesScreen extends StatelessWidget {
  final VoidCallback onCambio;
  const AjustesScreen({super.key, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Text('Ajustes', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        _seccion(theme, 'Captura automática'),
        _tile(
          context,
          icon: Icons.sync_outlined,
          titulo: 'Sabadell',
          subtitulo: 'Capturar movimientos de notificaciones',
          color: theme.colorScheme.primary,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CapturaScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 10),
        _tile(
          context,
          icon: Icons.receipt_outlined,
          titulo: 'Registro de notificaciones',
          subtitulo: 'Qué se ha capturado, qué se ha descartado',
          color: theme.colorScheme.primary,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LogNotificacionesScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 10),
        _tile(
          context,
          icon: Icons.auto_awesome_outlined,
          titulo: 'Reglas de auto-categorización',
          subtitulo: 'Mercadona → Alimentación, etc.',
          color: theme.colorScheme.primary,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ReglasScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 24),
        _seccion(theme, 'Organización'),
        _tile(
          context,
          icon: Icons.category_outlined,
          titulo: 'Categorías',
          subtitulo: 'Añade, edita o elimina categorías',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CategoriasScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 10),
        _tile(
          context,
          icon: Icons.savings_outlined,
          titulo: 'Presupuestos',
          subtitulo: 'Global del mes y por categoría',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PresupuestosScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 10),
        _tile(
          context,
          icon: Icons.autorenew_outlined,
          titulo: 'Gastos recurrentes',
          subtitulo: 'Luz, internet, suscripciones...',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RecurrentesScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 10),
        _tile(
          context,
          icon: Icons.flag_outlined,
          titulo: 'Metas de ahorro',
          subtitulo: 'Objetivos con fecha y progreso',
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MetasScreen()),
            );
            onCambio();
          },
        ),
        const SizedBox(height: 30),
        Center(
          child: Text('Gastos · v2.0',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12)),
        ),
      ],
    );
  }

  Widget _seccion(ThemeData theme, String titulo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
      child: Text(
        titulo.toUpperCase(),
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _tile(BuildContext context,
      {required IconData icon,
      required String titulo,
      required String subtitulo,
      Color? color,
      required VoidCallback onTap}) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.secondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: c, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitulo, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
          ],
        ),
      ),
    );
  }
}
