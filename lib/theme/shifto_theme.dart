import 'package:flutter/material.dart';

enum ShiftoStyle { editorial, tactil, industrial, solid, zen, agenda }

enum CellVisualMode { flatGrid, softCard, techGrid, fullSolid, pillBadge, leftStripe }

class ShiftoPalette {
  final String name;
  final String subtitle;
  final bool isProOnly;
  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color gridLine;
  final Color todayHighlight;
  final Color navIndicator;
  final double cellRadius;
  final double cellGap;
  final double borderWidth;
  final bool useMonoFont;
  final bool uppercaseHeaders;
  final bool cardShadow;
  final CellVisualMode cellVisual;

  const ShiftoPalette({
    required this.name,
    required this.subtitle,
    required this.isProOnly,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.gridLine,
    required this.todayHighlight,
    required this.navIndicator,
    required this.cellRadius,
    required this.cellGap,
    required this.borderWidth,
    required this.useMonoFont,
    required this.uppercaseHeaders,
    required this.cardShadow,
    required this.cellVisual,
  });

  static Color contrastText(Color background) {
    return background.computeLuminance() > 0.45 ? const Color(0xFF161614) : const Color(0xFFFDFDFB);
  }

  static ShiftoPalette resolve(ShiftoStyle style, bool isDark) {
    switch (style) {
      case ShiftoStyle.editorial:
        return ShiftoPalette(
          name: 'Editorial Suizo',
          subtitle: 'Gratis · Cuadrícula fina 1px y papel cálido',
          isProOnly: false,
          bg: isDark ? const Color(0xFF161614) : const Color(0xFFF6F5F0),
          surface: isDark ? const Color(0xFF1F1F1C) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF6F5F0) : const Color(0xFF161614),
          muted: isDark ? const Color(0xFF9C9A92) : const Color(0xFF6E6C65),
          gridLine: isDark ? const Color(0xFF2E2E2A) : const Color(0xFFDAD7CE),
          todayHighlight: isDark ? const Color(0xFFE5A93B) : const Color(0xFF161614),
          navIndicator: const Color(0xFFE5A93B),
          cellRadius: 0,
          cellGap: 0,
          borderWidth: 1.0,
          useMonoFont: false,
          uppercaseHeaders: true,
          cardShadow: false,
          cellVisual: CellVisualMode.flatGrid,
        );

      case ShiftoStyle.tactil:
        return ShiftoPalette(
          name: 'Nativo Táctil',
          subtitle: 'Versión Pro · Tarjetas redondeadas flotantes + OLED',
          isProOnly: true,
          bg: isDark ? const Color(0xFF000000) : const Color(0xFFEEEEF3),
          surface: isDark ? const Color(0xFF18181B) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E),
          muted: isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73),
          gridLine: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE2E2E8),
          todayHighlight: const Color(0xFF0A84FF),
          navIndicator: const Color(0xFF0A84FF),
          cellRadius: 14,
          cellGap: 5,
          borderWidth: 0,
          useMonoFont: false,
          uppercaseHeaders: false,
          cardShadow: !isDark,
          cellVisual: CellVisualMode.softCard,
        );

      case ShiftoStyle.industrial:
        return ShiftoPalette(
          name: 'Industrial Técnico',
          subtitle: 'Versión Pro · Monoespaciado, barras y alto contraste',
          isProOnly: true,
          bg: isDark ? const Color(0xFF0C0E10) : const Color(0xFFE3E5DF),
          surface: isDark ? const Color(0xFF15181C) : const Color(0xFFF5F6F2),
          ink: isDark ? const Color(0xFFECF0F3) : const Color(0xFF101214),
          muted: isDark ? const Color(0xFF88929B) : const Color(0xFF525A62),
          gridLine: isDark ? const Color(0xFF424B54) : const Color(0xFF14171A),
          todayHighlight: const Color(0xFFFF5722),
          navIndicator: const Color(0xFFFF5722),
          cellRadius: 0,
          cellGap: 2,
          borderWidth: 1.5,
          useMonoFont: true,
          uppercaseHeaders: true,
          cardShadow: false,
          cellVisual: CellVisualMode.techGrid,
        );

      case ShiftoStyle.solid:
        return ShiftoPalette(
          name: 'Bloque Sólido',
          subtitle: 'Versión Pro · Color pleno de máxima legibilidad',
          isProOnly: true,
          bg: isDark ? const Color(0xFF090A0D) : const Color(0xFFFFFFFF),
          surface: isDark ? const Color(0xFF14161C) : const Color(0xFFF4F5F7),
          ink: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0F1115),
          muted: isDark ? const Color(0xFF949AA6) : const Color(0xFF666D7A),
          gridLine: isDark ? const Color(0xFF252932) : const Color(0xFFE4E6EB),
          todayHighlight: const Color(0xFFE5A93B),
          navIndicator: const Color(0xFFD96B52),
          cellRadius: 8,
          cellGap: 4,
          borderWidth: 0,
          useMonoFont: false,
          uppercaseHeaders: true,
          cardShadow: false,
          cellVisual: CellVisualMode.fullSolid,
        );

      case ShiftoStyle.zen:
        return ShiftoPalette(
          name: 'Minimal Zen',
          subtitle: 'Versión Pro · Sin rejilla, cápsulas limpias y calma',
          isProOnly: true,
          bg: isDark ? const Color(0xFF13171C) : const Color(0xFFFAF7F2),
          surface: isDark ? const Color(0xFF1B2128) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFECEAE4) : const Color(0xFF2C2A27),
          muted: isDark ? const Color(0xFF8D96A0) : const Color(0xFF8C857B),
          gridLine: isDark ? const Color(0xFF28313B) : const Color(0xFFEBE5DB),
          todayHighlight: const Color(0xFF5C8D73),
          navIndicator: const Color(0xFF5C8D73),
          cellRadius: 16,
          cellGap: 3,
          borderWidth: 0,
          useMonoFont: false,
          uppercaseHeaders: false,
          cardShadow: false,
          cellVisual: CellVisualMode.pillBadge,
        );

      case ShiftoStyle.agenda:
        return ShiftoPalette(
          name: 'Agenda Barra',
          subtitle: 'Versión Pro · Franja lateral ejecutiva tipo planificador',
          isProOnly: true,
          bg: isDark ? const Color(0xFF11151C) : const Color(0xFFF2F4F8),
          surface: isDark ? const Color(0xFF1B222D) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF0F4F8) : const Color(0xFF1A2230),
          muted: isDark ? const Color(0xFF8E9BAE) : const Color(0xFF647185),
          gridLine: isDark ? const Color(0xFF2C3647) : const Color(0xFFDCE2EC),
          todayHighlight: const Color(0xFF4A6FA5),
          navIndicator: const Color(0xFF4A6FA5),
          cellRadius: 5,
          cellGap: 4,
          borderWidth: 1.0,
          useMonoFont: false,
          uppercaseHeaders: false,
          cardShadow: !isDark,
          cellVisual: CellVisualMode.leftStripe,
        );
    }
  }
}
