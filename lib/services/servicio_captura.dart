// Servicio que escucha notificaciones del sistema Android y las pasa al
// ServicioMovimientos para su procesamiento.
//
// Usa el plugin notification_listener_service. Requiere que el usuario
// active manualmente el permiso desde Ajustes del sistema:
//   Ajustes > Notificaciones > Acceso especial > Notificaciones > [Gastos]

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'servicio_movimientos.dart';

class ServicioCaptura {
  ServicioCaptura._();
  static final ServicioCaptura instance = ServicioCaptura._();

  static const _prefActivo = 'captura_sabadell_activa';
  static const _paqueteSabadell = 'com.grupobancsabadell.bancamovil';
  // Packages alternativos del Sabadell (pueden variar)
  static const _paquetesSabadell = {
    'com.grupobancsabadell.bancamovil',
    'com.sabadell.particulares',
    'es.bancsabadell.empresas',
    'com.bancsabadell.wallet',
  };

  StreamSubscription<ServiceNotificationEvent>? _sub;
  bool _activo = false;

  bool get activo => _activo;

  Future<bool> tienePermiso() async {
    try {
      return await NotificationListenerService.isPermissionGranted();
    } catch (_) {
      return false;
    }
  }

  Future<void> solicitarPermiso() async {
    try {
      await NotificationListenerService.requestPermission();
    } catch (e) {
      debugPrint('Error solicitando permiso: $e');
    }
  }

  Future<bool> estaActivada() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefActivo) ?? false;
  }

  Future<void> setActivada(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefActivo, v);
    if (v) {
      await iniciar();
    } else {
      await detener();
    }
  }

  /// Inicia la escucha si hay permiso.
  Future<bool> iniciar() async {
    if (_activo) return true;
    final permiso = await tienePermiso();
    if (!permiso) return false;

    try {
      _sub = NotificationListenerService.notificationsStream.listen(
        _onNotificacion,
        onError: (e) => debugPrint('Error en stream de notis: $e'),
      );
      _activo = true;
      return true;
    } catch (e) {
      debugPrint('Error iniciando captura: $e');
      return false;
    }
  }

  Future<void> detener() async {
    await _sub?.cancel();
    _sub = null;
    _activo = false;
  }

  void _onNotificacion(ServiceNotificationEvent event) async {
    // Filtramos: solo notificaciones del Sabadell
    final pkg = event.packageName ?? '';
    final esSabadell = _paquetesSabadell.contains(pkg) ||
        pkg.toLowerCase().contains('sabadell');
    if (!esSabadell) return;

    // Combinamos título + contenido para tener el texto completo
    final titulo = (event.title ?? '').trim();
    final contenido = (event.content ?? '').trim();
    final texto = [titulo, contenido].where((s) => s.isNotEmpty).join(' ').trim();
    if (texto.isEmpty) return;

    try {
      await ServicioMovimientos.instance.procesar(texto);
    } catch (e) {
      debugPrint('Error procesando notificación: $e');
    }
  }

  /// Para testing manual: procesa un texto como si fuera una notificación.
  Future<void> procesarTextoManual(String texto) async {
    await ServicioMovimientos.instance.procesar(texto);
  }
}
