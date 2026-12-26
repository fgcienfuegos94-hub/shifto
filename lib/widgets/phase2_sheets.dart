import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/db_helper.dart';
import '../data/month_card_exporter.dart';
import '../l10n/app_strings.dart';
import '../theme/shifto_theme.dart';
import 'modals.dart';

// ============================================================================
// 1. COMPARTIR MES COMO TARJETA PNG LIMPIA (SIN NOTAS PRIVADAS)
// ============================================================================
class ShareMonthSheet extends StatefulWidget {
  final DateTime month;
  final List<String> weekdaysShort;
  final ShiftTypeList shifts;
  final DayEntryMap entries;
  final ShiftoPalette palette;
  final bool isDark;
  final bool partnerAvailable;
  final String partnerName;
  final PartnerEntryMap partnerEntries;
  final bool isPro;

  const ShareMonthSheet({
    super.key,
    required this.month,
    required this.weekdaysShort,
    required this.shifts,
    required this.entries,
    required this.palette,
    required this.isDark,
    required this.partnerAvailable,
    required this.partnerName,
    required this.partnerEntries,
    required this.isPro,
  });

  @override
  State<ShareMonthSheet> createState() => _ShareMonthSheetState();
}

class _ShareMonthSheetState extends State<ShareMonthSheet> {
  bool _includePartner = false;
  bool _hideWatermark = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _hideWatermark = widget.isPro;
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final locale = Localizations.localeOf(context).languageCode;
      await MonthCardExporter.shareMonthImage(
        month: widget.month,
        locale: locale,
        weekdaysShort: widget.weekdaysShort,
        shifts: widget.shifts,
        entries: widget.entries,
        palette: widget.palette,
        isDark: widget.isDark,
        includePartner: widget.partnerAvailable && _includePartner,
        partnerName: widget.partnerName,
        partnerEntries: widget.partnerEntries,
        showWatermark: !(widget.isPro && _hideWatermark),
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final locale = Localizations.localeOf(context).languageCode;
    final monthName = DateFormat.yMMMM(locale).format(widget.month);
    final prettyMonth = monthName.isNotEmpty ? monthName[0].toUpperCase() + monthName.substring(1) : monthName;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: p.gridLine, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text('Compartir tarjeta de $prettyMonth', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.ink)),
          const SizedBox(height: 6),
          Text(
            'Genera una imagen limpia de alta calidad lista para WhatsApp, sin barras del móvil y sin tus notas privadas.',
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.35),
          ),
          if (widget.partnerAvailable) ...[
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.gridLine),
              ),
              child: SwitchListTile(
                dense: true,
                title: Text('Incluir franja de ${widget.partnerName}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink)),
                value: _includePartner,
                onChanged: (v) => setState(() => _includePartner = v),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.gridLine),
            ),
            child: SwitchListTile(
              dense: true,
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.of(context).hideWatermarkLabel,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink),
                    ),
                  ),
                  if (!widget.isPro) buildProTag(),
                ],
              ),
              value: widget.isPro && _hideWatermark,
              onChanged: widget.isPro ? (v) => setState(() => _hideWatermark = v) : null,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.image_outlined, size: 19),
              label: Text(_busy ? 'Generando imagen...' : 'Compartir imagen PNG'),
              style: FilledButton.styleFrom(
                backgroundColor: p.ink,
                foregroundColor: p.surface,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. BUSCADOR "¿CUÁNDO LIBRAMOS JUNTOS?" (PRÓXIMOS 6 MESES)
// ============================================================================
class _FreeStretch {
  final DateTime start;
  final DateTime end;
  final int days;
  final bool hasFullWeekend;

  const _FreeStretch({
    required this.start,
    required this.end,
    required this.days,
    required this.hasFullWeekend,
  });
}

class SharedFreeDaysSheet extends StatefulWidget {
  final DateTime referenceMonth;
  final String partnerName;
  final bool isPreview;
  final PartnerEntryMap previewPartnerEntries;
  final ShiftoPalette palette;
  final void Function(DateTime date) onJumpToDate;

  const SharedFreeDaysSheet({
    super.key,
    required this.referenceMonth,
    required this.partnerName,
    required this.isPreview,
    required this.previewPartnerEntries,
    required this.palette,
    required this.onJumpToDate,
  });

  @override
  State<SharedFreeDaysSheet> createState() => _SharedFreeDaysSheetState();
}

class _SharedFreeDaysSheetState extends State<SharedFreeDaysSheet> {
  bool _loading = true;
  bool _onlyWeekends = false;
  List<_FreeStretch> _stretches = [];
  int _totalFreeDays = 0;
  int _fullWeekendsCount = 0;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  String _fmtKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _scan() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = widget.referenceMonth.year == now.year && widget.referenceMonth.month == now.month
        ? today
        : DateTime(widget.referenceMonth.year, widget.referenceMonth.month, 1);
    const int horizonDays = 180;
    final end = start.add(const Duration(days: horizonDays - 1));

    final myEntries = await DbHelper.instance.getEntriesInRange(_fmtKey(start), _fmtKey(end));
    final partnerEntries = widget.isPreview
        ? widget.previewPartnerEntries
        : await DbHelper.instance.getPartnerEntriesInRange(_fmtKey(start), _fmtKey(end));

    // Solo mostramos si hay algún turno cargado en el horizonte (para no listar 180 días vacíos sin cuadrante)
    final stretches = <_FreeStretch>[];
    int totalFree = 0;
    int weekends = 0;

    DateTime? runStart;
    int runLen = 0;
    bool sawSat = false;
    bool sawFullWknd = false;

    void closeRun(DateTime lastDay) {
      if (runStart != null && runLen > 0) {
        stretches.add(_FreeStretch(
          start: runStart!,
          end: lastDay,
          days: runLen,
          hasFullWeekend: sawFullWknd,
        ));
        if (sawFullWknd) weekends++;
      }
      runStart = null;
      runLen = 0;
      sawSat = false;
      sawFullWknd = false;
    }

    for (int i = 0; i < horizonDays; i++) {
      final d = DateTime(start.year, start.month, start.day + i);
      final k = _fmtKey(d);
      final myFree = myEntries[k]?.shiftCode == null;
      final partnerFree = partnerEntries[k]?.shiftCode == null;

      if (myFree && partnerFree) {
        totalFree++;
        runStart ??= d;
        runLen++;
        if (d.weekday == DateTime.saturday) sawSat = true;
        if (d.weekday == DateTime.sunday && sawSat) sawFullWknd = true;
      } else {
        if (runStart != null) {
          closeRun(DateTime(start.year, start.month, start.day + i - 1));
        }
      }
    }
    if (runStart != null) closeRun(end);

    if (!mounted) return;
    setState(() {
      _loading = false;
      _stretches = stretches;
      _totalFreeDays = totalFree;
      _fullWeekendsCount = weekends;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final locale = Localizations.localeOf(context).languageCode;
    final filtered = _onlyWeekends ? _stretches.where((s) => s.hasFullWeekend).toList() : _stretches;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: p.gridLine, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Text('¿Cuándo libramos juntos?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.ink)),
          const SizedBox(height: 3),
          Text(
            'Con ${widget.partnerName} · Próximos 6 meses: $_totalFreeDays días · $_fullWeekendsCount findes completos',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF5C8D73)),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Todos los libres')),
              ButtonSegment(value: true, label: Text('Fines de semana')),
            ],
            selected: {_onlyWeekends},
            onSelectionChanged: (s) => setState(() => _onlyWeekends = s.first),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                _onlyWeekends
                    ? 'No hay fines de semana completos libres en los próximos 6 meses.'
                    : 'No se encontraron días libres en común.',
                style: TextStyle(fontSize: 13, color: p.muted),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final st = filtered[i];
                  final label = st.days == 1
                      ? DateFormat.yMMMEd(locale).format(st.start)
                      : '${DateFormat.MMMEd(locale).format(st.start)} – ${DateFormat.MMMEd(locale).format(st.end)}';
                  final badgeText = st.hasFullWeekend
                      ? 'Finde libre (${st.days}d)'
                      : (st.days >= 3 ? 'Racha libre (${st.days}d)' : '${st.days}d libre');
                  final highlight = st.hasFullWeekend || st.days >= 3;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: highlight ? const Color(0xFF5C8D73) : p.gridLine,
                        width: highlight ? 1.4 : 1,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        st.hasFullWeekend ? Icons.star_rounded : Icons.event_available_outlined,
                        color: highlight ? const Color(0xFF5C8D73) : p.muted,
                      ),
                      title: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.ink)),
                      subtitle: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: highlight ? const Color(0xFF5C8D73) : p.muted,
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right, size: 18, color: p.muted),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onJumpToDate(st.start);
                      },
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. DIÁLOGO DE CAMBIO DE TURNO (⇄ ME DEBE / LE DEBO)
// ============================================================================
class SwapDialogResult {
  final String person;
  final int dir; // 1 = me debe, -1 = le debo, 0 = borrar
  const SwapDialogResult({required this.person, required this.dir});
}

Future<SwapDialogResult?> showSwapEditorDialog({
  required BuildContext context,
  required ShiftoPalette palette,
  required String initialPerson,
  required int initialDir,
  required List<String> recentCoworkers,
}) {
  final ctrl = TextEditingController(text: initialPerson);
  int dir = initialDir == 0 ? 1 : initialDir;

  return showDialog<SwapDialogResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text('Cambio de turno ⇄', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.ink)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                maxLength: 30,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(color: palette.ink),
                decoration: InputDecoration(
                  labelText: 'Compañero/a',
                  hintText: 'Ej. Juan, Laura...',
                  counterText: '',
                  labelStyle: TextStyle(color: palette.muted),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (recentCoworkers.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: recentCoworkers.take(6).map((name) {
                    return ActionChip(
                      label: Text(name, style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setLocal(() => ctrl.text = name),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),
              Text('¿Quién hace el turno hoy?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: palette.muted)),
              const SizedBox(height: 6),
              RadioListTile<int>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: 1,
                groupValue: dir,
                activeColor: const Color(0xFF5C8D73),
                title: Text('Se lo hago yo (me debe 1)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.ink)),
                onChanged: (v) => setLocal(() => dir = v ?? 1),
              ),
              RadioListTile<int>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: -1,
                groupValue: dir,
                activeColor: const Color(0xFFD96B52),
                title: Text('Me lo hace (le debo 1)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.ink)),
                onChanged: (v) => setLocal(() => dir = v ?? -1),
              ),
            ],
          ),
        ),
        actions: [
          if (initialDir != 0)
            TextButton(
              onPressed: () => Navigator.pop(ctx, const SwapDialogResult(person: '', dir: 0)),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD96B52)),
              child: const Text('Quitar'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx, SwapDialogResult(person: name, dir: dir));
            },
            style: FilledButton.styleFrom(backgroundColor: palette.ink, foregroundColor: palette.surface),
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

// ============================================================================
// 4. DIÁLOGO DE HORAS EXTRA DEL DÍA
// ============================================================================
Future<double?> showExtraHoursDialog({
  required BuildContext context,
  required ShiftoPalette palette,
  required double initialHours,
}) {
  final ctrl = TextEditingController(
    text: initialHours > 0 ? (initialHours % 1 == 0 ? initialHours.toInt().toString() : initialHours.toString()) : '',
  );
  const presets = [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 8.0];

  return showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: palette.surface,
      title: Text('Horas extra del día', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.ink)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: presets.map((h) {
              final label = h == 0 ? '0h' : '+${h % 1 == 0 ? h.toInt() : h}h';
              return ActionChip(
                label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: palette.ink)),
                onPressed: () => Navigator.pop(ctx, h),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(color: palette.ink),
            decoration: InputDecoration(
              labelText: 'Otra cantidad (horas)',
              hintText: 'Ej. 2.5',
              labelStyle: TextStyle(color: palette.muted),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final v = double.tryParse(ctrl.text.trim().replaceAll(',', '.')) ?? 0.0;
            Navigator.pop(ctx, v.clamp(0.0, 24.0));
          },
          style: FilledButton.styleFrom(backgroundColor: palette.ink, foregroundColor: palette.surface),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
