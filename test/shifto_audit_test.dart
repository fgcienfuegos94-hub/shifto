import 'package:shifto/data/billing_service.dart';
import 'package:shifto/widgets/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shifto/data/backup_codec.dart';
import 'package:shifto/data/calendar_importer.dart';
import 'package:shifto/data/db_helper.dart';
import 'package:shifto/data/partner_codec.dart';
import 'package:shifto/l10n/app_strings.dart';
import 'package:shifto/theme/shifto_theme.dart';

void main() {
  group('Auditoría Shifto v0.6.0', () {
    test('BackupCodec (.shiftobck): integridad, checksum y benchmark 1 año + 500 notas', () {
      final entries = List.generate(365, (i) {
        final d = DateTime(2026, 1, 1).add(Duration(days: i));
        final dk = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        return {'d': dk, 'c': ['M', 'T', 'N'][i % 3], 'xh': i % 15 == 0 ? 2.0 : 0.0};
      });
      final notes = List.generate(500, (i) => {'d': '2026-06-01', 't': 'Nota #$i', 'ok': i % 2});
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

      expect(sw.elapsedMilliseconds, lessThan(250));
      expect(encoded.startsWith(BackupCodec.prefix), isTrue);
      expect((decoded['entries'] as List).length, 365);
      expect((decoded['notes'] as List).length, 500);

      final lastChar = encoded[encoded.length - 1];
      final tampered = encoded.substring(0, encoded.length - 1) + (lastChar == 'A' ? 'B' : 'A');
      expect(() => BackupCodec.decode(tampered), throwsFormatException);
    });

    test('PartnerCodec: rechaza formatos inválidos', () {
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
      expect(ics.contains('SECRETO_PRIVADO'), isFalse);
      expect('BEGIN:VEVENT'.allMatches(ics).length, 365);
    });

    test('Estilo Neón: claro y oscuro distintos + color propio para cada turno', () {
      final neonDark = ShiftoPalette.resolve(ShiftoStyle.neon, true);
      final neonLight = ShiftoPalette.resolve(ShiftoStyle.neon, false);

      expect(neonDark.isProOnly, isTrue);
      expect(neonDark.isNeon, isTrue);
      expect(neonDark.bg, isNot(equals(neonLight.bg)));
      expect(neonDark.surface, isNot(equals(neonLight.surface)));

      final mCol = neonDark.shiftColor(const Color(0xFFE5A93B), isDark: true);
      final tCol = neonDark.shiftColor(const Color(0xFFD96B52), isDark: true);
      final nCol = neonDark.shiftColor(const Color(0xFF4A6FA5), isDark: true);
      expect({mCol.toARGB32(), tCol.toARGB32(), nCol.toARGB32()}.length, 3);
    });

    test('Localización completa en 6 idiomas', () {
      for (final code in ['es', 'en', 'fr', 'de', 'it', 'pt']) {
        final s = AppStrings(code);
        expect(s.weekdaysShort.length, 7);
        expect(s.settingsBackupTitle.contains('.shiftobck'), isTrue);
      }
    });

    test('Fase 3: ID de producto Google Play Billing y acciones de Onboarding', () {
      expect(BillingService.proProductId, 'shifto_pro_unlock');
      expect(OnboardingAction.values.length, 3);
    });
  });
}
