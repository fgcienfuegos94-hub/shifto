import 'dart:convert';
import 'dart:io';
import 'db_helper.dart';

class BackupCodec {
  static const String prefix = 'SHIFTOBK1:';
  static const int maxEncodedChars = 500000;
  static const int maxDecodedBytes = 2000000;

  static String _checksum(List<int> bytes) {
    int hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static String encode(JsonMap data) {
    final jsonBytes = utf8.encode(jsonEncode(data));
    final compressed = zlib.encode(jsonBytes);
    final sum = _checksum(compressed);
    return '$prefix$sum:${base64Url.encode(compressed)}';
  }

  static JsonMap decode(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(prefix)) {
      throw const FormatException('No es un archivo de copia .shiftobackup válido');
    }
    if (trimmed.length > maxEncodedChars) {
      throw const FormatException('Archivo de copia demasiado grande');
    }
    final body = trimmed.substring(prefix.length);
    final sep = body.indexOf(':');
    if (sep != 8) throw const FormatException('Cabecera de copia dañada');

    final expectedSum = body.substring(0, 8).toLowerCase();
    final compressed = base64Url.decode(body.substring(9));
    if (_checksum(compressed) != expectedSum) {
      throw const FormatException('La copia está corrupta o modificada');
    }

    final decompressed = zlib.decode(compressed);
    if (decompressed.length > maxDecodedBytes) {
      throw const FormatException('Contenido excede el tamaño permitido');
    }

    final decoded = jsonDecode(utf8.decode(decompressed));
    if (decoded is! Map<String, dynamic> || decoded['v'] != 1) {
      throw const FormatException('Versión de copia no soportada');
    }
    return decoded;
  }
}
