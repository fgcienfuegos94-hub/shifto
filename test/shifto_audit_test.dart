import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifto/data/backup_codec.dart';
import 'package:shifto/data/calendar_importer.dart';
import 'package:shifto/data/db_helper.dart';
import 'package:shifto/data/partner_codec.dart';
import 'package:shifto/l10n/app_strings.dart';
import 'package:shifto/theme/shifto_theme.dart';

void main() {
  group('Auditoría de seguridad, integridad y lógica', () {
    test('Festivos nacionales de España 2026-2028 (offline)', () {
      final h2026 = DbHelper.spainNationalHolidays(2026);
      final h2027 = DbHelper.spainNationalHolidays(2027);
      final h2028 = DbHelper.spainNationalHolidays(2028);

      expect(h2026.length, 10);
      expect(h2026.toSet().length, 10);
      expect(h2026, contains('2026-04-03')); // Viernes Santo 2026
      expect(h2027, contains('2027-03-26')); // Viernes Santo 2027
      expect(h2028, contains('2028-04-14')); // Viernes Santo 2028
      expect(h2026, contains('2026-12-25'));
    });

    test('BackupCodec (.shiftobck): integridad, checksum y benchmark 1 año + 500 notas', () {
      final entries = List.generate(365, (i) {
        final d = DateTime(2026, 1, 1).add(Duration(days: i));
        final dk = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        return {'d': dk, 'c': ['M', 'T', 'N'][i % 3], 'xh': i % 15 == 0 ? 2.0 : 0.0};
      });
      final notes = List.generate(500, (i) => {'d': '2026-06-01', 't': 'Nota de prueba #$i', 'ok': i % 2});
      final payload = {
        'v': 1,
        'exportedAt': 1700000000000,
        'shifts': [
          {'code': 'M', 'name': 'Mañana', 'color_value': 0xFFE5A93B, 'hours': 8, 'schedule': '06-14', 'sort_order': 0, 'annual_quota': 0},
        ],
        'entries': entries,
        'notes': notes,
      };

      final sw = Stopwatch()..start();
      final encoded = BackupCodec.encode(payload);
      final decoded = BackupCodec.decode(encoded);
      sw.stop();

      // Benchmark: codificar y decodificar un año completo + 500 notas debe tardar menos de 250 ms
      expect(sw.elapsedMilliseconds, lessThan(250));
      expect(encoded.startsWith(BackupCodec.prefix), isTrue);
      expect((decoded['entries'] as List).length, 365);
      expect((decoded['notes'] as List).length, 500);

      // Prueba de manipulación (1 byte alterado debe fallar por checksum)
      final lastChar = encoded[encoded.length - 1];
      final tampered = encoded.substring(0, encoded.length - 1) + (lastChar == 'A' ? 'B' : 'A');
      expect(() => BackupCodec.decode(tampered), throwsFormatException);
    });

    test('PartnerCodec: rechaza formatos inválidos o manipulados', () {
      expect(() => PartnerCodec.decode('BASURA:12345'), throwsFormatException);
      expect(() => PartnerCodec.decode('${PartnerCodec.prefix}00000000:not_valid_base64'), throwsFormatException);
    });

    test('Exportación .ics: 365 días sin notas privadas y benchmark', () {
      final entries = <String, DayEntry>{};
      for (int i = 0; i < 365; i++) {
        final d = DateTime(2026, 1, 1).add(Duration(days: i));
        final dk = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        entries[dk] = DayEntry(dateKey: dk, shiftCode: 'M', note: 'SECRETO_PRIVADO');
      }

      final sw = Stopwatch()..start();
      final ics = CalendarImporter.buildIcs(
        year: 2026,
        shifts: DbHelper.defaultShifts,
        entries: entries,
      );
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(150));
      expect(ics.startsWith('BEGIN:VCALENDAR'), isTrue);
      expect(ics.trim().endsWith('END:VCALENDAR'), isTrue);
      expect(ics.contains('SECRETO_PRIVADO'), isFalse);
      expect('BEGIN:VEVENT'.allMatches(ics).length, 365);
    });

    test('Estilos visuales (7 diseños incluido Neón Pro)', () {
      expect(ShiftoStyle.values.length, 7);
      for (final st in ShiftoStyle.values) {
        for (final dark in [false, true]) {
          final p = ShiftoPalette.resolve(st, dark);
          expect(p.name.isNotEmpty, isTrue);
          expect(p.subtitle.isNotEmpty, isTrue);
        }
      }
      final neon = ShiftoPalette.resolve(ShiftoStyle.neon, true);
      expect(neon.isProOnly, isTrue);
      expect(neon.forceDark, isTrue);
      expect(neon.isNeon, isTrue);
      expect(neon.useMonoFont, isTrue);
      expect(neon.shiftColor(const Color(0xFFE5A93B), code: 'M'), const Color(0xFF00F0FF));
      expect(neon.shiftColor(const Color(0xFFD96B52), code: 'T'), const Color(0xFFFF2E93));
    });

    test('Localización completa en 6 idiomas (ES, EN, FR, DE, IT, PT)', () {
      for (final code in ['es', 'en', 'fr', 'de', 'it', 'pt']) {
        final s = AppStrings(code);
        expect(s.weekdaysShort.length, 7);
        expect(s.tabMonth.isNotEmpty, isTrue);
        expect(s.settingsBackupTitle.contains('.shiftobck'), isTrue);
        expect(s.appearance.contains('7'), isTrue);
      }
    });
  });
}
