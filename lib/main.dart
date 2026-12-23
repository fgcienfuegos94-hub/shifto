import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db_helper.dart';
import 'data/native_sync.dart';
import 'l10n/app_strings.dart';
import 'theme/shifto_theme.dart';
import 'widgets/modals.dart';

const bool kBetaPro = bool.fromEnvironment('BETA_PRO', defaultValue: false);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShiftoApp());
}

class ShiftoApp extends StatefulWidget {
  const ShiftoApp({super.key});

  @override
  State<ShiftoApp> createState() => _ShiftoAppState();
}

class _ShiftoAppState extends State<ShiftoApp> {
  bool _isDark = false;
  bool _isPro = kBetaPro;
  ShiftoStyle _style = ShiftoStyle.editorial;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isDark = prefs.getBool('is_dark') ?? false;
      final savedStyle = prefs.getInt('style_idx') ?? 0;
      if (savedStyle >= 0 && savedStyle < ShiftoStyle.values.length) {
        final s = ShiftoStyle.values[savedStyle];
        _style = (_isPro || s == ShiftoStyle.editorial) ? s : ShiftoStyle.editorial;
      }
    });
  }

  Future<void> _setDark(bool v) async {
    setState(() => _isDark = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark', v);
  }

  Future<void> _setStyle(ShiftoStyle s) async {
    setState(() => _style = s);
    if (_isPro || s == ShiftoStyle.editorial) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('style_idx', s.index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ShiftoPalette.resolve(_style, _isDark);

    return MaterialApp(
      title: 'Shifto',
      debugShowCheckedModeBanner: false,
      supportedLocales: const [
        Locale('es'),
        Locale('en'),
        Locale('fr'),
        Locale('de'),
        Locale('it'),
        Locale('pt'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: _isDark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: palette.bg,
        fontFamily: palette.useMonoFont ? 'monospace' : null,
        colorScheme: ColorScheme.fromSeed(
          seedColor: palette.navIndicator,
          brightness: _isDark ? Brightness.dark : Brightness.light,
        ),
      ),
      home: ShiftoHome(
        isDark: _isDark,
        isPro: _isPro,
        style: _style,
        palette: palette,
        onToggleDark: _setDark,
        onSelectStyle: _setStyle,
        onToggleProTest: () => setState(() => _isPro = !_isPro),
      ),
    );
  }
}

class ShiftoHome extends StatefulWidget {
  final bool isDark;
  final bool isPro;
  final ShiftoStyle style;
  final ShiftoPalette palette;
  final ValueChanged<bool> onToggleDark;
  final ValueChanged<ShiftoStyle> onSelectStyle;
  final VoidCallback onToggleProTest;

  const ShiftoHome({
    super.key,
    required this.isDark,
    required this.isPro,
    required this.style,
    required this.palette,
    required this.onToggleDark,
    required this.onSelectStyle,
    required this.onToggleProTest,
  });

  @override
  State<ShiftoHome> createState() => _ShiftoHomeState();
}

class _ShiftoHomeState extends State<ShiftoHome> {
  int _tabIndex = 0;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime.now();

  ShiftTypeList _shifts = List<ShiftType>.from(DbHelper.defaultShifts);
  ShiftTypeMap _shiftMap = {};
  DayEntryMap _entries = {};
  DayNoteMap _notesByDay = {};

  bool _partnerMode = false;
  bool _partnerIsPreview = false;
  String _partnerName = 'Pareja';
  PartnerEntryMap _partnerEntries = {};

  bool _paintMode = false;
  String? _activeBrush = 'M';
  String? _lastPaintedKey;
  bool _workWeek5Days = true;
  int _versionTaps = 0;

  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ShiftoHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDark != widget.isDark) _syncWidgets();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _partnerName = prefs.getString('partner_name') ?? 'Pareja';
    _partnerMode = prefs.getBool('partner_enabled') ?? false;
    await _loadShifts();
    await _loadYear(_focusedMonth.year);
  }

  Future<void> _loadShifts() async {
    final list = await DbHelper.instance.getShiftTypes();
    final map = <String, ShiftType>{};
    for (final s in list) {
      map[s.code] = s;
    }
    if (!mounted) return;
    setState(() {
      _shifts = list;
      _shiftMap = map;
      if (_activeBrush != null && !map.containsKey(_activeBrush)) {
        _activeBrush = list.isNotEmpty ? list.first.code : null;
      }
    });
  }

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadYear(int year) async {
    final data = await DbHelper.instance.getEntriesForYear(year);
    final notes = await DbHelper.instance.getNotesForYear(year);
    final pData = await DbHelper.instance.getPartnerEntriesForYear(year);
    if (!mounted) return;
    setState(() {
      _entries = data;
      _notesByDay = notes;
      if (!_partnerIsPreview) {
        _partnerEntries = pData;
        if (pData.isEmpty && _partnerMode) _partnerMode = false;
      }
    });
    _syncWidgets();
  }

  void _syncWidgets() {
    NativeSync.push(
      isDark: widget.isDark,
      partnerMode: _partnerMode,
      partnerName: _partnerName,
      shifts: _shifts,
      entries: _entries,
      notesByDay: _notesByDay,
      partnerEntries: _partnerEntries,
    );
  }

  Future<void> _changeMonth(int delta) async {
    final next = DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    final yearChanged = next.year != _focusedMonth.year;
    setState(() => _focusedMonth = next);
    if (yearChanged) await _loadYear(next.year);
  }

  Future<void> _jumpToToday() async {
    final now = DateTime.now();
    final yearChanged = now.year != _focusedMonth.year;
    setState(() {
      _focusedMonth = DateTime(now.year, now.month);
      _selectedDay = now;
    });
    if (yearChanged) await _loadYear(now.year);
  }

  Future<void> _paintDay(DateTime day) async {
    final key = _dateKey(day);
    if (_lastPaintedKey == key) return;
    _lastPaintedKey = key;

    final newShift = _activeBrush;
    HapticFeedback.selectionClick();
    setState(() {
      if (newShift == null) {
        _entries.remove(key);
      } else {
        _entries[key] = DayEntry(dateKey: key, shiftCode: newShift);
      }
      _selectedDay = day;
    });

    await DbHelper.instance.saveShiftForDay(dateKey: key, shiftCode: newShift);
    _syncWidgets();
  }

  void _onTapDay(DateTime day) {
    if (_paintMode) {
      _lastPaintedKey = null;
      _paintDay(day);
    } else {
      setState(() => _selectedDay = day);
    }
  }

  Future<void> _addNoteToSelectedDay() async {
    final text = _noteController.text.trim();
    if (text.isEmpty) return;
    final key = _dateKey(_selectedDay);
    final created = await DbHelper.instance.addNote(dateKey: key, text: text);
    if (created == null || !mounted) return;
    HapticFeedback.lightImpact();
    _noteController.clear();
    setState(() {
      final list = List<DayNote>.from(_notesByDay[key] ?? const <DayNote>[])..add(created);
      _notesByDay[key] = list;
    });
    FocusScope.of(context).unfocus();
    _syncWidgets();
  }

  Future<void> _toggleNote(DayNote note) async {
    final nextDone = !note.isDone;
    await DbHelper.instance.toggleNoteDone(note.id, nextDone);
    HapticFeedback.selectionClick();
    final key = note.dateKey;
    final list = List<DayNote>.from(_notesByDay[key] ?? const <DayNote>[]);
    final idx = list.indexWhere((n) => n.id == note.id);
    if (idx != -1) {
      list[idx] = DayNote(id: note.id, dateKey: key, text: note.text, isDone: nextDone);
      list.sort((a, b) => (a.isDone == b.isDone) ? a.id.compareTo(b.id) : (a.isDone ? 1 : -1));
      setState(() => _notesByDay[key] = list);
    }
  }

  Future<void> _deleteNote(DayNote note) async {
    await DbHelper.instance.deleteNote(note.id);
    final key = note.dateKey;
    final list = List<DayNote>.from(_notesByDay[key] ?? const <DayNote>[])..removeWhere((n) => n.id == note.id);
    setState(() {
      if (list.isEmpty) {
        _notesByDay.remove(key);
      } else {
        _notesByDay[key] = list;
      }
    });
    _syncWidgets();
  }

  Future<void> _createAlarmForSelectedDay() async {
    final key = _dateKey(_selectedDay);
    final code = _entries[key]?.shiftCode;
    final shift = code != null ? _shiftMap[code] : null;
    final initial = TimeOfDay(
      hour: shift?.alarmHour ?? 7,
      minute: shift?.alarmMinute ?? 30,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: shift != null
          ? 'Alarma para ${shift.name} (${_selectedDay.day}/${_selectedDay.month})'
          : 'Nueva alarma (${_selectedDay.day}/${_selectedDay.month})',
    );
    if (picked == null || !mounted) return;

    final label = shift != null
        ? 'Shifto · ${shift.name} (${_selectedDay.day}/${_selectedDay.month})'
        : 'Shifto · ${_selectedDay.day}/${_selectedDay.month}';

    final ok = await NativeSync.setAlarm(
      hour: picked.hour,
      minute: picked.minute,
      message: label,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir la app Reloj del teléfono.')),
      );
    }
  }

  bool get _isInProPreview => (!widget.isPro && widget.style != ShiftoStyle.editorial) || _partnerIsPreview;

  void _openShiftManager() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShiftManagerSheet(
        shifts: _shifts,
        palette: widget.palette,
        onChanged: () async {
          await _loadShifts();
          _syncWidgets();
        },
      ),
    );
  }

  void _openPatternGenerator() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PatternGeneratorSheet(
        initialDate: _selectedDay,
        shifts: _shifts,
        palette: widget.palette,
        onApplied: () => _loadYear(_focusedMonth.year),
      ),
    );
  }

  void _openPartnerSync() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PartnerSyncSheet(
        year: _focusedMonth.year,
        isPro: widget.isPro,
        partnerName: _partnerName,
        partnerEnabled: _partnerMode && _partnerEntries.isNotEmpty,
        shifts: _shifts,
        entries: _entries,
        palette: widget.palette,
        onPartnerLoaded: (name, imported, isDemoPreview) async {
          setState(() {
            _partnerName = name;
            _partnerEntries = imported;
            _partnerMode = true;
            _partnerIsPreview = isDemoPreview;
          });
          if (!isDemoPreview) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('partner_name', name);
            await prefs.setBool('partner_enabled', true);
          }
          _syncWidgets();
        },
        onClearPartner: () async {
          setState(() {
            _partnerEntries = {};
            _partnerMode = false;
            _partnerIsPreview = false;
          });
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('partner_enabled', false);
          _syncWidgets();
        },
      ),
    );
  }

  void _openCalendarImporter() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CalendarImportSheet(
        initialYear: _focusedMonth.year,
        shifts: _shifts,
        palette: widget.palette,
        onImported: (count) async {
          await _loadYear(_focusedMonth.year);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Importación completada: $count elementos añadidos.')),
          );
        },
      ),
    );
  }

  void _openBackupSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BackupSheet(
        palette: widget.palette,
        onRestored: () async {
          await _loadShifts();
          await _loadYear(_focusedMonth.year);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Copia de seguridad restaurada correctamente.')),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = widget.palette;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            if (_isInProPreview) _buildPreviewBanner(s),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _buildMonthView(s, p),
                  _buildAnnualView(s, p),
                  _buildSettingsView(s, p),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.gridLine, width: p.borderWidth > 0 ? p.borderWidth : 1)),
        ),
        child: NavigationBar(
          height: 60,
          backgroundColor: p.surface,
          elevation: 0,
          indicatorColor: p.navIndicator.withAlpha(45),
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.calendar_view_month_outlined), label: s.tabMonth),
            NavigationDestination(icon: const Icon(Icons.bar_chart_outlined), label: s.tabAnnual),
            NavigationDestination(icon: const Icon(Icons.tune_outlined), label: s.tabSettings),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewBanner(AppStrings s) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF161614),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        children: [
          const Icon(Icons.visibility_outlined, color: Color(0xFFE5A93B), size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.proPreviewBanner,
              style: const TextStyle(color: Color(0xFFF6F5F0), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () {
              widget.onSelectStyle(ShiftoStyle.editorial);
              if (_partnerIsPreview) {
                setState(() {
                  _partnerIsPreview = false;
                  _partnerMode = false;
                  _partnerEntries = {};
                });
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFE5A93B),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(s.revertSwiss, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthView(AppStrings s, ShiftoPalette p) {
    final locale = Localizations.localeOf(context).languageCode;
    final rawMonth = DateFormat.yMMMM(locale).format(_focusedMonth);
    final monthLabel = p.uppercaseHeaders
        ? rawMonth.toUpperCase()
        : (rawMonth.isNotEmpty ? rawMonth[0].toUpperCase() + rawMonth.substring(1) : rawMonth);
    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final leadingBlanks = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday - 1;
    final rowCount = ((leadingBlanks + daysInMonth + 6) ~/ 7);
    final totalCells = rowCount * 7;
    final now = DateTime.now();
    final isCurrentMonth = _focusedMonth.year == now.year && _focusedMonth.month == now.month;

    int sharedFreeDays = 0;
    if (_partnerMode && _partnerEntries.isNotEmpty) {
      for (int d = 1; d <= daysInMonth; d++) {
        final k = _dateKey(DateTime(_focusedMonth.year, _focusedMonth.month, d));
        if (_entries[k]?.shiftCode == null && _partnerEntries[k]?.shiftCode == null) sharedFreeDays++;
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      monthLabel,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: p.uppercaseHeaders ? 0.9 : 0.0,
                        color: p.ink,
                      ),
                    ),
                    if (_partnerMode && _partnerEntries.isNotEmpty)
                      Text(
                        'Con $_partnerName · $sharedFreeDays días libres juntos',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF5C8D73)),
                      ),
                  ],
                ),
              ),
              if (!isCurrentMonth)
                TextButton(
                  onPressed: _jumpToToday,
                  style: TextButton.styleFrom(
                    foregroundColor: p.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Hoy', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _changeMonth(-1),
                icon: Icon(Icons.chevron_left, color: p.ink),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _changeMonth(1),
                icon: Icon(Icons.chevron_right, color: p.ink),
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => setState(() => _paintMode = !_paintMode),
                  icon: Icon(_paintMode ? Icons.check : Icons.brush_outlined, size: 16),
                  label: Text(_paintMode ? s.done : s.paintMode, style: const TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                    backgroundColor: _paintMode ? const Color(0xFFE5A93B) : p.surface,
                    foregroundColor: _paintMode ? const Color(0xFF161614) : p.ink,
                    side: BorderSide(color: p.gridLine),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openPatternGenerator,
                  icon: Icon(Icons.repeat, size: 16, color: p.ink),
                  label: Text(s.patternBtn, style: TextStyle(fontSize: 12, color: p.ink)),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.surface,
                    side: BorderSide(color: p.gridLine),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openPartnerSync,
                  icon: Icon(
                    _partnerMode ? Icons.people : Icons.people_outline,
                    size: 16,
                    color: _partnerMode ? const Color(0xFF5C8D73) : p.ink,
                  ),
                  label: Text(
                    s.coupleBtn,
                    style: TextStyle(
                      fontSize: 12,
                      color: _partnerMode ? const Color(0xFF5C8D73) : p.ink,
                      fontWeight: _partnerMode ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _partnerMode ? const Color(0xFF5C8D73).withAlpha(28) : p.surface,
                    side: BorderSide(color: _partnerMode ? const Color(0xFF5C8D73) : p.gridLine),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_paintMode) ...[
          _buildBrushBar(s, p),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(s.dragHint, style: TextStyle(fontSize: 11, color: p.muted, fontWeight: FontWeight.w600)),
          ),
        ],

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Row(
            children: s.weekdaysShort
                .map((d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.muted, letterSpacing: 0.8),
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cellW = constraints.maxWidth / 7.0;
                final cellH = constraints.maxHeight / rowCount;
                final ratio = (cellW / cellH).clamp(0.45, 2.2);

                void handlePointer(Offset local) {
                  if (!_paintMode) return;
                  final col = (local.dx / cellW).floor().clamp(0, 6);
                  final row = (local.dy / cellH).floor().clamp(0, rowCount - 1);
                  final idx = row * 7 + col;
                  final dayNum = idx - leadingBlanks + 1;
                  if (dayNum >= 1 && dayNum <= daysInMonth) {
                    _paintDay(DateTime(_focusedMonth.year, _focusedMonth.month, dayNum));
                  }
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _paintMode
                      ? (d) {
                          _lastPaintedKey = null;
                          handlePointer(d.localPosition);
                        }
                      : null,
                  onPanUpdate: _paintMode ? (d) => handlePointer(d.localPosition) : null,
                  onPanEnd: _paintMode ? (_) => _lastPaintedKey = null : null,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: totalCells,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: p.cellGap,
                      crossAxisSpacing: p.cellGap,
                      childAspectRatio: ratio,
                    ),
                    itemBuilder: (context, index) {
                      final dayNum = index - leadingBlanks + 1;
                      if (dayNum < 1 || dayNum > daysInMonth) {
                        return Container(
                          decoration: BoxDecoration(
                            border: p.cellVisual == CellVisualMode.flatGrid
                                ? Border.all(color: p.gridLine.withAlpha(90), width: 0.5)
                                : null,
                          ),
                        );
                      }

                      final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
                      final key = _dateKey(date);
                      final entry = _entries[key];
                      final shift = entry?.shiftCode != null ? _shiftMap[entry!.shiftCode] : null;
                      final partner = (_partnerMode && _partnerEntries.isNotEmpty) ? _partnerEntries[key] : null;
                      final isSharedFree = _partnerMode && _partnerEntries.isNotEmpty && shift == null && partner == null;
                      final isSelected = DateUtils.isSameDay(date, _selectedDay);
                      final isToday = DateUtils.isSameDay(date, now);
                      final noteCount = _notesByDay[key]?.length ?? 0;

                      return GestureDetector(
                        onTap: () => _onTapDay(date),
                        child: _buildStyledCell(
                          p: p,
                          dayNum: dayNum,
                          shift: shift,
                          partner: partner,
                          isSharedFree: isSharedFree,
                          isSelected: isSelected,
                          isToday: isToday,
                          noteCount: noteCount,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),

        const SizedBox(height: 4),
        _buildDayDetailPanel(s, p),
      ],
    );
  }

  Widget _buildStyledCell({
    required ShiftoPalette p,
    required int dayNum,
    required ShiftType? shift,
    required PartnerDayEntry? partner,
    required bool isSharedFree,
    required bool isSelected,
    required bool isToday,
    required int noteCount,
  }) {
    final shiftColor = shift != null ? Color(shift.colorValue) : null;
    Color bg = p.surface;
    Color numColor = isToday ? p.todayHighlight : p.ink;
    Color codeColor = p.ink;

    if (p.cellVisual == CellVisualMode.fullSolid && shiftColor != null) {
      bg = shiftColor;
      numColor = ShiftoPalette.contrastText(shiftColor);
      codeColor = numColor;
    } else if ((p.cellVisual == CellVisualMode.flatGrid || p.cellVisual == CellVisualMode.softCard) && shiftColor != null) {
      bg = shiftColor.withAlpha(widget.isDark ? 72 : 52);
      codeColor = widget.isDark ? shiftColor : p.ink;
    } else if (p.cellVisual == CellVisualMode.techGrid && shiftColor != null) {
      bg = shiftColor.withAlpha(widget.isDark ? 35 : 28);
      codeColor = widget.isDark ? shiftColor : p.ink;
    } else if (p.cellVisual == CellVisualMode.pillBadge) {
      bg = Colors.transparent;
    }

    Border? border;
    if (isSelected) {
      border = Border.all(color: p.ink, width: 2.2);
    } else if (isSharedFree) {
      border = Border.all(color: const Color(0xFF5C8D73), width: 1.5);
    } else if (isToday) {
      border = Border.all(color: p.todayHighlight, width: 1.6);
    } else if (p.cellVisual == CellVisualMode.leftStripe) {
      border = Border(
        left: BorderSide(color: shiftColor ?? p.gridLine, width: shiftColor != null ? 4.5 : 1),
        top: BorderSide(color: p.gridLine, width: 0.7),
        right: BorderSide(color: p.gridLine, width: 0.7),
        bottom: BorderSide(color: p.gridLine, width: 0.7),
      );
    } else if (p.borderWidth > 0) {
      border = Border.all(color: p.gridLine, width: p.borderWidth * 0.65);
    }

    Widget noteDots() {
      if (noteCount == 0) {
        if (isSharedFree) return const Icon(Icons.star, size: 9, color: Color(0xFF5C8D73));
        return const SizedBox.shrink();
      }
      final shown = noteCount > 3 ? 3 : noteCount;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < shown; i++)
            Container(
              width: 4.5,
              height: 4.5,
              margin: const EdgeInsets.only(left: 1.5),
              decoration: BoxDecoration(color: numColor, shape: BoxShape.circle),
            ),
          if (noteCount > 3)
            Padding(
              padding: const EdgeInsets.only(left: 1),
              child: Text('+', style: TextStyle(fontSize: 8, height: 0.9, fontWeight: FontWeight.w900, color: numColor)),
            ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: p.cellVisual == CellVisualMode.leftStripe ? null : BorderRadius.circular(p.cellRadius),
        border: border,
        boxShadow: p.cardShadow
            ? [BoxShadow(color: Colors.black.withAlpha(14), blurRadius: 4, offset: const Offset(0, 1))]
            : null,
      ),
      child: Column(
        children: [
          if (p.cellVisual == CellVisualMode.techGrid)
            Container(height: 4, width: double.infinity, color: shiftColor ?? Colors.transparent),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3.5, 2.5, 3.5, 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(fontSize: 11, fontWeight: isToday ? FontWeight.w900 : FontWeight.w600, color: numColor),
                      ),
                      noteDots(),
                    ],
                  ),
                  if (shift != null)
                    p.cellVisual == CellVisualMode.pillBadge
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: shiftColor, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              shift.code,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: ShiftoPalette.contrastText(shiftColor!),
                              ),
                            ),
                          )
                        : Text(
                            shift.code,
                            style: TextStyle(
                              fontSize: p.cellVisual == CellVisualMode.fullSolid ? 16 : 14,
                              fontWeight: FontWeight.w900,
                              color: codeColor,
                            ),
                          )
                  else
                    const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (_partnerMode && _partnerEntries.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              decoration: BoxDecoration(
                color: partner != null ? Color(partner.colorValue) : p.gridLine.withAlpha(80),
                borderRadius: p.cellRadius > 0
                    ? BorderRadius.vertical(bottom: Radius.circular((p.cellRadius - 1).clamp(0, 12)))
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                partner?.shiftCode ?? '·',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: partner != null ? ShiftoPalette.contrastText(Color(partner.colorValue)) : p.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBrushBar(AppStrings s, ShiftoPalette p) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          ..._shifts.map((sh) {
            final selected = _activeBrush == sh.code;
            final col = Color(sh.colorValue);
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text('${sh.code} · ${sh.name}'),
                selected: selected,
                selectedColor: col,
                labelStyle: TextStyle(
                  color: selected ? ShiftoPalette.contrastText(col) : p.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _activeBrush = sh.code),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(s.erase),
              selected: _activeBrush == null,
              onSelected: (_) => setState(() => _activeBrush = null),
            ),
          ),
          ActionChip(
            avatar: Icon(Icons.add, size: 16, color: p.ink),
            label: Text('Turnos', style: TextStyle(fontSize: 12, color: p.ink)),
            onPressed: _openShiftManager,
          ),
        ],
      ),
    );
  }

  Widget _buildDayDetailPanel(AppStrings s, ShiftoPalette p) {
    final locale = Localizations.localeOf(context).languageCode;
    final key = _dateKey(_selectedDay);
    final entry = _entries[key];
    final shift = entry?.shiftCode != null ? _shiftMap[entry!.shiftCode] : null;
    final partner = (_partnerMode && _partnerEntries.isNotEmpty) ? _partnerEntries[key] : null;
    final notes = _notesByDay[key] ?? const <DayNote>[];
    final dateTitle = DateFormat.yMMMEd(locale).format(_selectedDay);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.gridLine, width: p.borderWidth > 0 ? p.borderWidth : 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: shift != null ? Color(shift.colorValue) : p.gridLine,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dateTitle, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: p.ink)),
                    Text(
                      shift != null ? '${shift.name} · ${shift.schedule}' : s.freeDay,
                      style: TextStyle(fontSize: 11, color: p.muted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _createAlarmForSelectedDay,
                icon: Icon(Icons.alarm_add, size: 16, color: p.ink),
                label: Text(
                  shift?.alarmLabel ?? 'Alarma',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: p.gridLine),
                ),
              ),
            ],
          ),
          if (_partnerMode && _partnerEntries.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '$_partnerName: ${partner != null ? "${partner.label} (${partner.shiftCode})" : s.freeDay}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF5C8D73)),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 115),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notes.length,
                itemBuilder: (_, i) {
                  final n = notes[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => _toggleNote(n),
                          child: Icon(
                            n.isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 18,
                            color: n.isDone ? const Color(0xFF5C8D73) : p.muted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _toggleNote(n),
                            child: Text(
                              n.text,
                              style: TextStyle(
                                fontSize: 13,
                                color: n.isDone ? p.muted : p.ink,
                                decoration: n.isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => _deleteNote(n),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(Icons.close, size: 15, color: p.muted),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteController,
                  maxLength: DbHelper.maxNoteLength,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addNoteToSelectedDay(),
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                  style: TextStyle(fontSize: 13, color: p.ink),
                  decoration: InputDecoration(
                    hintText: 'Añadir punto o nota (${notes.length})...',
                    hintStyle: TextStyle(color: p.muted, fontSize: 13),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(p.cellRadius == 0 ? 2 : 8),
                      borderSide: BorderSide(color: p.gridLine),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _addNoteToSelectedDay,
                style: FilledButton.styleFrom(
                  backgroundColor: p.ink,
                  foregroundColor: p.surface,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  minimumSize: Size.zero,
                ),
                child: const Icon(Icons.add, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnnualView(AppStrings s, ShiftoPalette p) {
    final counts = <String, int>{};
    int totalAssigned = 0;
    double totalHours = 0;
    for (final e in _entries.values) {
      if (e.shiftCode != null) {
        counts[e.shiftCode!] = (counts[e.shiftCode!] ?? 0) + 1;
        totalAssigned++;
        totalHours += _shiftMap[e.shiftCode!]?.hours ?? 0;
      }
    }
    final divisor = _workWeek5Days ? 5.0 : 7.0;
    final locale = Localizations.localeOf(context).languageCode;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${s.annualTotalTitle} ${_focusedMonth.year}',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.ink),
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() => _focusedMonth = DateTime(_focusedMonth.year - 1, _focusedMonth.month));
                _loadYear(_focusedMonth.year);
              },
              icon: Icon(Icons.chevron_left, color: p.ink),
            ),
            IconButton(
              onPressed: () {
                setState(() => _focusedMonth = DateTime(_focusedMonth.year + 1, _focusedMonth.month));
                _loadYear(_focusedMonth.year);
              },
              icon: Icon(Icons.chevron_right, color: p.ink),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Semana laboral (5d)')),
            ButtonSegment(value: false, label: Text('Semana natural (7d)')),
          ],
          selected: {_workWeek5Days},
          onSelectionChanged: (v) => setState(() => _workWeek5Days = v.first),
        ),
        const SizedBox(height: 14),
        if (totalAssigned > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: _shifts.where((sh) => (counts[sh.code] ?? 0) > 0).map((sh) {
                  return Expanded(flex: counts[sh.code]!, child: Container(color: Color(sh.colorValue)));
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Total registrado: $totalAssigned ${s.daysLabel} · ${totalHours.toInt()} ${s.hoursLabel}',
            style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
        ],
        ..._shifts.map((sh) {
          final days = counts[sh.code] ?? 0;
          final weeks = (days / divisor).toStringAsFixed(1);
          final hours = (days * sh.hours).toInt();
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(p.cellRadius == 0 ? 2 : 10),
              border: Border.all(color: p.gridLine),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Color(sh.colorValue), borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    sh.code,
                    style: TextStyle(color: ShiftoPalette.contrastText(Color(sh.colorValue)), fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sh.name, style: TextStyle(fontWeight: FontWeight.w800, color: p.ink)),
                      Text(sh.schedule, style: TextStyle(fontSize: 12, color: p.muted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('$weeks ${s.weeksLabel}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: p.ink)),
                    Text('$days ${s.daysLabel} · $hours ${s.hoursLabel}', style: TextStyle(fontSize: 12, color: p.muted)),
                  ],
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),
        Text('Saltar a un mes', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.muted)),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 12,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.9,
          ),
          itemBuilder: (_, idx) {
            final m = idx + 1;
            final mPrefix = '${_focusedMonth.year}-${m.toString().padLeft(2, '0')}-';
            final mCount = _entries.keys.where((k) => k.startsWith(mPrefix) && _entries[k]!.shiftCode != null).length;
            final label = DateFormat.MMM(locale).format(DateTime(_focusedMonth.year, m)).toUpperCase();
            return InkWell(
              onTap: () => setState(() {
                _focusedMonth = DateTime(_focusedMonth.year, m);
                _tabIndex = 0;
              }),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: m == _focusedMonth.month ? p.ink : p.gridLine),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.ink)),
                    Text('$mCount d', style: TextStyle(fontSize: 10, color: p.muted)),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSettingsView(AppStrings s, ShiftoPalette p) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.tabSettings, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.ink)),
        const SizedBox(height: 14),
        _actionCard(
          icon: Icons.palette_outlined,
          title: 'Mis turnos y alarmas',
          subtitle: 'Personaliza siglas, colores, horarios y despertador (${_shifts.length} activos)',
          p: p,
          onTap: _openShiftManager,
        ),
        _actionCard(
          icon: Icons.download_outlined,
          title: 'Importar desde Google Calendar / Shifter',
          subtitle: 'Trae tus turnos desde el calendario del móvil o archivo .ics · Incluye guía',
          p: p,
          onTap: _openCalendarImporter,
        ),
        _actionCard(
          icon: Icons.people_outline,
          title: 'Modo Pareja (Archivo .shifto y QR)',
          subtitle: _partnerMode ? 'Activo con $_partnerName · Incluye guía' : 'Enviar gratis · Cargar pareja en Versión Pro · Incluye guía',
          p: p,
          showProTag: true,
          onTap: _openPartnerSync,
        ),
        _actionCard(
          icon: Icons.backup_outlined,
          title: 'Copia de seguridad local',
          subtitle: 'Exporta o restaura tus turnos y todas tus notas (.shiftobackup)',
          p: p,
          onTap: _openBackupSheet,
        ),
        _actionCard(
          icon: Icons.widgets_outlined,
          title: 'Widgets de inicio (4×1 y 4×4)',
          subtitle: 'Actualiza los widgets de tu pantalla de inicio ahora',
          p: p,
          showProTag: true,
          onTap: () {
            _syncWidgets();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Widgets 4×1 y 4×4 actualizados.')),
            );
          },
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.gridLine),
          ),
          child: SwitchListTile(
            title: Text(s.darkMode, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
            value: widget.isDark,
            onChanged: widget.onToggleDark,
          ),
        ),
        const SizedBox(height: 16),
        Text(s.appearance, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.muted)),
        const SizedBox(height: 8),
        ...ShiftoStyle.values.map((st) {
          final sample = ShiftoPalette.resolve(st, widget.isDark);
          final selected = widget.style == st;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: selected ? p.ink : p.gridLine, width: selected ? 2 : 1),
            ),
            child: ListTile(
              leading: _miniStyleSwatch(sample),
              title: Row(
                children: [
                  Expanded(
                    child: Text(sample.name, style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontSize: 14)),
                  ),
                  if (sample.isProOnly) buildProTag(),
                ],
              ),
              subtitle: Text(sample.subtitle, style: TextStyle(fontSize: 12, color: p.muted)),
              trailing: selected ? Icon(Icons.check_circle, color: p.ink) : null,
              onTap: () => widget.onSelectStyle(st),
            ),
          );
        }),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: () {
            _versionTaps++;
            if (_versionTaps >= 7) {
              _versionTaps = 0;
              widget.onToggleProTest();
              HapticFeedback.heavyImpact();
            }
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.gridLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isPro ? s.proActiveLabel : s.freeActiveLabel,
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  'Shifto v0.3.0 · 100% Local & Offline (toca 7 veces para alternar Versión Pro / Gratis)',
                  style: TextStyle(fontSize: 11, color: p.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required ShiftoPalette p,
    required VoidCallback onTap,
    bool showProTag = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.gridLine),
      ),
      child: ListTile(
        leading: Icon(icon, color: p.ink),
        title: Row(
          children: [
            Expanded(
              child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontSize: 14)),
            ),
            if (showProTag) ...[
              const SizedBox(width: 6),
              buildProTag(),
            ],
          ],
        ),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: p.muted)),
        trailing: Icon(Icons.chevron_right, color: p.muted),
        onTap: onTap,
      ),
    );
  }

  Widget _miniStyleSwatch(ShiftoPalette sample) {
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: sample.bg,
        borderRadius: BorderRadius.circular(sample.cellRadius == 0 ? 2 : 8),
        border: Border.all(color: sample.gridLine, width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: sample.cellVisual == CellVisualMode.fullSolid
                    ? const Color(0xFFE5A93B)
                    : const Color(0xFFE5A93B).withAlpha(sample.cellVisual == CellVisualMode.pillBadge ? 255 : 140),
                borderRadius: BorderRadius.circular(sample.cellVisual == CellVisualMode.pillBadge ? 10 : sample.cellRadius / 3),
                border: sample.cellVisual == CellVisualMode.leftStripe
                    ? const Border(left: BorderSide(color: Color(0xFFE5A93B), width: 3))
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: sample.cellVisual == CellVisualMode.fullSolid
                    ? const Color(0xFFD96B52)
                    : const Color(0xFF4A6FA5).withAlpha(sample.cellVisual == CellVisualMode.pillBadge ? 255 : 140),
                borderRadius: BorderRadius.circular(sample.cellVisual == CellVisualMode.pillBadge ? 10 : sample.cellRadius / 3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
