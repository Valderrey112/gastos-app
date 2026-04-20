// Parser de notificaciones Banco Sabadell.
// Basado en muestras reales capturadas del dispositivo del usuario.
//
// Tipos reconocidos:
//   1. Compra con tarjeta:
//      "Nueva compra de {IMPORTE} EUR {COMERCIO}, {PAIS}, realizada el {DD}/{MMM} a las {HH:MM} h."
//   2. Compra con Bizum:
//      "Te informamos de que acabas de realizar una compra con Bizum de {IMPORTE} EUR de tu cuenta terminada en {XXXX} en {COMERCIO}..."
//   3. Bizum recibido:
//      "Has recibido un Bizum de {IMPORTE} EUR de {NOMBRE}."
//   4. Devolución Bizum:
//      "Te informamos de que acabas de recibir una devolución con Bizum de {IMPORTE} EUR en tu cuenta terminada en {XXXX} de {COMERCIO}..."
//   5. Devolución tarjeta:
//      "Devolución efectuada el {DD/MM/YYYY} por importe {IMPORTE} EUR de compra realizada en {COMERCIO}..."
//
// Se ignoran mensajes de saldo, KYC, correspondencia, informes fiscales, "no dejes tu compra a medias".

import '../models/models.dart';

enum TipoParseo {
  compraTarjeta,
  compraBizum,
  bizumRecibido,
  devolucionBizum,
  devolucionTarjeta,
  desconocido,
  ignorado,
}

class ResultadoParser {
  final TipoParseo tipo;
  final double? importe;
  final String? comercio;
  final String? pais;
  final DateTime? fecha;
  final TipoMovimiento? movimiento; // gasto / ingreso
  final bool esDevolucion;
  final String textoOriginal;
  final String? motivoIgnorado;

  ResultadoParser({
    required this.tipo,
    this.importe,
    this.comercio,
    this.pais,
    this.fecha,
    this.movimiento,
    this.esDevolucion = false,
    required this.textoOriginal,
    this.motivoIgnorado,
  });

  bool get esValido =>
      tipo != TipoParseo.desconocido &&
      tipo != TipoParseo.ignorado &&
      importe != null &&
      importe! > 0;

  ResultadoParser.desconocido(String texto)
      : this(tipo: TipoParseo.desconocido, textoOriginal: texto);

  ResultadoParser.ignorado(String texto, String motivo)
      : this(
          tipo: TipoParseo.ignorado,
          textoOriginal: texto,
          motivoIgnorado: motivo,
        );
}

class ParserSabadell {
  // Patrones que indican que NO es un movimiento (ignorar)
  static final _patronesIgnorar = <RegExp, String>{
    RegExp(r'saldo en descubierto', caseSensitive: false):
        'Aviso de saldo en descubierto',
    RegExp(r'cuestionario.*KYC|KYC.*cuestionario', caseSensitive: false):
        'Trámite KYC',
    RegExp(r'no dejes tu compra.*a medias', caseSensitive: false):
        'Recordatorio de Bizum incompleto',
    RegExp(r'área de correspondencia|correspondencia.*BSOnline',
            caseSensitive: false):
        'Correspondencia bancaria',
    RegExp(r'informe fiscal', caseSensitive: false): 'Informe fiscal',
    RegExp(r'cambio de\s', caseSensitive: false):
        'Notificación de cambio de condiciones',
    RegExp(r'banca\s?distancia', caseSensitive: false):
        'Aviso de banca a distancia',
  };

  // Regex principales
  //
  // Compra tarjeta: "Nueva compra de 28,99 EUR STEAMGAMES.COM 4259522, DE, realizada el 25/FEB a las 00:09 h."
  static final _reCompraTarjeta = RegExp(
    r'Nueva compra de\s+([\d]+[,.]\d{1,2})\s+EUR\s+(.+?),\s*([A-Z]{2}),\s+realizada el\s+(\d{1,2})[/\s]([A-Z]{3})\s+a las\s+(\d{1,2}):(\d{2})',
    caseSensitive: false,
  );

  // Compra Bizum: "Te informamos de que acabas de realizar una compra con Bizum de 57,55 EUR de tu cuenta terminada en 4636 en LA CASA DE LAS GOLOSINAS"
  // Nota: cuenta_terminada_en es un número de 4 dígitos. Luego viene "en <comercio>"
  static final _reCompraBizum = RegExp(
    r'acabas de realizar una compra con Bizum de\s+([\d]+[,.]\d{1,2})\s+EUR\s+de tu cuenta terminada en\s+\d+\s+en\s+(.+?)(?:\.\.\.|\.|$)',
    caseSensitive: false,
    dotAll: true,
  );

  // Bizum recibido: "Has recibido un Bizum de 50,00 EUR de Adriana C.F.."
  // El fin está marcado por doble punto final o fin de cadena. Permitimos nombres con puntos.
  static final _reBizumRecibido = RegExp(
    r'Has recibido un Bizum de\s+([\d]+[,.]\d{1,2})\s+EUR\s+de\s+(.+?)\.?\s*$',
    caseSensitive: false,
  );

  // Devolución Bizum: "acabas de recibir una devolución con Bizum de 6,55 EUR en tu cuenta terminada en 4636 de LA ..."
  static final _reDevolucionBizum = RegExp(
    r'acabas de recibir una devolución con Bizum de\s+([\d]+[,.]\d{1,2})\s+EUR\s+en tu cuenta terminada en\s+\d+\s+de\s+(.+?)(?:\.\.\.|\.|$)',
    caseSensitive: false,
    dotAll: true,
  );

  // Devolución tarjeta: "Devolución efectuada el 14/04/2026 por importe 9,89 EUR de compra realizada en WWW.AMAZON* M16XD3X15"
  // Capturamos hasta el fin, antes del posible "Te..." o "..." truncado
  static final _reDevolucionTarjeta = RegExp(
    r'Devolución efectuada el\s+(\d{1,2})/(\d{1,2})/(\d{4})\s+por importe\s+([\d]+[,.]\d{1,2})\s+EUR\s+de compra realizada en\s+(.+?)(?:\.\s*Te\.\.\.|\.\.\.|$)',
    caseSensitive: false,
  );

  static const _meses = {
    'ENE': 1, 'FEB': 2, 'MAR': 3, 'ABR': 4, 'MAY': 5, 'JUN': 6,
    'JUL': 7, 'AGO': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DIC': 12,
  };

  // Regex auxiliar para extraer el comercio de "No dejes tu compra en X a medias..."
  // Estas notis no son movimientos, pero contienen el nombre completo del comercio
  // que suele llegar truncado en la compra Bizum.
  static final _reNoDejes = RegExp(
    r'No dejes tu compra en\s+(.+?)\s+a medias',
    caseSensitive: false,
  );

  /// Extrae el comercio si la notificación es del tipo "No dejes tu compra en X a medias".
  /// Devuelve null si no coincide.
  static String? extraerComercioDeRecordatorio(String texto) {
    final m = _reNoDejes.firstMatch(texto.trim());
    if (m == null) return null;
    return _limpiarComercio(m.group(1)!);
  }

  static ResultadoParser parsear(String texto) {
    final limpio = texto.trim();

    // 1. Descartar ruido
    for (final entrada in _patronesIgnorar.entries) {
      if (entrada.key.hasMatch(limpio)) {
        return ResultadoParser.ignorado(texto, entrada.value);
      }
    }

    // 2. Devolución tarjeta (comprobar antes que compra)
    final mDevTar = _reDevolucionTarjeta.firstMatch(limpio);
    if (mDevTar != null) {
      final importe = _parseImporte(mDevTar.group(4)!);
      final comercio = _limpiarComercio(mDevTar.group(5)!);
      final fecha = DateTime(
        int.parse(mDevTar.group(3)!),
        int.parse(mDevTar.group(2)!),
        int.parse(mDevTar.group(1)!),
      );
      return ResultadoParser(
        tipo: TipoParseo.devolucionTarjeta,
        importe: importe,
        comercio: comercio,
        fecha: fecha,
        movimiento: TipoMovimiento.ingreso,
        esDevolucion: true,
        textoOriginal: texto,
      );
    }

    // 3. Devolución Bizum
    final mDevBiz = _reDevolucionBizum.firstMatch(limpio);
    if (mDevBiz != null) {
      final importe = _parseImporte(mDevBiz.group(1)!);
      final comercio = _limpiarComercio(mDevBiz.group(2)!);
      return ResultadoParser(
        tipo: TipoParseo.devolucionBizum,
        importe: importe,
        comercio: comercio,
        fecha: DateTime.now(),
        movimiento: TipoMovimiento.ingreso,
        esDevolucion: true,
        textoOriginal: texto,
      );
    }

    // 4. Bizum recibido
    final mBizRec = _reBizumRecibido.firstMatch(limpio);
    if (mBizRec != null) {
      final importe = _parseImporte(mBizRec.group(1)!);
      final de = _limpiarComercio(mBizRec.group(2)!);
      return ResultadoParser(
        tipo: TipoParseo.bizumRecibido,
        importe: importe,
        comercio: de,
        fecha: DateTime.now(),
        movimiento: TipoMovimiento.ingreso,
        textoOriginal: texto,
      );
    }

    // 5. Compra Bizum
    final mCompBiz = _reCompraBizum.firstMatch(limpio);
    if (mCompBiz != null) {
      final importe = _parseImporte(mCompBiz.group(1)!);
      final comercio = _limpiarComercio(mCompBiz.group(2)!);
      return ResultadoParser(
        tipo: TipoParseo.compraBizum,
        importe: importe,
        comercio: comercio,
        fecha: DateTime.now(),
        movimiento: TipoMovimiento.gasto,
        textoOriginal: texto,
      );
    }

    // 6. Compra tarjeta
    final mCompTar = _reCompraTarjeta.firstMatch(limpio);
    if (mCompTar != null) {
      final importe = _parseImporte(mCompTar.group(1)!);
      final comercio = _limpiarComercio(mCompTar.group(2)!);
      final pais = mCompTar.group(3)!.toUpperCase();
      final dia = int.parse(mCompTar.group(4)!);
      final mesCode = mCompTar.group(5)!.toUpperCase();
      final hora = int.parse(mCompTar.group(6)!);
      final minuto = int.parse(mCompTar.group(7)!);
      final mes = _meses[mesCode] ?? DateTime.now().month;
      final ahora = DateTime.now();
      var anio = ahora.year;
      // Si el mes de la noti es futuro (p. ej. estamos en enero y pone DIC), es del año pasado
      if (mes > ahora.month + 1) anio = ahora.year - 1;
      final fecha = DateTime(anio, mes, dia, hora, minuto);
      return ResultadoParser(
        tipo: TipoParseo.compraTarjeta,
        importe: importe,
        comercio: comercio,
        pais: pais,
        fecha: fecha,
        movimiento: TipoMovimiento.gasto,
        textoOriginal: texto,
      );
    }

    return ResultadoParser.desconocido(texto);
  }

  static double _parseImporte(String raw) {
    return double.parse(raw.replaceAll(',', '.'));
  }

  static String _limpiarComercio(String raw) {
    var s = raw.trim();
    // Eliminar códigos numéricos largos al final estilo "STEAMGAMES.COM 4259522"
    s = s.replaceAll(RegExp(r'\s+\d{4,}$'), '');
    // Quitar asteriscos y códigos tipo "WWW.AMAZON* M16XD3X15"
    s = s.replaceAll(RegExp(r'\*\s*[A-Z0-9]+$'), '');
    // Normalizar espacios
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    // Quitar punto final si queda
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    return s;
  }

  /// Normaliza un nombre de comercio para matching con reglas y deduplicación.
  /// Ej: "WWW.AMAZON" -> "AMAZON", "GOOGLE*GOOGLE PLAY APP" -> "GOOGLE PLAY"
  static String normalizarComercio(String comercio) {
    var s = comercio.toUpperCase().trim();
    s = s.replaceAll(RegExp(r'^WWW\.'), '');
    s = s.replaceAll(RegExp(r'\.(COM|ES|NET|ORG)$'), '');
    s = s.replaceAll(RegExp(r'GOOGLE\*'), '');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  /// Genera un hash reproducible para detectar duplicados
  static String generarHash(double importe, String comercio, DateTime fecha) {
    final fechaStr = '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-'
        '${fecha.day.toString().padLeft(2, '0')}T${fecha.hour.toString().padLeft(2, '0')}:'
        '${fecha.minute.toString().padLeft(2, '0')}';
    final imp = importe.toStringAsFixed(2);
    final com = normalizarComercio(comercio);
    return '$imp|$com|$fechaStr';
  }
}
