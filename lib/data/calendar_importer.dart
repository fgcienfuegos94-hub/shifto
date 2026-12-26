import 'db_helper.dart';

typedef ImportedEventList = List<ImportedCalendarEvent>;
typedef ImportedGroupList = List<ImportedTitleGroup>;

class ImportedCalendarEvent {
  final String dateKey;
  final String title;

  const ImportedCalendarEvent({required this.dateKey, required this.title});
}

class ImportedTitleGroup {
  final String title;
  final List<String> dateKeys;

  const ImportedTitleGroup({required this.title, required this.dateKeys});
}

class CalendarImporter {
  static const String actionIgnore = '__IGNORE__';
  static const String actionNote = '__NOTE__';
  static const int maxIcsChars = 2000000;
  static const int maxEvents = 4000;

  static String _cleanTitle(String raw) {
    final unescaped = raw
        .replaceAll(r'\n', ' ')
        .replaceAll(r'\N', ' ')
        .replaceAll(r'\,', ',')
        .replaceAll(r'\;', ';')
        .replaceAll(r'\\', r'\')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
        .trim();
    return unescaped.length > 80 ? unescaped.substring(0, 80) : unescaped;
  }

  static DateTime? _parseIcsDate(String rawVal) {
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(rawVal.trim());
    if (m == null) return null;
    final y = int.tryParse(m.group(1)!);
    final mo = int.tryParse(m.group(2)!);
    final d = int.tryParse(m.group(3)!);
    if (y == null || mo == null || d == null) return null;
    if (y < 2000 || y > 2100 || mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return DateTime(y, mo, d);
  }

  static String _fmtKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Parsea archivos estándar .ics (Google Calendar, Apple, Outlook, apps de turnos).
  static ImportedEventList parseIcs(String raw, {int? filterYear}) {
    if (raw.length > maxIcsChars) {
      throw const FormatException('Archivo .ics demasiado grande (máx. 2 MB)');
    }
    if (!raw.contains('BEGIN:VCALENDAR')) {
      throw const FormatException('No es un archivo de calendario .ics válido');
    }

    // Desplegar líneas continuadas según RFC 5545
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rawLines = normalized.split('\n');
    final lines = <String>[];
    for (final line in rawLines) {
      if ((line.startsWith(' ') || line.startsWith('\t')) && lines.isNotEmpty) {
        lines[lines.length - 1] += line.substring(1);
      } else {
        lines.add(line);
      }
    }

    final events = <ImportedCalendarEvent>[];
    bool inEvent = false;
    String? summary;
    DateTime? startDate;
    DateTime? endDate;
    bool startIsDateOnly = false;

    for (final line in lines) {
      if (events.length >= maxEvents) break;
      final upper = line.toUpperCase();
      if (upper == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = null;
        startDate = null;
        endDate = null;
        startIsDateOnly = false;
        continue;
      }
      if (upper == 'END:VEVENT') {
        if (inEvent && summary != null && summary.isNotEmpty && startDate != null) {
          int span = 1;
          if (startIsDateOnly && endDate != null) {
            final diff = endDate.difference(startDate).inDays;
            if (diff > 1) span = diff.clamp(1, 31);
          }
          for (int i = 0; i < span; i++) {
            final d = DateTime(startDate.year, startDate.month, startDate.day + i);
            if (filterYear == null || d.year == filterYear) {
              events.add(ImportedCalendarEvent(dateKey: _fmtKey(d), title: summary));
            }
          }
        }
        inEvent = false;
        continue;
      }
      if (!inEvent) continue;

      final colon = line.indexOf(':');
      if (colon <= 0) continue;
      final propPart = line.substring(0, colon).toUpperCase();
      final valPart = line.substring(colon + 1);

      if (propPart == 'SUMMARY' || propPart.startsWith('SUMMARY;')) {
        summary = _cleanTitle(valPart);
      } else if (propPart == 'DTSTART' || propPart.startsWith('DTSTART;')) {
        startIsDateOnly = propPart.contains('VALUE=DATE') || !valPart.contains('T');
        startDate = _parseIcsDate(valPart);
      } else if (propPart == 'DTEND' || propPart.startsWith('DTEND;')) {
        endDate = _parseIcsDate(valPart);
      }
    }
    return events;
  }

  /// Agrupa eventos por título para mapearlos de golpe.
  static ImportedGroupList groupEvents(ImportedEventList events) {
    final map = <String, List<String>>{};
    for (final e in events) {
      map.putIfAbsent(e.title, () => <String>[]).add(e.dateKey);
    }
    final groups = map.entries
        .map((entry) => ImportedTitleGroup(title: entry.key, dateKeys: entry.value))
        .toList();
    groups.sort((a, b) => b.dateKeys.length.compareTo(a.dateKeys.length));
    return groups;
  }

  /// Sugiere automáticamente si un título es un turno conocido o una nota.
  static String guessAction(ImportedTitleGroup group, ShiftTypeList shifts) {
    final t = group.title.trim().toLowerCase();
    for (final s in shifts) {
      if (t == s.code.toLowerCase() || t == s.name.toLowerCase()) return s.code;
    }
    for (final s in shifts) {
      final n = s.name.toLowerCase();
      if (n.length >= 4 && t.contains(n)) return s.code;
    }
    final codes = shifts.map((s) => s.code).toSet();
    if (codes.contains('M') && (t.contains('mañana') || t.contains('manana') || t.contains('morning') || t.contains('matin') || t.contains('früh'))) {
      return 'M';
    }
    if (codes.contains('T') && (t.contains('tarde') || t.contains('afternoon') || t.contains('spät'))) {
      return 'T';
    }
    if (codes.contains('N') && (t.contains('noche') || t.contains('night') || t.contains('nuit') || t.contains('nacht'))) {
      return 'N';
    }
    if (codes.contains('V') && (t.contains('vacacion') || t.contains('vacation') || t.contains('urlaub') || t.contains('congé'))) {
      return 'V';
    }
    if (group.dateKeys.length <= 2) return actionNote;
    return actionIgnore;
  }

  static String _escapeIcs(String s) {
    return s
        .replaceAll(r'\', r'\\')
        .replaceAll(';', r'\;')
        .replaceAll(',', r'\,')
        .replaceAll('\n', ' ');
  }

  /// Exporta los turnos del año a formato estándar .ics (nunca incluye notas privadas).
  static String buildIcs({
    required int year,
    required ShiftTypeList shifts,
    required DayEntryMap entries,
  }) {
    final shiftMap = {for (final s in shifts) s.code: s};
    final keys = entries.keys.where((k) => k.startsWith('$year-') && entries[k]?.shiftCode != null).toList()..sort();
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//Shifto//Calendar//EN')
      ..writeln('CALSCALE:GREGORIAN')
      ..writeln('X-WR-CALNAME:Shifto $year');

    for (final k in keys) {
      final code = entries[k]!.shiftCode!;
      final sh = shiftMap[code];
      final parts = k.split('-');
      if (parts.length != 3) continue;
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y == null || m == null || d == null) continue;
      final start = DateTime(y, m, d);
      final end = DateTime(y, m, d + 1);
      String fmtIcs(DateTime dt) =>
          '${dt.year.toString().padLeft(4, '0')}${dt.month.toString().padLeft(2, '0')}${dt.day.toString().padLeft(2, '0')}';

      final summary = sh != null
          ? (sh.schedule.isNotEmpty ? '${sh.name} (${sh.schedule})' : sh.name)
          : code;

      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:shifto-$k-$code@shifto.app')
        ..writeln('DTSTART;VALUE=DATE:${fmtIcs(start)}')
        ..writeln('DTEND;VALUE=DATE:${fmtIcs(end)}')
        ..writeln('SUMMARY:${_escapeIcs(summary)}')
        ..writeln('END:VEVENT');
    }
    buf.writeln('END:VCALENDAR');
    return buf.toString();
  }
}
