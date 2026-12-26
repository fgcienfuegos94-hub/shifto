import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/shifto_theme.dart';
import 'db_helper.dart';

class MonthCardExporter {
  static void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w700,
    double maxWidth = 600,
    TextAlign align = TextAlign.left,
    bool centerOnOffset = false,
    double? letterSpacing,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: weight,
          letterSpacing: letterSpacing,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      textAlign: align,
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);

    final pos = centerOnOffset
        ? Offset(offset.dx - tp.width / 2, offset.dy - tp.height / 2)
        : offset;
    tp.paint(canvas, pos);
  }

  /// Genera un PNG limpio del mes actual (nunca incluye notas privadas) y abre el menú compartir.
  static Future<void> shareMonthImage({
    required DateTime month,
    required String locale,
    required List<String> weekdaysShort,
    required ShiftTypeList shifts,
    required DayEntryMap entries,
    required ShiftoPalette palette,
    required bool isDark,
    bool includePartner = false,
    String partnerName = '',
    PartnerEntryMap partnerEntries = const {},
    bool showWatermark = true,
  }) async {
    const int width = 1080;
    const int height = 1360;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    final paint = Paint()..isAntiAlias = true;

    // Fondo Editorial limpio
    paint.color = palette.bg;
    canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), paint);

    const double pad = 54;
    final rawMonth = DateFormat.yMMMM(locale).format(month).toUpperCase();
    final shiftMap = {for (final s in shifts) s.code: s};
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leadingBlanks = DateTime(month.year, month.month, 1).weekday - 1;
    final rowCount = (leadingBlanks + daysInMonth + 6) ~/ 7;

    // Cabecera
    _drawText(
      canvas,
      rawMonth,
      const Offset(pad, 58),
      fontSize: 48,
      color: palette.ink,
      weight: FontWeight.w900,
      maxWidth: 720,
      letterSpacing: 1.5,
    );

    final rightTag = (includePartner && partnerName.isNotEmpty)
        ? 'CON ${partnerName.toUpperCase()}'
        : 'CUADRANTE';
    final tagPainter = TextPainter(
      text: TextSpan(
        text: rightTag,
        style: TextStyle(
          fontSize: 20,
          color: includePartner ? const Color(0xFF5C8D73) : palette.muted,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tagPainter.paint(canvas, Offset(width - pad - tagPainter.width, 76));

    // Línea divisoria superior
    paint.color = palette.gridLine;
    paint.strokeWidth = 2;
    canvas.drawLine(const Offset(pad, 134), Offset(width - pad, 134), paint);

    // Cabecera días de la semana
    final double gridW = width - pad * 2;
    final double cellW = gridW / 7.0;
    for (int i = 0; i < 7; i++) {
      final isWeekend = i >= 5;
      _drawText(
        canvas,
        weekdaysShort[i],
        Offset(pad + i * cellW + cellW / 2, 166),
        fontSize: 22,
        color: isWeekend ? palette.todayHighlight : palette.muted,
        weight: FontWeight.w900,
        centerOnOffset: true,
      );
    }

    // Cuadrícula mensual
    const double gridTop = 196;
    const double gridBottom = 1040;
    final double cellH = (gridBottom - gridTop) / rowCount;
    final double gap = palette.cellGap > 0 ? 8.0 : 0.0;
    final double radius = palette.cellRadius > 0 ? 14.0 : 0.0;

    final usedCounts = <String, int>{};

    for (int idx = 0; idx < rowCount * 7; idx++) {
      final col = idx % 7;
      final row = idx ~/ 7;
      final dayNum = idx - leadingBlanks + 1;
      final isWeekend = col >= 5;
      final rect = Rect.fromLTWH(
        pad + col * cellW + gap / 2,
        gridTop + row * cellH + gap / 2,
        cellW - gap,
        cellH - gap,
      );

      if (dayNum < 1 || dayNum > daysInMonth) {
        if (gap == 0) {
          paint.style = PaintingStyle.stroke;
          paint.strokeWidth = 1.2;
          paint.color = palette.gridLine.withAlpha(90);
          canvas.drawRect(rect, paint);
        }
        continue;
      }

      final dk =
          '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
      final entry = entries[dk];
      final code = entry?.shiftCode;
      final shift = code != null ? shiftMap[code] : null;
      final isHol = entry?.isHoliday ?? false;
      final partner = includePartner ? partnerEntries[dk] : null;
      if (code != null) usedCounts[code] = (usedCounts[code] ?? 0) + 1;

      final Color? shCol = shift != null ? palette.shiftColor(Color(shift.colorValue), isDark: isDark) : null;
      Color bg = palette.surface;
      if (shCol != null) {
        bg = palette.cellVisual == CellVisualMode.fullSolid
            ? shCol
            : shCol.withAlpha(isDark ? 90 : 62);
      } else if (isWeekend) {
        bg = Color.alphaBlend(
          isDark ? Colors.white.withAlpha(10) : Colors.black.withAlpha(10),
          palette.surface,
        );
      }

      paint.style = PaintingStyle.fill;
      paint.color = bg;
      if (radius > 0) {
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
      } else {
        canvas.drawRect(rect, paint);
      }

      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = 1.6;
      paint.color = (palette.isNeon && shCol != null) ? shCol : palette.gridLine;
      if (radius > 0) {
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
      } else {
        canvas.drawRect(rect, paint);
      }

      final bool solidFg = palette.cellVisual == CellVisualMode.fullSolid && shCol != null;
      final Color numColor = isHol
          ? (solidFg ? ShiftoPalette.contrastText(shCol) : const Color(0xFFD96B52))
          : (solidFg ? ShiftoPalette.contrastText(shCol) : palette.ink);
      final Color codeColor = solidFg
          ? ShiftoPalette.contrastText(shCol)
          : (isDark && shCol != null ? shCol : palette.ink);

      _drawText(
        canvas,
        '$dayNum',
        Offset(rect.left + 12, rect.top + 10),
        fontSize: 22,
        color: numColor,
        weight: isHol ? FontWeight.w900 : FontWeight.w700,
      );

      if (isHol) {
        _drawText(
          canvas,
          'F',
          Offset(rect.right - 22, rect.top + 11),
          fontSize: 16,
          color: solidFg ? ShiftoPalette.contrastText(shCol) : const Color(0xFFD96B52),
          weight: FontWeight.w900,
        );
      }

      if (shift != null) {
        _drawText(
          canvas,
          shift.code,
          Offset(rect.center.dx, rect.center.dy + (includePartner ? 0 : 8)),
          fontSize: includePartner ? 38 : 44,
          color: codeColor,
          weight: FontWeight.w900,
          centerOnOffset: true,
        );
      }

      if (includePartner) {
        final barRect = Rect.fromLTWH(rect.left + 2, rect.bottom - 28, rect.width - 4, 26);
        paint.style = PaintingStyle.fill;
        paint.color = partner != null ? Color(partner.colorValue) : palette.gridLine.withAlpha(90);
        canvas.drawRect(barRect, paint);
        _drawText(
          canvas,
          partner?.shiftCode ?? '·',
          barRect.center,
          fontSize: 16,
          color: partner != null ? ShiftoPalette.contrastText(Color(partner.colorValue)) : palette.muted,
          weight: FontWeight.w900,
          centerOnOffset: true,
        );
      }
    }

    // Leyenda inferior de turnos
    final legendShifts = shifts.where((s) => (usedCounts[s.code] ?? 0) > 0).toList();
    final shownShifts = legendShifts.isNotEmpty ? legendShifts : shifts;

    double lx = pad;
    double ly = 1074;
    for (final sh in shownShifts.take(6)) {
      final count = usedCounts[sh.code] ?? 0;
      final label = count > 0 ? '${sh.code} · ${sh.name} ($count)' : '${sh.code} · ${sh.name}';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: palette.ink),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final pillW = tp.width + 44;
      if (lx + pillW > width - pad) {
        lx = pad;
        ly += 56;
      }
      final pillRect = Rect.fromLTWH(lx, ly, pillW, 44);
      paint.style = PaintingStyle.fill;
      paint.color = palette.surface;
      canvas.drawRRect(RRect.fromRectAndRadius(pillRect, const Radius.circular(10)), paint);
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = 1.5;
      paint.color = palette.gridLine;
      canvas.drawRRect(RRect.fromRectAndRadius(pillRect, const Radius.circular(10)), paint);

      paint.style = PaintingStyle.fill;
      paint.color = palette.shiftColor(Color(sh.colorValue), isDark: isDark);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(lx + 10, ly + 11, 20, 22), const Radius.circular(4)), paint);

      tp.paint(canvas, Offset(lx + 36, ly + 9));
      lx += pillW + 14;
    }

    if (showWatermark) {
// Pie discreto "Hecho con Shifto"
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 1.5;
    paint.color = palette.gridLine;
    canvas.drawLine(const Offset(pad, 1265), Offset(width - pad, 1265), paint);

    // Micro-logo 3 bloques
    paint.style = PaintingStyle.fill;
    const double logoY = 1292;
    paint.color = const Color(0xFFE5A93B);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(pad, logoY, 16, 16), const Radius.circular(3)), paint);
    paint.color = const Color(0xFFD96B52);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(pad + 20, logoY, 16, 16), const Radius.circular(3)), paint);
    paint.color = const Color(0xFF4A6FA5);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(pad + 40, logoY, 16, 16), const Radius.circular(3)), paint);

    _drawText(
      canvas,
      'Hecho con Shifto',
      const Offset(pad + 68, 1287),
      fontSize: 22,
      color: palette.muted,
      weight: FontWeight.w700,
    );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;

    final dir = await getTemporaryDirectory();
    final stamp = '${month.year}_${month.month.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/shifto_$stamp.png');
    await file.writeAsBytes(byteData.buffer.asUint8List());

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Cuadrante $rawMonth · Shifto',
      text: 'Mi cuadrante de $rawMonth',
    );
  }
}
