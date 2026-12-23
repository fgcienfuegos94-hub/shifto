import 'dart:convert';
import 'dart:io';
import 'db_helper.dart';

class DecodedPartnerSchedule {
  final String ownerName;
  final int year;
  final PartnerEntryMap entries;

  const DecodedPartnerSchedule({
    required this.ownerName,
    required this.year,
    required this.entries,
  });
}

class PartnerCodec {
  static const String prefix = 'SHIFTO1:';
  static const int maxEncodedChars = 24000;
  static const int maxDecodedBytes = 128000;
  static const int maxEntries = 800;

  /// Hash FNV-1a de 32 bits para verificar integridad del paquete.
  static String _checksum(List<int> bytes) {
    int hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static String _cleanLabel(String s, int maxLen) {
    final c = s.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return c.length > maxLen ? c.substring(0, maxLen) : c;
  }

  /// Exporta SOLO turnos (nunca notas privadas) comprimido con zlib y checksum.
  static String encode({
    required String ownerName,
    required int year,
    required ShiftTypeList shifts,
    required DayEntryMap entries,
  }) {
    final shiftMeta = <String, dynamic>{};
    for (final s in shifts) {
      shiftMeta[s.code] = [s.colorValue, _cleanLabel(s.name, 20)];
    }

    final days = <String, String>{};
    for (final e in entries.values) {
      if (e.shiftCode != null && e.dateKey.startsWith('$year-')) {
        days[e.dateKey.substring(5)] = e.shiftCode!; // MM-DD ahorra espacio para QR
      }
    }

    final payload = {
      'v': 1,
      'n': _cleanLabel(ownerName.isEmpty ? 'Pareja' : ownerName, 24),
      'y': year,
      's': shiftMeta,
      'd': days,
    };

    final jsonBytes = utf8.encode(jsonEncode(payload));
    final compressed = zlib.encode(jsonBytes);
    final sum = _checksum(compressed);
    final b64 = base64Url.encode(compressed);
    return '$prefix$sum:$b64';
  }

  /// Decodifica y valida estrictamente archivos .shifto o códigos QR externos.
  static DecodedPartnerSchedule decode(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(prefix)) {
      throw const FormatException('Formato no reconocido (debe comenzar por SHIFTO1:)');
    }
    if (trimmed.length > maxEncodedChars) {
      throw const FormatException('Archivo demasiado grande o alterado');
    }

    final body = trimmed.substring(prefix.length);
    final sep = body.indexOf(':');
    if (sep != 8) {
      throw const FormatException('Cabecera de integridad inválida');
    }

    final expectedSum = body.substring(0, 8).toLowerCase();
    final b64 = body.substring(9);

    final compressed = base64Url.decode(b64);
    if (_checksum(compressed) != expectedSum) {
      throw const FormatException('El código o archivo está dañado o manipulado');
    }

    final decompressed = zlib.decode(compressed);
    if (decompressed.length > maxDecodedBytes) {
      throw const FormatException('Contenido excede el límite seguro');
    }

    final decoded = jsonDecode(utf8.decode(decompressed));
    if (decoded is! Map<String, dynamic> || decoded['v'] != 1) {
      throw const FormatException('Versión de cuadrante no soportada');
    }

    final year = decoded['y'];
    if (year is! int || year < 2020 || year > 2100) {
      throw const FormatException('Año inválido');
    }

    final ownerName = _cleanLabel((decoded['n'] ?? 'Pareja').toString(), 24);
    final rawShifts = decoded['s'];
    final shiftColors = <String, int>{};
    final shiftLabels = <String, String>{};

    if (rawShifts is Map) {
      for (final entry in rawShifts.entries) {
        final code = entry.key.toString().toUpperCase();
        if (!DbHelper.shiftCodeRegex.hasMatch(code)) continue;
        final val = entry.value;
        if (val is List && val.isNotEmpty && val[0] is int) {
          shiftColors[code] = (val[0] as int) | 0xFF000000;
          shiftLabels[code] = val.length > 1 ? _cleanLabel(val[1].toString(), 20) : code;
        }
      }
    }

    final rawDays = decoded['d'];
    if (rawDays is! Map) {
      throw const FormatException('Lista de días inválida');
    }

    final mmddRegex = RegExp(r'^\d{2}-\d{2}$');
    final result = <String, PartnerDayEntry>{};
    int count = 0;

    for (final entry in rawDays.entries) {
      if (count >= maxEntries) break;
      final k = entry.key.toString();
      final code = entry.value.toString().toUpperCase();
      if (!DbHelper.shiftCodeRegex.hasMatch(code)) continue;

      String fullKey;
      if (mmddRegex.hasMatch(k)) {
        fullKey = '$year-$k';
      } else if (DbHelper.dateKeyRegex.hasMatch(k)) {
        fullKey = k;
      } else {
        continue;
      }

      result[fullKey] = PartnerDayEntry(
        dateKey: fullKey,
        shiftCode: code,
        colorValue: shiftColors[code] ?? 0xFF7A7A7A,
        label: shiftLabels[code] ?? code,
      );
      count++;
    }

    return DecodedPartnerSchedule(
      ownerName: ownerName.isEmpty ? 'Pareja' : ownerName,
      year: year,
      entries: result,
    );
  }

  /// Genera un cuadrante de muestra para la Vista Previa Pro del Modo Pareja.
  static PartnerEntryMap buildDemoEntries(int year) {
    final result = <String, PartnerDayEntry>{};
    final pattern = ['T', 'T', 'T', 'T', 'T', null, null, 'M', 'M', 'M', 'M', 'M', null, null];
    final colors = {'M': 0xFFE5A93B, 'T': 0xFFD96B52};
    final labels = {'M': 'Mañana', 'T': 'Tarde'};
    final start = DateTime(year, 1, 1);
    for (int i = 0; i < 365; i++) {
      final d = DateTime(start.year, start.month, start.day + i);
      final code = pattern[i % pattern.length];
      if (code == null) continue;
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      result[key] = PartnerDayEntry(
        dateKey: key,
        shiftCode: code,
        colorValue: colors[code]!,
        label: labels[code]!,
      );
    }
    return result;
  }
}
