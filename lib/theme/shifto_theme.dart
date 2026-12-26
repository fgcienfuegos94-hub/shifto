import 'package:flutter/material.dart';

enum ShiftoStyle {
  editorial,
  nativeTactile,
  industrial,
  solidBlock,
  minimalZen,
  agendaBar,
  neon,
}

enum CellVisualMode {
  flatGrid,
  softCard,
  techGrid,
  fullSolid,
  pillBadge,
  leftStripe,
  neonGlow,
}

class ShiftoPalette {
  final String name;
  final String subtitle;
  final bool isProOnly;
  final bool forceDark;
  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color gridLine;
  final Color navIndicator;
  final Color todayHighlight;
  final CellVisualMode cellVisual;
  final double cellGap;
  final double cellRadius;
  final double borderWidth;
  final bool cardShadow;
  final bool useMonoFont;
  final bool uppercaseHeaders;

  const ShiftoPalette({
    required this.name,
    required this.subtitle,
    required this.isProOnly,
    this.forceDark = false,
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.gridLine,
    required this.navIndicator,
    required this.todayHighlight,
    required this.cellVisual,
    required this.cellGap,
    required this.cellRadius,
    required this.borderWidth,
    required this.cardShadow,
    required this.useMonoFont,
    required this.uppercaseHeaders,
  });

  bool get isNeon => cellVisual == CellVisualMode.neonGlow;

  /// En el estilo Neón transforma cualquier color de turno en su versión eléctrica.
  Color shiftColor(Color base, {String? code}) {
    if (!isNeon) return base;
    switch (code?.toUpperCase()) {
      case 'M':
        return const Color(0xFF00F0FF); // Cian eléctrico
      case 'T':
        return const Color(0xFFFF2E93); // Magenta neón
      case 'N':
        return const Color(0xFFB84DFF); // Violeta neón
      case 'V':
        return const Color(0xFF39FF14); // Verde lima neón
      default:
        final hsl = HSLColor.fromColor(base);
        return hsl.withSaturation(1.0).withLightness(0.58).toColor();
    }
  }

  static Color contrastText(Color bg) {
    return bg.computeLuminance() > 0.42 ? const Color(0xFF121210) : const Color(0xFFF7F7F4);
  }

  static ShiftoPalette resolve(ShiftoStyle style, bool isDark) {
    switch (style) {
      case ShiftoStyle.editorial:
        return ShiftoPalette(
          name: 'Editorial Suizo',
          subtitle: 'Cuadrícula limpia de 1 px y máxima legibilidad',
          isProOnly: false,
          bg: isDark ? const Color(0xFF141413) : const Color(0xFFF6F5F0),
          surface: isDark ? const Color(0xFF1E1E1C) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF2F1EC) : const Color(0xFF161614),
          muted: isDark ? const Color(0xFF9A9890) : const Color(0xFF6E6C64),
          gridLine: isDark ? const Color(0xFF2F2F2B) : const Color(0xFFDFDDD3),
          navIndicator: const Color(0xFFE5A93B),
          todayHighlight: const Color(0xFFD96B52),
          cellVisual: CellVisualMode.flatGrid,
          cellGap: 0,
          cellRadius: 0,
          borderWidth: 1.0,
          cardShadow: false,
          useMonoFont: false,
          uppercaseHeaders: true,
        );

      case ShiftoStyle.nativeTactile:
        return ShiftoPalette(
          name: 'Nativo Táctil',
          subtitle: 'Tarjetas redondeadas con relieve suave',
          isProOnly: true,
          bg: isDark ? const Color(0xFF000000) : const Color(0xFFF2F3F7),
          surface: isDark ? const Color(0xFF15161A) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF5F6FA) : const Color(0xFF14171F),
          muted: isDark ? const Color(0xFF8C92A4) : const Color(0xFF666D80),
          gridLine: isDark ? const Color(0xFF252730) : const Color(0xFFE1E4EE),
          navIndicator: const Color(0xFF4A6FA5),
          todayHighlight: const Color(0xFFE5A93B),
          cellVisual: CellVisualMode.softCard,
          cellGap: 4,
          cellRadius: 11,
          borderWidth: 0.8,
          cardShadow: !isDark,
          useMonoFont: false,
          uppercaseHeaders: false,
        );

      case ShiftoStyle.industrial:
        return ShiftoPalette(
          name: 'Industrial Técnico',
          subtitle: 'Tipografía monoespaciada con banda superior',
          isProOnly: true,
          bg: isDark ? const Color(0xFF101317) : const Color(0xFFECEFF2),
          surface: isDark ? const Color(0xFF181D23) : const Color(0xFFFAFBFC),
          ink: isDark ? const Color(0xFFE7EDF3) : const Color(0xFF11161C),
          muted: isDark ? const Color(0xFF8594A5) : const Color(0xFF5A6775),
          gridLine: isDark ? const Color(0xFF2B343E) : const Color(0xFFCFD6DE),
          navIndicator: const Color(0xFFE5A93B),
          todayHighlight: const Color(0xFFE5A93B),
          cellVisual: CellVisualMode.techGrid,
          cellGap: 2,
          cellRadius: 3,
          borderWidth: 1.1,
          cardShadow: false,
          useMonoFont: true,
          uppercaseHeaders: true,
        );

      case ShiftoStyle.solidBlock:
        return ShiftoPalette(
          name: 'Bloque Sólido',
          subtitle: 'Color de turno a bloque lleno para lectura a distancia',
          isProOnly: true,
          bg: isDark ? const Color(0xFF121212) : const Color(0xFFF4F4F1),
          surface: isDark ? const Color(0xFF1D1D1D) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF6F6F2) : const Color(0xFF141414),
          muted: isDark ? const Color(0xFF9C9C96) : const Color(0xFF6B6B65),
          gridLine: isDark ? const Color(0xFF2D2D2D) : const Color(0xFFDCDCD6),
          navIndicator: const Color(0xFFD96B52),
          todayHighlight: const Color(0xFFE5A93B),
          cellVisual: CellVisualMode.fullSolid,
          cellGap: 3,
          cellRadius: 7,
          borderWidth: 0.7,
          cardShadow: false,
          useMonoFont: false,
          uppercaseHeaders: true,
        );

      case ShiftoStyle.minimalZen:
        return ShiftoPalette(
          name: 'Minimal Zen',
          subtitle: 'Sin rejilla, con píldoras limpias de color',
          isProOnly: true,
          bg: isDark ? const Color(0xFF111214) : const Color(0xFFFAFAFA),
          surface: isDark ? const Color(0xFF1A1B1E) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFF0F1F4) : const Color(0xFF1A1B1E),
          muted: isDark ? const Color(0xFF8A8E99) : const Color(0xFF7B808C),
          gridLine: isDark ? const Color(0xFF27292E) : const Color(0xFFEAECEF),
          navIndicator: const Color(0xFF5C8D73),
          todayHighlight: const Color(0xFF5C8D73),
          cellVisual: CellVisualMode.pillBadge,
          cellGap: 3,
          cellRadius: 12,
          borderWidth: 0,
          cardShadow: false,
          useMonoFont: false,
          uppercaseHeaders: false,
        );

      case ShiftoStyle.agendaBar:
        return ShiftoPalette(
          name: 'Agenda Barra',
          subtitle: 'Banda lateral de color tipo agenda ejecutiva',
          isProOnly: true,
          bg: isDark ? const Color(0xFF131519) : const Color(0xFFF6F6F8),
          surface: isDark ? const Color(0xFF1B1E24) : const Color(0xFFFFFFFF),
          ink: isDark ? const Color(0xFFECEFF4) : const Color(0xFF171A21),
          muted: isDark ? const Color(0xFF8A92A1) : const Color(0xFF6B7280),
          gridLine: isDark ? const Color(0xFF2B303B) : const Color(0xFFE2E5EC),
          navIndicator: const Color(0xFF4A6FA5),
          todayHighlight: const Color(0xFFD96B52),
          cellVisual: CellVisualMode.leftStripe,
          cellGap: 2,
          cellRadius: 4,
          borderWidth: 0.9,
          cardShadow: false,
          useMonoFont: false,
          uppercaseHeaders: false,
        );

      case ShiftoStyle.neon:
        return ShiftoPalette(
          name: 'Neón',
          subtitle: 'Tipografía tech, bordes brillantes y colores eléctricos',
          isProOnly: true,
          forceDark: true,
          bg: isDark ? const Color(0xFF05070B) : const Color(0xFF0B1020),
          surface: isDark ? const Color(0xFF0D1220) : const Color(0xFF131B30),
          ink: const Color(0xFFE8FCFF),
          muted: const Color(0xFF7894BC),
          gridLine: isDark ? const Color(0xFF1C2947) : const Color(0xFF273963),
          navIndicator: const Color(0xFF00F0FF),
          todayHighlight: const Color(0xFFFF2E93),
          cellVisual: CellVisualMode.neonGlow,
          cellGap: 4,
          cellRadius: 8,
          borderWidth: 1.3,
          cardShadow: false,
          useMonoFont: true,
          uppercaseHeaders: true,
        );
    }
  }
}
