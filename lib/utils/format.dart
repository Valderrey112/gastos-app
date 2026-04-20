import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final formatoEuro = NumberFormat.currency(locale: 'es_ES', symbol: '€', decimalDigits: 2);
final formatoEuroCorto = NumberFormat.currency(locale: 'es_ES', symbol: '€', decimalDigits: 0);
final formatoFecha = DateFormat('d MMM y', 'es_ES');
final formatoFechaCorta = DateFormat('d MMM', 'es_ES');
final formatoFechaHora = DateFormat('d MMM · HH:mm', 'es_ES');
final formatoMes = DateFormat('MMMM y', 'es_ES');

String nombreMes(DateTime d) {
  final s = formatoMes.format(d);
  return s[0].toUpperCase() + s.substring(1);
}

String relativoDesde(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'hace ${diff.inHours} h';
  if (diff.inDays < 7) return 'hace ${diff.inDays} d';
  return formatoFechaCorta.format(d);
}

const iconosDisponibles = <IconData>[
  Icons.restaurant,
  Icons.home_outlined,
  Icons.directions_car_outlined,
  Icons.movie_outlined,
  Icons.favorite_outline,
  Icons.checkroom_outlined,
  Icons.receipt_long_outlined,
  Icons.pets_outlined,
  Icons.local_cafe_outlined,
  Icons.shopping_bag_outlined,
  Icons.school_outlined,
  Icons.flight_takeoff_outlined,
  Icons.sports_esports_outlined,
  Icons.fitness_center_outlined,
  Icons.child_friendly_outlined,
  Icons.card_giftcard_outlined,
  Icons.build_outlined,
  Icons.local_gas_station_outlined,
  Icons.phone_android_outlined,
  Icons.music_note_outlined,
  Icons.book_outlined,
  Icons.work_outline,
  Icons.savings_outlined,
  Icons.undo,
  Icons.arrow_downward,
  Icons.subscriptions_outlined,
  Icons.beach_access_outlined,
  Icons.directions_bike_outlined,
  Icons.computer_outlined,
  Icons.camera_alt_outlined,
  Icons.more_horiz,
];

const coloresDisponibles = <int>[
  0xFFD97757,
  0xFF7A8C62,
  0xFF5B7C99,
  0xFFB4656F,
  0xFFC4756B,
  0xFF8B6F8E,
  0xFF6B7280,
  0xFFA68B5B,
  0xFF5C6B48,
  0xFF7C8DA6,
  0xFF9C7B7B,
  0xFF9CA3AF,
];
