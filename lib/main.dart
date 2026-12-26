import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/backup_codec.dart';
import 'data/calendar_importer.dart';
import 'data/db_helper.dart';
import 'data/partner_codec.dart';
import 'data/native_sync.dart';
import 'l10n/app_strings.dart';
import 'theme/shifto_theme.dart';
import 'widgets/modals.dart';
import 'widgets/phase2_sheets.dart';
import 'data/billing_service.dart';
import 'widgets/onboarding_screen.dart';
import 'widgets/pro_paywall_sheet.dart';

const bool kBetaPro = bool.fromEnvironment('BETA_PRO', defaultValue: false);
const String kProUntil = String.fromEnvironment('PRO_UNTIL', defaultValue: '');
const bool kDevToggle = bool.fromEnvironment('DEV_TOGGLE', defaultValue: false);

const List<FontFeature> kTabularNums = [FontFeature.tabularFigures()];
final ValueNotifier<OnboardingAction?> kOnboardingTrigger = ValueNotifier<OnboardingAction?>(null);

DateTime? _parseProUntilDate() {
  if (kProUntil.isEmpty) return null;
  final parts = kProUntil.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d, 23, 59, 59);
}

String _fmtExtraShort(double h) => '+${h % 1 == 0 ? h.toInt() : h}h';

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
  bool _showWeekNumbers = false;
  bool _prefsLoaded = false;
  bool _onboardingDone = true;
  late bool _isPro;
  int? _trialDaysLeft;
  bool _trialExpired = false;
  ShiftoStyle _style = ShiftoStyle.editorial;

  @override
  void initState() {
    super.initState();
    _evaluateProSync(DateTime.now().millisecondsSinceEpoch);
    BillingService.instance.addListener(_onBillingChanged);
    _loadPrefs();
  }

  @override
  void dispose() {
    BillingService.instance.removeListener(_onBillingChanged);
    super.dispose();
  }

  void _onBillingChanged() {
    if (!mounted) return;
    if (BillingService.instance.isPurchased && !_isPro) {
      setState(() {
        _isPro = true;
        _trialDaysLeft = null;
        _trialExpired = false;
      });
    }
  }

  Future<void> _completeOnboarding(OnboardingAction action) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done_v1', true);
    if (action != OnboardingAction.startBlank) {
      kOnboardingTrigger.value = action;
    }
    if (!mounted) return;
    setState(() => _onboardingDone = true);
  }

  void _evaluateProSync(int effectiveNowMs) {
    if (kBetaPro || BillingService.instance.isPurchased) {
      _isPro = true;
      _trialDaysLeft = null;
      _trialExpired = false;
      return;
    }
    final until = _parseProUntilDate();
    if (until == null) {
      _isPro = false;
      _trialDaysLeft = null;
      _trialExpired = false;
      return;
    }
    final remainingMs = until.millisecondsSinceEpoch - effectiveNowMs;
    if (remainingMs > 0) {
      _isPro = true;
      _trialDaysLeft = (remainingMs / 86400000).ceil();
      _trialExpired = false;
    } else {
      _isPro = false;
      _trialDaysLeft = null;
      _trialExpired = true;
    }
  }

  Future<void> _loadPrefs() async {
    await BillingService.instance.init();
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final prevMax = prefs.getInt('max_seen_ms') ?? 0;
    final effectiveNowMs = nowMs > prevMax ? nowMs : prevMax;
    if (effectiveNowMs > prevMax) {
      await prefs.setInt('max_seen_ms', effectiveNowMs);
    }
    if (!mounted) return;
    setState(() {
      _evaluateProSync(effectiveNowMs);
      _onboardingDone = prefs.getBool('onboarding_done_v1') ?? false;
      _prefsLoaded = true;
      _isDark = prefs.getBool('is_dark') ?? false;
      _showWeekNumbers = prefs.getBool('show_week_numbers') ?? false;
      final savedStyle = prefs.getInt('style_idx') ?? 0;
      if (savedStyle >= 0 && savedStyle < ShiftoStyle.values.length) {
        final s = ShiftoStyle.values[savedStyle];
        _style = (_isPro || s == ShiftoStyle.editorial) ? s : ShiftoStyle.editorial;
      } else {
        _style = ShiftoStyle.editorial;
      }
    });
  }

  Future<void> _setDark(bool v) async {
    setState(() => _isDark = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark', v);
  }

  Future<void> _setShowWeekNumbers(bool v) async {
    setState(() => _showWeekNumbers = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('show_week_numbers', v);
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
      home: !_prefsLoaded
          ? Scaffold(backgroundColor: palette.bg)
          : (!_onboardingDone
              ? OnboardingScreen(
                  palette: palette,
                  onComplete: _completeOnboarding,
                )
              : ShiftoHome(
        isDark: _isDark,
        showWeekNumbers: _showWeekNumbers,
        isPro: _isPro,
        trialDaysLeft: _trialDaysLeft,
        trialExpired: _trialExpired,
        style: _style,
        palette: palette,
        onToggleDark: _setDark,
        onToggleWeekNumbers: _setShowWeekNumbers,
        onSelectStyle: _setStyle,
        onToggleProTest: () => setState(() => _isPro = !_isPro),
      )),
    );
  }
}

class ShiftoHome extends StatefulWidget {
  final bool isDark;
  final bool showWeekNumbers;
  final bool isPro;
  final int? trialDaysLeft;
  final bool trialExpired;
  final ShiftoStyle style;
  final ShiftoPalette palette;
  final ValueChanged<bool> onToggleDark;
  final ValueChanged<bool> onToggleWeekNumbers;
  final ValueChanged<ShiftoStyle> onSelectStyle;
  final VoidCallback onToggleProTest;

  const ShiftoHome({
    super.key,
    required this.isDark,
    required this.showWeekNumbers,
    required this.isPro,
    this.trialDaysLeft,
    this.trialExpired = false,
    required this.style,
    required this.palette,
    required this.onToggleDark,
    required this.onToggleWeekNumbers,
    required this.onSelectStyle,
    required this.onToggleProTest,
  });

  @override
  State<ShiftoHome> createState() => _ShiftoHomeState();
}

class _ShiftoHomeState extends State<ShiftoHome> {
  int _tabIndex = 0; // 0 = Mes, 1 = Año, 2 = Resumen, 3 = Ajustes
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime.now();
  int _monthSlideDir = 1;

  ShiftTypeList _shifts = List<ShiftType>.from(DbHelper.defaultShifts);
  ShiftTypeMap _shiftMap = {};
  DayEntryMap _entries = {};
  DayNoteMap _notesByDay = {};
  DayEntryList _allSwaps = [];

  bool _partnerMode = false;
  bool _partnerIsPreview = false;
  String _partnerName = 'Pareja';
  PartnerEntryMap _partnerEntries = {};

  bool _paintMode = false;
  String? _activeBrush = 'M';
  String? _lastPaintedKey;
  bool _workWeek5Days = true;
  int _versionTaps = 0;
  DateTime? _lastPatternStart;
  int _lastPatternDays = 0;
  DayEntryMap? _lastPatternSnapshot;

  // Estadísticas y notas en Resumen
  int _summaryScope = 1; // 0 = Mes, 1 = Año, 2 = Rango
  DateTime _rangeStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _rangeEnd = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  DayEntryMap _rangeEntries = {};
  final Set<String> _excludedGlobalCodes = {};

  bool _nearNotesUpcoming = true;
  DayNoteList _nearNotes = [];
  DayNoteList _searchResults = [];
  bool _hasSearchedNotes = false;

  final TextEditingController _searchNotesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _searchNotesController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ShiftoHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPro && !widget.isPro && _partnerMode && !_partnerIsPreview) {
      _partnerMode = false;
      _syncWidgets();
    } else if (oldWidget.isDark != widget.isDark) {
      _syncWidgets();
    }
  }

  Future<void> _initData() async {
    NativeSync.listenIncomingFiles(_handleIncomingFile);
    final prefs = await SharedPreferences.getInstance();
    _partnerName = prefs.getString('partner_name') ?? 'Pareja';
    _partnerMode = widget.isPro && (prefs.getBool('partner_enabled') ?? false);
    await _loadShifts();
    await _loadYear(_focusedMonth.year);
    await _refreshSummaryData();
    final obAction = kOnboardingTrigger.value;
    if (obAction != null && mounted) {
      kOnboardingTrigger.value = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (obAction == OnboardingAction.openPattern) {
          _openPatternGenerator();
        } else if (obAction == OnboardingAction.importCalendar) {
          _openCalendarImporter();
        }
      });
    }
    final pending = await NativeSync.consumePendingFile();
    if (pending != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleIncomingFile(pending);
      });
    }
  }

  Future<void> _handleIncomingFile(IncomingFilePayload file) async {
    final raw = file.content.trim();
    final p = widget.palette;
    final st = AppStrings.of(context);
    if (raw.startsWith(BackupCodec.prefix)) {
      try {
        final decoded = BackupCodec.decode(raw);
        final nEntries = (decoded['entries'] is List) ? (decoded['entries'] as List).length : 0;
        final nNotes = (decoded['notes'] is List) ? (decoded['notes'] as List).length : 0;
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: p.surface,
            title: Text(st.confirmRestoreTitle, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
            content: Text(
              'Archivo: ${file.name}\nSe sustituirán tus datos actuales por $nEntries días y $nNotes notas.',
              style: TextStyle(fontSize: 13, color: p.muted),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(st.cancelBtn)),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD96B52), foregroundColor: Colors.white),
                child: Text(st.restoreBtn),
              ),
            ],
          ),
        );
        if (ok != true) return;
        await DbHelper.instance.restoreFullBackup(decoded);
        await _loadShifts();
        await _loadYear(_focusedMonth.year);
        await _refreshSummaryData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Copia .shiftobck restaurada correctamente.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString().replaceFirst("FormatException: ", "")}')),
        );
      }
    } else if (raw.startsWith(PartnerCodec.prefix)) {
      try {
        final decoded = PartnerCodec.decode(raw);
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: p.surface,
            title: Text(st.incomingPartnerTitle, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
            content: Text(
              '${decoded.ownerName} (${decoded.entries.length} días)${widget.isPro ? '' : '\nVista previa de Versión Pro.'}',
              style: TextStyle(fontSize: 13, color: p.muted),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(st.cancelBtn)),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.surface),
                child: Text(st.done),
              ),
            ],
          ),
        );
        if (ok != true) return;
        final isDemoPreview = !widget.isPro;
        if (widget.isPro) {
          await DbHelper.instance.replacePartnerEntries(decoded.entries);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('partner_name', decoded.ownerName);
          await prefs.setBool('partner_enabled', true);
        }
        setState(() {
          _partnerName = decoded.ownerName;
          _partnerEntries = decoded.entries;
          _partnerMode = true;
          _partnerIsPreview = isDemoPreview;
          _tabIndex = 0;
        });
        _syncWidgets();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString().replaceFirst("FormatException: ", "")}')),
        );
      }
    }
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

  DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  int _isoWeekNumber(DateTime date) {
    final d = DateTime.utc(date.year, date.month, date.day);
    final thursday = d.add(Duration(days: 4 - d.weekday));
    final firstJan = DateTime.utc(thursday.year, 1, 1);
    return ((thursday.difference(firstJan).inDays) ~/ 7) + 1;
  }

  String _formatDuration(double totalHours) {
    final totalMin = (totalHours * 60).round();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h}h ${m}m';
  }

  Future<void> _loadYear(int year) async {
    final data = await DbHelper.instance.getEntriesForYear(year);
    final notes = await DbHelper.instance.getNotesForYear(year);
    final pData = await DbHelper.instance.getPartnerEntriesForYear(year);
    final swaps = await DbHelper.instance.getAllSwaps();
    if (!mounted) return;
    setState(() {
      _entries = data;
      _notesByDay = notes;
      _allSwaps = swaps;
      if (!_partnerIsPreview) {
        _partnerEntries = pData;
        if (pData.isEmpty && _partnerMode) _partnerMode = false;
      }
    });
    _syncWidgets();
  }

  Future<void> _refreshSummaryData() async {
    await _loadRangeEntries();
    await _loadNearNotes();
    final swaps = await DbHelper.instance.getAllSwaps();
    if (mounted) setState(() => _allSwaps = swaps);
    if (_hasSearchedNotes) {
      await _runNoteSearch();
    }
  }

  Future<void> _loadRangeEntries() async {
    final start = _rangeStart.isBefore(_rangeEnd) ? _rangeStart : _rangeEnd;
    final end = _rangeStart.isBefore(_rangeEnd) ? _rangeEnd : _rangeStart;
    final data = await DbHelper.instance.getEntriesInRange(_dateKey(start), _dateKey(end));
    if (!mounted) return;
    setState(() => _rangeEntries = data);
  }

  Future<void> _loadNearNotes() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final DateTime start = _nearNotesUpcoming ? today : today.subtract(const Duration(days: 30));
    final DateTime end = _nearNotesUpcoming ? today.add(const Duration(days: 30)) : today.subtract(const Duration(days: 1));
    final notes = await DbHelper.instance.getNotesInRange(
      _dateKey(start),
      _dateKey(end),
      descending: !_nearNotesUpcoming,
    );
    if (!mounted) return;
    setState(() => _nearNotes = notes);
  }

  Future<void> _runNoteSearch() async {
    final q = _searchNotesController.text.trim();
    if (q.isEmpty) {
      setState(() {
        _hasSearchedNotes = false;
        _searchResults = [];
      });
      return;
    }
    final res = await DbHelper.instance.searchNotes(q);
    if (!mounted) return;
    setState(() {
      _hasSearchedNotes = true;
      _searchResults = res;
    });
  }

  void _syncWidgets() {
    NativeSync.push(
      isDark: widget.isDark,
      isPro: widget.isPro,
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
    HapticFeedback.selectionClick();
    setState(() {
      _monthSlideDir = delta >= 0 ? 1 : -1;
      _focusedMonth = next;
    });
    if (yearChanged) await _loadYear(next.year);
  }

  Future<void> _changeYear(int delta) async {
    final next = DateTime(_focusedMonth.year + delta, _focusedMonth.month);
    setState(() => _focusedMonth = next);
    await _loadYear(next.year);
  }

  Future<void> _jumpToToday() async {
    final now = DateTime.now();
    final yearChanged = now.year != _focusedMonth.year;
    setState(() {
      _monthSlideDir = now.isBefore(_focusedMonth) ? -1 : 1;
      _focusedMonth = DateTime(now.year, now.month);
      _selectedDay = now;
    });
    if (yearChanged) await _loadYear(now.year);
  }

  Future<void> _jumpToDate(DateTime date) async {
    final yearChanged = date.year != _focusedMonth.year;
    setState(() {
      _monthSlideDir = date.isBefore(_focusedMonth) ? -1 : 1;
      _focusedMonth = DateTime(date.year, date.month);
      _selectedDay = date;
      _tabIndex = 0;
    });
    if (yearChanged) await _loadYear(date.year);
  }

  Future<void> _saveDayEntryUpdate(DateTime day, DayEntry updated) async {
    final key = updated.dateKey;
    HapticFeedback.selectionClick();
    setState(() {
      if (updated.isEmptyEntry) {
        _entries.remove(key);
      } else {
        _entries[key] = updated;
      }
      _selectedDay = day;
    });
    await DbHelper.instance.saveDayEntry(updated);
    final swaps = await DbHelper.instance.getAllSwaps();
    if (mounted) setState(() => _allSwaps = swaps);
    _syncWidgets();
    if (_summaryScope == 2) await _loadRangeEntries();
  }

  Future<void> _setShiftForDay(DateTime day, String? newShift) async {
    final key = _dateKey(day);
    final base = _entries[key] ?? DayEntry(dateKey: key);
    await _saveDayEntryUpdate(day, base.copyWith(shiftCode: newShift, clearShift: newShift == null));
  }

  Future<void> _paintDay(DateTime day) async {
    final key = _dateKey(day);
    if (_lastPaintedKey == key) return;
    _lastPaintedKey = key;
    await _setShiftForDay(day, _activeBrush);
  }

  void _onTapDay(DateTime day) {
    if (_paintMode) {
      _lastPaintedKey = null;
      _paintDay(day);
      return;
    }
    if (DateUtils.isSameDay(day, _selectedDay)) {
      _openDayDetailSheet(day);
    } else {
      HapticFeedback.selectionClick();
      setState(() => _selectedDay = day);
    }
  }

  Future<DayNote?> _addNoteForDay(DateTime day, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return null;
    final key = _dateKey(day);
    final created = await DbHelper.instance.addNote(dateKey: key, text: clean);
    if (created == null || !mounted) return null;
    HapticFeedback.lightImpact();
    setState(() {
      final list = List<DayNote>.from(_notesByDay[key] ?? const <DayNote>[])..add(created);
      _notesByDay[key] = list;
    });
    _syncWidgets();
    await _loadNearNotes();
    if (_hasSearchedNotes) await _runNoteSearch();
    return created;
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
    await _loadNearNotes();
    if (_hasSearchedNotes) await _runNoteSearch();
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
    await _loadNearNotes();
    if (_hasSearchedNotes) await _runNoteSearch();
  }

  Future<void> _createAlarmForDay(DateTime day) async {
    final key = _dateKey(day);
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
          ? 'Alarma para ${shift.name} (${day.day}/${day.month})'
          : 'Nueva alarma (${day.day}/${day.month})',
    );
    if (picked == null || !mounted) return;

    final label = shift != null
        ? 'Shifto · ${shift.name} (${day.day}/${day.month})'
        : 'Shifto · ${day.day}/${day.month}';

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

  List<String> get _recentCoworkers {
    final seen = <String>{};
    final out = <String>[];
    for (final s in _allSwaps) {
      final n = s.swapPerson.trim();
      if (n.isNotEmpty && seen.add(n.toLowerCase())) out.add(n);
    }
    return out;
  }

  void _openDayDetailSheet(DateTime day) {
    final key = _dateKey(day);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DayDetailSheet(
        day: day,
        shifts: _shifts,
        initialEntry: _entries[key] ?? DayEntry(dateKey: key),
        initialNotes: List<DayNote>.from(_notesByDay[key] ?? const <DayNote>[]),
        recentCoworkers: _recentCoworkers,
        partnerMode: _partnerMode && _partnerEntries.isNotEmpty,
        partnerName: _partnerName,
        partnerEntry: _partnerEntries[key],
        palette: widget.palette,
        strings: AppStrings.of(context),
        onUpdateEntry: (entry) => _saveDayEntryUpdate(day, entry),
        onAddNote: (txt) => _addNoteForDay(day, txt),
        onToggleNote: _toggleNote,
        onDeleteNote: _deleteNote,
        onCreateAlarm: () => _createAlarmForDay(day),
      ),
    );
  }

  void _openShareMonthSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareMonthSheet(
        month: _focusedMonth,
        weekdaysShort: AppStrings.of(context).weekdaysShort,
        shifts: _shifts,
        entries: _entries,
        palette: widget.palette,
        isDark: widget.isDark,
        partnerAvailable: _partnerMode && _partnerEntries.isNotEmpty,
        partnerName: _partnerName,
        partnerEntries: _partnerEntries,
        isPro: widget.isPro,
      ),
    );
  }

  Future<void> _openProPaywall() async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProPaywallSheet(palette: widget.palette),
    );
  }

  Future<void> _exportYearIcs() async {
    if (!widget.isPro) {
      await _openProPaywall();
      return;
    }
    final year = _focusedMonth.year;
    final ics = CalendarImporter.buildIcs(year: year, shifts: _shifts, entries: _entries);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/shifto_$year.ics');
    await file.writeAsString(ics);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Shifto $year (.ics)',
      text: 'Calendario de turnos Shifto $year (.ics)',
    );
  }

  void _openSharedFreeDaysSheet() {
    if (!(_partnerMode && _partnerEntries.isNotEmpty)) {
      _openPartnerSync();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SharedFreeDaysSheet(
        referenceMonth: _focusedMonth,
        partnerName: _partnerName,
        isPreview: _partnerIsPreview,
        previewPartnerEntries: _partnerEntries,
        palette: widget.palette,
        onJumpToDate: _jumpToDate,
      ),
    );
  }

  void _openMonthJumpSheet() {
    final p = widget.palette;
    final locale = Localizations.localeOf(context).languageCode;
    int pickerYear = _focusedMonth.year;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: p.gridLine, borderRadius: BorderRadius.circular(2)),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setLocal(() => pickerYear--),
                    icon: Icon(Icons.chevron_left, color: p.ink),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$pickerYear',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.ink, fontFeatures: kTabularNums),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setLocal(() => pickerYear++),
                    icon: Icon(Icons.chevron_right, color: p.ink),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 12,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.1,
                ),
                itemBuilder: (_, idx) {
                  final m = idx + 1;
                  final label = DateFormat.MMM(locale).format(DateTime(pickerYear, m)).toUpperCase();
                  final isActive = pickerYear == _focusedMonth.year && m == _focusedMonth.month;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final target = DateTime(pickerYear, m);
                      final yearChanged = pickerYear != _focusedMonth.year;
                      setState(() {
                        _monthSlideDir = target.isBefore(_focusedMonth) ? -1 : 1;
                        _focusedMonth = target;
                        _selectedDay = DateTime(pickerYear, m, 1);
                      });
                      if (yearChanged) await _loadYear(pickerYear);
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isActive ? p.ink : p.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isActive ? p.ink : p.gridLine),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isActive ? p.surface : p.ink,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _jumpToToday();
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: p.gridLine),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  child: Text('Ir a hoy', style: TextStyle(fontWeight: FontWeight.w800, color: p.ink)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
        canUndo: _lastPatternStart != null && _lastPatternSnapshot != null && _lastPatternDays > 0,
        onSnapshotCaptured: (start, days, snap) {
          _lastPatternStart = start;
          _lastPatternDays = days;
          _lastPatternSnapshot = snap;
        },
        onUndo: () async {
          if (_lastPatternStart == null || _lastPatternSnapshot == null) return;
          await DbHelper.instance.restoreShiftSnapshot(
            startDate: _lastPatternStart!,
            totalDays: _lastPatternDays,
            snapshot: _lastPatternSnapshot!,
          );
          _lastPatternStart = null;
          _lastPatternDays = 0;
          _lastPatternSnapshot = null;
          await _loadYear(_focusedMonth.year);
          await _refreshSummaryData();
        },
        onApplied: () async {
          await _loadYear(_focusedMonth.year);
          await _refreshSummaryData();
        },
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
          await _refreshSummaryData();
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
          await _refreshSummaryData();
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
                  _buildYearGridView(s, p),
                  _buildSummaryView(s, p),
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
          border: Border(top: BorderSide(color: p.gridLine, width: p.borderWidth > 0 ? p.borderWidth : 0.8)),
        ),
        child: NavigationBar(
          height: 58,
          backgroundColor: p.surface,
          elevation: 0,
          indicatorColor: p.navIndicator.withAlpha(42),
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) {
            setState(() {
              _tabIndex = idx;
              if (idx != 0 && _paintMode) _paintMode = false;
            });
            if (idx == 2) _refreshSummaryData();
          },
          destinations: [
            NavigationDestination(icon: const Icon(Icons.calendar_view_month_outlined), label: s.tabMonth),
            NavigationDestination(icon: const Icon(Icons.grid_view_outlined), label: '${_focusedMonth.year}'),
            NavigationDestination(icon: const Icon(Icons.bar_chart_outlined), label: s.tabSummary),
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

  // ============================================================================
  // PESTAÑA 1: MES
  // ============================================================================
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
    final hasPartner = _partnerMode && _partnerEntries.isNotEmpty;

    int sharedFreeDays = 0;
    if (hasPartner) {
      for (int d = 1; d <= daysInMonth; d++) {
        final k = _dateKey(DateTime(_focusedMonth.year, _focusedMonth.month, d));
        if (_entries[k]?.shiftCode == null && _partnerEntries[k]?.shiftCode == null) sharedFreeDays++;
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: _openMonthJumpSheet,
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              monthLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: p.uppercaseHeaders ? 0.6 : -0.2,
                                color: p.ink,
                                fontFeatures: kTabularNums,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.keyboard_arrow_down, size: 18, color: p.muted),
                        ],
                      ),
                    ),
                    if (hasPartner)
                      InkWell(
                        onTap: _openSharedFreeDaysSheet,
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Con $_partnerName · $sharedFreeDays libres juntos',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF5C8D73)),
                              ),
                              const Icon(Icons.chevron_right, size: 14, color: Color(0xFF5C8D73)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (!isCurrentMonth)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    onTap: _jumpToToday,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.gridLine),
                      ),
                      child: Text('Hoy', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.ink)),
                    ),
                  ),
                ),
              if (!_paintMode)
                InkWell(
                  onTap: _openShareMonthSheet,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Icon(Icons.ios_share_outlined, size: 19, color: p.ink),
                  ),
                ),
              InkWell(
                onTap: _openPartnerSync,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        hasPartner ? Icons.people : Icons.people_outline,
                        size: 21,
                        color: hasPartner ? const Color(0xFF5C8D73) : p.ink,
                      ),
                      if (hasPartner)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(color: Color(0xFF5C8D73), shape: BoxShape.circle),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 2),
              if (_paintMode)
                FilledButton.icon(
                  onPressed: () => setState(() => _paintMode = false),
                  icon: const Icon(Icons.check, size: 16),
                  label: Text(s.done, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE5A93B),
                    foregroundColor: const Color(0xFF161614),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                )
              else
                InkWell(
                  onTap: () => setState(() => _paintMode = true),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: p.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.gridLine),
                    ),
                    child: Icon(Icons.brush_outlined, size: 19, color: p.ink),
                  ),
                ),
            ],
          ),
        ),

        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          child: _paintMode
              ? Column(
                  children: [
                    _buildBrushBar(s, p),
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 5),
                      child: Text(s.dragHint, style: TextStyle(fontSize: 11, color: p.muted, fontWeight: FontWeight.w600)),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
          child: Row(
            children: [
              if (widget.showWeekNumbers)
                SizedBox(
                  width: 22,
                  child: Center(
                    child: Text('S', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.muted.withAlpha(150))),
                  ),
                ),
              ...List.generate(7, (i) {
                final isWeekend = i >= 5;
                return Expanded(
                  child: Center(
                    child: Text(
                      s.weekdaysShort[i],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isWeekend ? FontWeight.w900 : FontWeight.w700,
                        color: isWeekend ? p.todayHighlight.withAlpha(210) : p.muted,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: !_paintMode
                  ? (details) {
                      final v = details.primaryVelocity ?? 0;
                      if (v < -220) _changeMonth(1);
                      if (v > 220) _changeMonth(-1);
                    }
                  : null,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, anim) {
                  final offsetAnim = Tween<Offset>(
                    begin: Offset(0.05 * _monthSlideDir, 0),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut));
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(position: offsetAnim, child: child),
                  );
                },
                child: Row(
                  key: ValueKey('${_focusedMonth.year}-${_focusedMonth.month}'),
                  children: [
                    if (widget.showWeekNumbers)
                      SizedBox(
                        width: 22,
                        child: Column(
                          children: List.generate(rowCount, (r) {
                            final rowMonday = DateTime(_focusedMonth.year, _focusedMonth.month, r * 7 - leadingBlanks + 1);
                            final wk = _isoWeekNumber(rowMonday);
                            return Expanded(
                              child: Center(
                                child: Text(
                                  '$wk',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.muted.withAlpha(170),
                                    fontFeatures: kTabularNums,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    Expanded(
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
                                final isWeekendCol = (index % 7) >= 5;
                                if (dayNum < 1 || dayNum > daysInMonth) {
                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isWeekendCol && p.cellVisual == CellVisualMode.flatGrid
                                          ? (widget.isDark ? Colors.white.withAlpha(6) : Colors.black.withAlpha(6))
                                          : null,
                                      border: p.cellVisual == CellVisualMode.flatGrid
                                          ? Border.all(color: p.gridLine.withAlpha(80), width: 0.5)
                                          : null,
                                    ),
                                  );
                                }

                                final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
                                final key = _dateKey(date);
                                final entry = _entries[key];
                                final shift = entry?.shiftCode != null ? _shiftMap[entry!.shiftCode] : null;
                                final partner = hasPartner ? _partnerEntries[key] : null;
                                final isSharedFree = hasPartner && shift == null && partner == null;
                                final isSelected = DateUtils.isSameDay(date, _selectedDay);
                                final isToday = DateUtils.isSameDay(date, now);
                                final noteCount = _notesByDay[key]?.length ?? 0;

                                return GestureDetector(
                                  onTap: () => _onTapDay(date),
                                  onDoubleTap: _paintMode ? null : () => _openDayDetailSheet(date),
                                  child: _buildStyledCell(
                                    p: p,
                                    dayNum: dayNum,
                                    isWeekend: isWeekendCol,
                                    entry: entry,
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
                  ],
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 6),
        _buildCompactDayBar(s, p),
      ],
    );
  }

  Widget _buildStyledCell({
    required ShiftoPalette p,
    required int dayNum,
    required bool isWeekend,
    required DayEntry? entry,
    required ShiftType? shift,
    required PartnerDayEntry? partner,
    required bool isSharedFree,
    required bool isSelected,
    required bool isToday,
    required int noteCount,
  }) {
    final shiftColor = shift != null ? p.shiftColor(Color(shift.colorValue), isDark: widget.isDark) : null;
    final isHoliday = entry?.isHoliday ?? false;
    final extraHours = entry?.extraHours ?? 0;
    final hasSwap = (entry?.swapDir ?? 0) != 0;

    Color bg = p.surface;
    if (shiftColor == null && isWeekend && p.cellVisual != CellVisualMode.pillBadge) {
      bg = Color.alphaBlend(
        widget.isDark ? Colors.white.withAlpha(9) : Colors.black.withAlpha(9),
        p.surface,
      );
    }
    Color numColor = isHoliday
        ? const Color(0xFFD96B52)
        : (isToday ? p.todayHighlight : (isWeekend && shiftColor == null ? p.muted : p.ink));
    Color codeColor = p.ink;

    if (p.cellVisual == CellVisualMode.fullSolid && shiftColor != null) {
      bg = shiftColor;
      numColor = ShiftoPalette.contrastText(shiftColor);
      codeColor = numColor;
    } else if (p.cellVisual == CellVisualMode.neonGlow && shiftColor != null) {
      bg = shiftColor.withAlpha(widget.isDark ? 34 : 22);
      codeColor = shiftColor;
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
      border = Border.all(color: p.ink, width: 2.1);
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
    } else if (p.cellVisual == CellVisualMode.neonGlow && shiftColor != null) {
      border = Border.all(color: shiftColor, width: widget.isDark ? 1.65 : 1.5);
    } else if (p.borderWidth > 0) {
      border = Border.all(color: p.gridLine, width: p.borderWidth * 0.65);
    }

    Widget topRightIndicator() {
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
        boxShadow: p.cellVisual == CellVisualMode.neonGlow && shiftColor != null
            ? [
                BoxShadow(
                  color: shiftColor.withAlpha(widget.isDark ? 145 : 75),
                  blurRadius: widget.isDark ? 10 : 6,
                  spreadRadius: widget.isDark ? 0.5 : 0,
                ),
              ]
            : (p.cardShadow
                ? [BoxShadow(color: Colors.black.withAlpha(14), blurRadius: 4, offset: const Offset(0, 1))]
                : null),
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
                        isHoliday ? '$dayNum·' : '$dayNum',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isToday || isHoliday ? FontWeight.w900 : FontWeight.w600,
                          color: numColor,
                          fontFeatures: kTabularNums,
                        ),
                      ),
                      topRightIndicator(),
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
                              fontSize: p.cellVisual == CellVisualMode.fullSolid ? 16 : (p.isNeon ? 15.5 : 14.5),
                              fontWeight: FontWeight.w900,
                              letterSpacing: p.isNeon ? 1.0 : 0,
                              color: codeColor,
                              shadows: p.isNeon && shiftColor != null
                                  ? (widget.isDark
                                      ? [
                                          Shadow(color: shiftColor, blurRadius: 8),
                                          Shadow(color: shiftColor.withAlpha(190), blurRadius: 16),
                                        ]
                                      : [
                                          Shadow(color: shiftColor.withAlpha(115), blurRadius: 5),
                                        ])
                                  : null,
                            ),
                          )
                  else
                    const SizedBox(height: 12),
                  if (hasSwap || extraHours > 0)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (extraHours > 0)
                          Text(
                            _fmtExtraShort(extraHours),
                            style: TextStyle(fontSize: 8, height: 1.0, fontWeight: FontWeight.w900, color: numColor, fontFeatures: kTabularNums),
                          )
                        else
                          const SizedBox.shrink(),
                        if (hasSwap)
                          Text(
                            '⇄',
                            style: TextStyle(fontSize: 9.5, height: 1.0, fontWeight: FontWeight.w900, color: numColor),
                          ),
                      ],
                    )
                  else
                    const SizedBox(height: 2),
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
            final col = p.shiftColor(Color(sh.colorValue), isDark: widget.isDark);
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
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ActionChip(
              avatar: Icon(Icons.repeat, size: 15, color: p.ink),
              label: Text(s.patternBtn, style: TextStyle(fontSize: 12, color: p.ink, fontWeight: FontWeight.w700)),
              onPressed: _openPatternGenerator,
            ),
          ),
          ActionChip(
            avatar: Icon(Icons.add, size: 15, color: p.ink),
            label: Text('Turnos', style: TextStyle(fontSize: 12, color: p.ink)),
            onPressed: _openShiftManager,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDayBar(AppStrings s, ShiftoPalette p) {
    final locale = Localizations.localeOf(context).languageCode;
    final key = _dateKey(_selectedDay);
    final entry = _entries[key];
    final shift = entry?.shiftCode != null ? _shiftMap[entry!.shiftCode] : null;
    final hasPartner = _partnerMode && _partnerEntries.isNotEmpty;
    final partner = hasPartner ? _partnerEntries[key] : null;
    final noteCount = _notesByDay[key]?.length ?? 0;
    final dateShort = DateFormat.MMMEd(locale).format(_selectedDay);

    final subtitleParts = <String>[];
    subtitleParts.add(shift != null ? (shift.schedule.isNotEmpty ? '${shift.name} · ${shift.schedule}' : shift.name) : s.freeDay);
    if (entry?.isHoliday == true) subtitleParts.add('Festivo');
    if ((entry?.extraHours ?? 0) > 0) subtitleParts.add(_fmtExtraShort(entry!.extraHours));
    if ((entry?.swapDir ?? 0) != 0) subtitleParts.add('⇄ ${entry!.swapPerson}');
    if (hasPartner) subtitleParts.add('$_partnerName: ${partner?.shiftCode ?? s.freeDay}');

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(p.cellRadius == 0 ? 4 : 14),
        child: InkWell(
          onTap: () => _openDayDetailSheet(_selectedDay),
          borderRadius: BorderRadius.circular(p.cellRadius == 0 ? 4 : 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(p.cellRadius == 0 ? 4 : 14),
              border: Border.all(color: p.gridLine, width: p.borderWidth > 0 ? p.borderWidth * 0.85 : 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 28,
                  decoration: BoxDecoration(
                    color: shift != null ? p.shiftColor(Color(shift.colorValue), isDark: widget.isDark) : p.gridLine,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dateShort,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums),
                      ),
                      Text(
                        subtitleParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.muted, fontFeatures: kTabularNums),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: noteCount > 0 ? p.navIndicator.withAlpha(35) : p.bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.gridLine),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notes_rounded, size: 14, color: p.ink),
                      const SizedBox(width: 4),
                      Text(
                        noteCount > 0 ? '$noteCount' : 'Editar',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _createAlarmForDay(_selectedDay),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: p.bg,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.gridLine),
                    ),
                    child: Icon(Icons.alarm_add, size: 17, color: p.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // PESTAÑA 2: VISTA ANUAL (12 MESES EN PEQUEÑITO)
  // ============================================================================
  Widget _buildYearGridView(AppStrings s, ShiftoPalette p) {
    final year = _focusedMonth.year;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _changeYear(-1),
                style: OutlinedButton.styleFrom(
                  backgroundColor: p.surface,
                  side: BorderSide(color: p.gridLine),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: Text('${year - 1}', style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                '$year',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.ink, letterSpacing: 1.0, fontFeatures: kTabularNums),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _changeYear(1),
                style: OutlinedButton.styleFrom(
                  backgroundColor: p.surface,
                  side: BorderSide(color: p.gridLine),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: Text('${year + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            s.tapMonthHint,
            style: TextStyle(fontSize: 11, color: p.muted, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 12),

        for (int row = 0; row < 6; row++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildMiniMonthCard(year, row * 2 + 1, now, s, p)),
              const SizedBox(width: 10),
              Expanded(child: _buildMiniMonthCard(year, row * 2 + 2, now, s, p)),
            ],
          ),
          const SizedBox(height: 14),
        ],

        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.gridLine),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            children: _shifts.map((sh) {
              final sc = p.shiftColor(Color(sh.colorValue), isDark: widget.isDark);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: sc,
                      borderRadius: BorderRadius.circular(3),
                      boxShadow: p.isNeon ? [BoxShadow(color: sc.withAlpha(widget.isDark ? 170 : 90), blurRadius: 5)] : null,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${sh.code} · ${sh.name}',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.ink),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniMonthCard(int year, int month, DateTime now, AppStrings s, ShiftoPalette p) {
    final locale = Localizations.localeOf(context).languageCode;
    final monthName = DateFormat.MMMM(locale).format(DateTime(year, month)).toUpperCase();
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    final blanks = DateTime(year, month, 1).weekday - 1;
    final rows = (blanks + daysInMonth + 6) ~/ 7;
    final isCurrentMonth = year == now.year && month == now.month;

    return InkWell(
      onTap: () {
        setState(() {
          _focusedMonth = DateTime(year, month);
          _selectedDay = DateTime(year, month, 1);
          _tabIndex = 0;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          children: [
            Text(
              monthName,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: isCurrentMonth ? p.todayHighlight : p.ink,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: List.generate(7, (i) {
                return Expanded(
                  child: Center(
                    child: Text(
                      s.weekdaysShort[i],
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: i >= 5 ? p.todayHighlight.withAlpha(200) : p.muted,
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 3),
            for (int r = 0; r < rows; r++)
              Row(
                children: List.generate(7, (c) {
                  final dayNum = r * 7 + c - blanks + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const Expanded(child: SizedBox(height: 21));
                  }
                  final date = DateTime(year, month, dayNum);
                  final key = _dateKey(date);
                  final entry = _entries[key];
                  final code = entry?.shiftCode;
                  final isHol = entry?.isHoliday ?? false;
                  final shift = code != null ? _shiftMap[code] : null;
                  final partner = (_partnerMode && _partnerEntries.isNotEmpty) ? _partnerEntries[key] : null;
                  final hasNotes = (_notesByDay[key]?.isNotEmpty ?? false);
                  final isToday = DateUtils.isSameDay(date, now);
                  final isWeekend = c >= 5;

                  final Color? shiftCol = shift != null ? p.shiftColor(Color(shift.colorValue), isDark: widget.isDark) : null;
                  final Color cellBg = shiftCol != null
                      ? shiftCol.withAlpha(widget.isDark ? 205 : 225)
                      : (isWeekend
                          ? Color.alphaBlend(widget.isDark ? Colors.white.withAlpha(8) : Colors.black.withAlpha(8), p.surface)
                          : p.surface);
                  final Color fg = shiftCol != null
                      ? ShiftoPalette.contrastText(shiftCol)
                      : (isHol ? const Color(0xFFD96B52) : p.ink);

                  return Expanded(
                    child: Container(
                      height: 21,
                      decoration: BoxDecoration(
                        color: cellBg,
                        border: Border.all(
                          color: isToday ? p.todayHighlight : p.gridLine,
                          width: isToday ? 1.4 : 0.45,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Text(
                              '$dayNum',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: isToday || shiftCol != null || isHol ? FontWeight.w800 : FontWeight.w500,
                                color: fg,
                                fontFeatures: kTabularNums,
                              ),
                            ),
                          ),
                          if (hasNotes)
                            Positioned(
                              top: 1.5,
                              right: 1.5,
                              child: Container(
                                width: 3,
                                height: 3,
                                decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
                              ),
                            ),
                          if (partner != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(height: 2.5, color: Color(partner.colorValue)),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // PESTAÑA 3: RESUMEN (ESTADÍSTICAS + EXTRAS/FESTIVOS + CAMBIOS ⇄ + NOTAS)
  // ============================================================================
  Widget _buildSummaryView(AppStrings s, ShiftoPalette p) {
    final locale = Localizations.localeOf(context).languageCode;

    DayEntryMap activeEntries;
    if (_summaryScope == 0) {
      final prefix = '${_focusedMonth.year}-${_focusedMonth.month.toString().padLeft(2, '0')}-';
      activeEntries = {
        for (final e in _entries.entries)
          if (e.key.startsWith(prefix)) e.key: e.value,
      };
    } else if (_summaryScope == 1) {
      activeEntries = _entries;
    } else {
      activeEntries = _rangeEntries;
    }

    Future<void> pickRangeDate(bool isStart) async {
      final picked = await showDatePicker(
        context: context,
        initialDate: isStart ? _rangeStart : _rangeEnd,
        firstDate: DateTime(2020),
        lastDate: DateTime(2040),
      );
      if (picked == null) return;
      setState(() {
        if (isStart) {
          _rangeStart = picked;
          if (_rangeEnd.isBefore(_rangeStart)) _rangeEnd = _rangeStart;
        } else {
          _rangeEnd = picked;
          if (_rangeStart.isAfter(_rangeEnd)) _rangeStart = _rangeEnd;
        }
      });
      await _loadRangeEntries();
    }

    void shiftRangeWindow(int delta) {
      final span = (_rangeEnd.difference(_rangeStart).inDays).abs() + 1;
      setState(() {
        _rangeStart = _rangeStart.add(Duration(days: span * delta));
        _rangeEnd = _rangeEnd.add(Duration(days: span * delta));
      });
      _loadRangeEntries();
    }

    String fmtShort(DateTime d) => '${d.day}/${d.month}/${d.year.toString().substring(2)}';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Text(
            s.statsTitle,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.0, color: p.ink),
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Mes')),
            ButtonSegment(value: 1, label: Text('Año')),
            ButtonSegment(value: 2, label: Text('Rango')),
          ],
          selected: {_summaryScope},
          onSelectionChanged: (sel) {
            setState(() => _summaryScope = sel.first);
            if (_summaryScope == 2) _loadRangeEntries();
          },
        ),
        const SizedBox(height: 12),

        if (_summaryScope == 0)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(onPressed: () => _changeMonth(-1), icon: Icon(Icons.chevron_left, color: p.ink)),
              Text(
                DateFormat.yMMMM(locale).format(_focusedMonth).toUpperCase(),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.ink),
              ),
              IconButton(onPressed: () => _changeMonth(1), icon: Icon(Icons.chevron_right, color: p.ink)),
            ],
          )
        else if (_summaryScope == 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(onPressed: () => _changeYear(-1), icon: Icon(Icons.chevron_left, color: p.ink)),
              Text(
                '${_focusedMonth.year}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: p.ink, fontFeatures: kTabularNums),
              ),
              IconButton(onPressed: () => _changeYear(1), icon: Icon(Icons.chevron_right, color: p.ink)),
            ],
          )
        else
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => shiftRangeWindow(-1),
                icon: Icon(Icons.chevron_left, color: p.ink),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text('DESDE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.muted)),
                    const SizedBox(height: 3),
                    OutlinedButton(
                      onPressed: () => pickRangeDate(true),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: p.surface,
                        shape: const StadiumBorder(),
                        side: BorderSide(color: p.gridLine),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      child: Text(fmtShort(_rangeStart), style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  children: [
                    Text('HASTA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.muted)),
                    const SizedBox(height: 3),
                    OutlinedButton(
                      onPressed: () => pickRangeDate(false),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: p.surface,
                        shape: const StadiumBorder(),
                        side: BorderSide(color: p.gridLine),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      child: Text(fmtShort(_rangeEnd), style: TextStyle(fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums)),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => shiftRangeWindow(1),
                icon: Icon(Icons.chevron_right, color: p.ink),
              ),
            ],
          ),

        const SizedBox(height: 10),
        _buildStatsTableCard(activeEntries, s, p, showQuota: _summaryScope == 1),

        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ChoiceChip(
              label: const Text('Base 5d/sem', style: TextStyle(fontSize: 11)),
              selected: _workWeek5Days,
              onSelected: (_) => setState(() => _workWeek5Days = true),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('Base 7d/sem', style: TextStyle(fontSize: 11)),
              selected: !_workWeek5Days,
              onSelected: (_) => setState(() => _workWeek5Days = false),
            ),
          ],
        ),

        const SizedBox(height: 22),
        Center(
          child: Text(
            s.swapsTitle,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.9, color: p.ink),
          ),
        ),
        const SizedBox(height: 8),
        _buildSwapBalanceCard(locale, p),

        const SizedBox(height: 22),
        Center(
          child: Text(
            s.nearNotesTitle,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.9, color: p.ink),
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Pasadas')),
            ButtonSegment(value: true, label: Text('Próximas')),
          ],
          selected: {_nearNotesUpcoming},
          onSelectionChanged: (sel) {
            setState(() => _nearNotesUpcoming = sel.first);
            _loadNearNotes();
          },
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.gridLine),
          ),
          child: _nearNotes.isEmpty
              ? Text('No hay notas cercanas', style: TextStyle(fontSize: 13, color: p.muted))
              : Column(
                  children: _nearNotes.map((n) => _buildNoteResultTile(n, locale, p)).toList(),
                ),
        ),

        const SizedBox(height: 22),
        Center(
          child: Text(
            s.searchNotesTitle,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.9, color: p.ink),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchNotesController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _runNoteSearch(),
                style: TextStyle(fontSize: 13, color: p.ink),
                decoration: InputDecoration(
                  hintText: 'Palabra clave (ej. médico, ITV...)',
                  hintStyle: TextStyle(color: p.muted, fontSize: 13),
                  isDense: true,
                  filled: true,
                  fillColor: p.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: p.gridLine),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _runNoteSearch,
              style: FilledButton.styleFrom(
                backgroundColor: p.ink,
                foregroundColor: p.surface,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              child: const Text('BUSCAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.gridLine),
          ),
          child: !_hasSearchedNotes
              ? Text('Escribe un texto y pulsa BUSCAR para ver coincidencias', style: TextStyle(fontSize: 12, color: p.muted))
              : (_searchResults.isEmpty
                  ? Text('No hay datos para mostrar', style: TextStyle(fontSize: 13, color: p.muted))
                  : Column(
                      children: _searchResults.map((n) => _buildNoteResultTile(n, locale, p)).toList(),
                    )),
        ),
      ],
    );
  }

  Widget _buildSwapBalanceCard(String locale, ShiftoPalette p) {
    if (_allSwaps.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: p.gridLine),
        ),
        child: Text(
          'Sin cambios registrados. Toca cualquier día y pulsa «Cambio ⇄» para llevar el control de turnos debidos con compañeros.',
          style: TextStyle(fontSize: 12, color: p.muted, height: 1.35),
        ),
      );
    }

    final displayName = <String, String>{};
    final balance = <String, int>{};
    for (final s in _allSwaps) {
      final k = s.swapPerson.trim().toLowerCase();
      if (k.isEmpty) continue;
      displayName.putIfAbsent(k, () => s.swapPerson.trim());
      balance[k] = (balance[k] ?? 0) + s.swapDir;
    }
    final peopleKeys = balance.keys.toList()..sort((a, b) => balance[b]!.abs().compareTo(balance[a]!.abs()));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.gridLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...peopleKeys.map((k) {
            final net = balance[k] ?? 0;
            final name = displayName[k] ?? k;
            final Color badgeCol = net > 0
                ? const Color(0xFF5C8D73)
                : (net < 0 ? const Color(0xFFD96B52) : p.muted);
            final String label = net > 0
                ? 'Te debe $net'
                : (net < 0 ? 'Le debes ${net.abs()}' : 'En paz (0)');
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.ink)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeCol.withAlpha(32),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: badgeCol, width: 1),
                    ),
                    child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: badgeCol)),
                  ),
                ],
              ),
            );
          }),
          Divider(color: p.gridLine, height: 14),
          Text('Últimos cambios', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted)),
          const SizedBox(height: 4),
          ..._allSwaps.take(5).map((e) {
            final dt = _parseDateKey(e.dateKey);
            final dateLabel = dt != null ? DateFormat.MMMd(locale).format(dt) : e.dateKey;
            final txt = e.swapDir > 0 ? 'Hiciste turno de ${e.swapPerson}' : '${e.swapPerson} hizo tu turno';
            return InkWell(
              onTap: dt != null ? () => _jumpToDate(dt) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(dateLabel, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.muted, fontFeatures: kTabularNums)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(txt, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.ink)),
                    ),
                    Icon(Icons.chevron_right, size: 15, color: p.muted),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildNoteResultTile(DayNote note, String locale, ShiftoPalette p) {
    final dt = _parseDateKey(note.dateKey);
    final dateLabel = dt != null ? DateFormat.yMMMd(locale).format(dt) : note.dateKey;
    return InkWell(
      onTap: dt != null ? () => _jumpToDate(dt) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              note.isDone ? Icons.check_circle : Icons.circle,
              size: note.isDone ? 14 : 7,
              color: note.isDone ? const Color(0xFF5C8D73) : p.todayHighlight,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.text,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: note.isDone ? p.muted : p.ink,
                      decoration: note.isDone ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(dateLabel, style: TextStyle(fontSize: 11, color: p.muted, fontFeatures: kTabularNums)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 16, color: p.muted),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsTableCard(DayEntryMap sourceEntries, AppStrings s, ShiftoPalette p, {bool showQuota = false}) {
    final counts = <String, int>{};
    int workedHolidays = 0;
    int totalHolidays = 0;
    double totalExtraHours = 0;

    for (final e in sourceEntries.values) {
      if (e.shiftCode != null) {
        counts[e.shiftCode!] = (counts[e.shiftCode!] ?? 0) + 1;
      }
      if (e.isHoliday) {
        totalHolidays++;
        if (e.shiftCode != null && (_shiftMap[e.shiftCode!]?.hours ?? 0) > 0) {
          workedHolidays++;
        }
      }
      if (e.extraHours > 0) totalExtraHours += e.extraHours;
    }

    final divisor = _workWeek5Days ? 5.0 : 7.0;
    int globalShifts = 0;
    double globalHours = 0;

    for (final sh in _shifts) {
      final days = counts[sh.code] ?? 0;
      if (!_excludedGlobalCodes.contains(sh.code)) {
        globalShifts += days;
        globalHours += days * sh.hours;
      }
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.gridLine),
      ),
      child: Column(
        children: [
          if (globalShifts > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: _shifts
                      .where((sh) => !_excludedGlobalCodes.contains(sh.code) && (counts[sh.code] ?? 0) > 0)
                      .map((sh) => Expanded(flex: counts[sh.code]!, child: Container(color: p.shiftColor(Color(sh.colorValue), isDark: widget.isDark))))
                      .toList(),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(flex: 5, child: Text('Turnos', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted))),
              Expanded(
                flex: 2,
                child: Text('Cant.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted)),
              ),
              Expanded(
                flex: 3,
                child: Text('Tiempo', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted)),
              ),
              SizedBox(
                width: 46,
                child: Text('Global', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._shifts.map((sh) {
            final days = counts[sh.code] ?? 0;
            final weeks = (days / divisor).toStringAsFixed(1);
            final hours = days * sh.hours;
            final included = !_excludedGlobalCodes.contains(sh.code);
            final col = p.shiftColor(Color(sh.colorValue), isDark: widget.isDark);
            final pillFg = ShiftoPalette.contrastText(col);

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: col,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${sh.code} · ${sh.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: pillFg),
                          ),
                          if (sh.schedule.isNotEmpty)
                            Text(
                              sh.schedule,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 9.5, color: pillFg.withAlpha(210), fontFeatures: kTabularNums),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        Text(
                          (showQuota && sh.annualQuota > 0) ? '$days/${sh.annualQuota}' : '$days',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.ink, fontFeatures: kTabularNums),
                        ),
                        Text(
                          (showQuota && sh.annualQuota > 0)
                              ? ((sh.annualQuota - days) >= 0
                                  ? s.remainingShort(sh.annualQuota - days)
                                  : s.exceededShort(days - sh.annualQuota))
                              : '$weeks ${s.weeksLabel}',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: (showQuota && sh.annualQuota > 0) ? FontWeight.w700 : FontWeight.w500,
                            color: (showQuota && sh.annualQuota > 0)
                                ? ((sh.annualQuota - days) >= 0 ? const Color(0xFF5C8D73) : const Color(0xFFD96B52))
                                : p.muted,
                            fontFeatures: kTabularNums,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      _formatDuration(hours),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink, fontFeatures: kTabularNums),
                    ),
                  ),
                  SizedBox(
                    width: 46,
                    child: Checkbox(
                      value: included,
                      visualDensity: VisualDensity.compact,
                      activeColor: const Color(0xFF5C8D73),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _excludedGlobalCodes.remove(sh.code);
                          } else {
                            _excludedGlobalCodes.add(sh.code);
                          }
                        });
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
          Divider(color: p.gridLine, height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (totalHolidays > 0)
                      Text(
                        'Festivos trabajados: $workedHolidays/$totalHolidays',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFFD96B52), fontFeatures: kTabularNums),
                      ),
                    if (totalExtraHours > 0)
                      Text(
                        'Horas extra: ${_fmtExtraShort(totalExtraHours)}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF5C8D73), fontFeatures: kTabularNums),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Global: $globalShifts Turnos',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: p.ink, fontFeatures: kTabularNums),
                  ),
                  Text(
                    totalExtraHours > 0
                        ? '${_formatDuration(globalHours)} (+${_formatDuration(totalExtraHours)})'
                        : _formatDuration(globalHours),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, color: p.muted, fontFeatures: kTabularNums),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // PESTAÑA 4: AJUSTES
  // ============================================================================
  Widget _buildSettingsView(AppStrings s, ShiftoPalette p) {
    final hasPartner = _partnerMode && _partnerEntries.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.tabSettings, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.ink)),
        const SizedBox(height: 14),
        if (!widget.isPro)
          ListenableBuilder(
            listenable: BillingService.instance,
            builder: (context, _) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5A93B), width: 1.4),
              ),
              child: ListTile(
                leading: const Icon(Icons.workspace_premium, color: Color(0xFFE5A93B)),
                title: Text(
                  'Shifto Pro · ${BillingService.instance.priceLabel}',
                  style: TextStyle(fontWeight: FontWeight.w900, color: p.ink),
                ),
                subtitle: Text(
                  s.proOnlyMsg,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
                trailing: const Icon(Icons.chevron_right, color: Color(0xFFE5A93B)),
                onTap: _openProPaywall,
              ),
            ),
          ),
        _actionCard(
          icon: Icons.palette_outlined,
          title: s.settingsShiftsTitle,
          subtitle: 'Personaliza siglas, colores, horarios y despertador (${_shifts.length} activos)',
          p: p,
          onTap: _openShiftManager,
        ),
        _actionCard(
          icon: Icons.repeat,
          title: s.settingsPatternsTitle,
          subtitle: 'Rellena meses enteros en un toque con tu secuencia de turnos',
          p: p,
          onTap: _openPatternGenerator,
        ),
        _actionCard(
          icon: Icons.image_outlined,
          title: s.settingsSharePngTitle,
          subtitle: 'Genera una tarjeta limpia de tu cuadrante sin notas privadas',
          p: p,
          onTap: _openShareMonthSheet,
        ),
        _actionCard(
          icon: Icons.upload_file_outlined,
          title: s.settingsExportIcsTitle,
          subtitle: s.settingsExportIcsSub,
          p: p,
          showProTag: true,
          onTap: _exportYearIcs,
        ),
        _actionCard(
          icon: Icons.download_outlined,
          title: s.settingsImportTitle,
          subtitle: 'Trae tus turnos desde el calendario del móvil o archivo .ics · Incluye guía',
          p: p,
          onTap: _openCalendarImporter,
        ),
        _actionCard(
          icon: Icons.people_outline,
          title: s.settingsPartnerTitle,
          subtitle: hasPartner ? 'Activo con $_partnerName · Incluye guía' : 'Enviar gratis · Cargar pareja en Versión Pro · Incluye guía',
          p: p,
          showProTag: true,
          onTap: _openPartnerSync,
        ),
        if (hasPartner)
          _actionCard(
            icon: Icons.event_available_outlined,
            title: s.settingsSharedFreeTitle,
            subtitle: 'Busca fines de semana y días libres en común con $_partnerName',
            p: p,
            onTap: _openSharedFreeDaysSheet,
          ),
        _actionCard(
          icon: Icons.backup_outlined,
          title: s.settingsBackupTitle,
          subtitle: 'Exporta o restaura tus turnos, festivos, cambios y notas (.shiftobck)',
          p: p,
          onTap: _openBackupSheet,
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.gridLine),
          ),
          child: Column(
            children: [
              SwitchListTile(
                title: Text(s.darkMode, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
                value: widget.isDark,
                onChanged: widget.onToggleDark,
              ),
              Divider(height: 1, color: p.gridLine),
              SwitchListTile(
                title: Text(s.weekNumbersTitle, style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
                subtitle: Text(s.weekNumbersSub, style: TextStyle(fontSize: 12, color: p.muted)),
                value: widget.showWeekNumbers,
                onChanged: widget.onToggleWeekNumbers,
              ),
            ],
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
          onTap: kDevToggle
              ? () {
                  _versionTaps++;
                  if (_versionTaps >= 7) {
                    _versionTaps = 0;
                    widget.onToggleProTest();
                    HapticFeedback.heavyImpact();
                  }
                }
              : null,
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
                  widget.trialDaysLeft != null
                      ? 'Prueba Pro activa · Quedan ${widget.trialDaysLeft} días'
                      : (widget.trialExpired
                          ? 'Prueba Pro finalizada · Versión Gratuita'
                          : (widget.isPro ? s.proActiveLabel : s.freeActiveLabel)),
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.trialDaysLeft != null
                      ? 'Shifto v1.0.0 · Pro hasta $kProUntil (luego pasa a Gratis sin perder datos)'
                      : (widget.trialExpired
                          ? 'Shifto v1.0.0 · Tus turnos y notas siguen intactos en local'
                          : (kDevToggle
                              ? 'Shifto v1.0.0 · 100% Local & Offline (toca 7 veces para alternar)'
                              : 'Shifto v1.0.0 · 100% Local & Offline')),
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
    if (sample.isNeon) {
      final c1 = sample.shiftColor(const Color(0xFFE5A93B), isDark: widget.isDark);
      final c2 = sample.shiftColor(const Color(0xFF4A6FA5), isDark: widget.isDark);
      return Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: sample.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c1, width: 1.4),
          boxShadow: [BoxShadow(color: c1.withAlpha(widget.isDark ? 120 : 65), blurRadius: 6)],
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: c1.withAlpha(widget.isDark ? 45 : 30),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c1, width: 1.3),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: c2.withAlpha(widget.isDark ? 45 : 30),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c2, width: 1.3),
                ),
              ),
            ),
          ],
        ),
      );
    }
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

// ============================================================================
// PANEL DESLIZABLE DEL DÍA (TURNO + FESTIVO + EXTRAS + CAMBIO ⇄ + NOTAS)
// ============================================================================
class _DayDetailSheet extends StatefulWidget {
  final DateTime day;
  final ShiftTypeList shifts;
  final DayEntry initialEntry;
  final DayNoteList initialNotes;
  final List<String> recentCoworkers;
  final bool partnerMode;
  final String partnerName;
  final PartnerDayEntry? partnerEntry;
  final ShiftoPalette palette;
  final AppStrings strings;
  final Future<void> Function(DayEntry entry) onUpdateEntry;
  final Future<DayNote?> Function(String text) onAddNote;
  final Future<void> Function(DayNote note) onToggleNote;
  final Future<void> Function(DayNote note) onDeleteNote;
  final Future<void> Function() onCreateAlarm;

  const _DayDetailSheet({
    required this.day,
    required this.shifts,
    required this.initialEntry,
    required this.initialNotes,
    required this.recentCoworkers,
    required this.partnerMode,
    required this.partnerName,
    required this.partnerEntry,
    required this.palette,
    required this.strings,
    required this.onUpdateEntry,
    required this.onAddNote,
    required this.onToggleNote,
    required this.onDeleteNote,
    required this.onCreateAlarm,
  });

  @override
  State<_DayDetailSheet> createState() => _DayDetailSheetState();
}

class _DayDetailSheetState extends State<_DayDetailSheet> {
  late DayEntry _entry;
  late DayNoteList _notes;
  final TextEditingController _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _entry = widget.initialEntry;
    _notes = List<DayNote>.from(widget.initialNotes);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  ShiftType? get _activeShift {
    if (_entry.shiftCode == null) return null;
    for (final s in widget.shifts) {
      if (s.code == _entry.shiftCode) return s;
    }
    return null;
  }

  Future<void> _applyEntry(DayEntry next) async {
    setState(() => _entry = next);
    await widget.onUpdateEntry(next);
  }

  Future<void> _submitNote() async {
    final txt = _ctrl.text.trim();
    if (txt.isEmpty) return;
    final created = await widget.onAddNote(txt);
    if (created != null && mounted) {
      _ctrl.clear();
      setState(() => _notes.add(created));
    }
  }

  Future<void> _handleToggle(DayNote note) async {
    await widget.onToggleNote(note);
    if (!mounted) return;
    setState(() {
      final idx = _notes.indexWhere((n) => n.id == note.id);
      if (idx != -1) {
        _notes[idx] = DayNote(id: note.id, dateKey: note.dateKey, text: note.text, isDone: !note.isDone);
        _notes.sort((a, b) => (a.isDone == b.isDone) ? a.id.compareTo(b.id) : (a.isDone ? 1 : -1));
      }
    });
  }

  Future<void> _handleDelete(DayNote note) async {
    await widget.onDeleteNote(note);
    if (!mounted) return;
    setState(() => _notes.removeWhere((n) => n.id == note.id));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final s = widget.strings;
    final locale = Localizations.localeOf(context).languageCode;
    final dateTitle = DateFormat.yMMMMEEEEd(locale).format(widget.day);
    final prettyDate = dateTitle.isNotEmpty ? dateTitle[0].toUpperCase() + dateTitle.substring(1) : dateTitle;
    final shift = _activeShift;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final swapLabel = _entry.swapDir == 0
        ? 'Cambio ⇄'
        : '⇄ ${_entry.swapPerson} (${_entry.swapDir > 0 ? "+1" : "-1"})';

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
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
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 36,
                    decoration: BoxDecoration(
                      color: shift != null ? p.shiftColor(Color(shift.colorValue), isDark: Theme.of(context).brightness == Brightness.dark) : p.gridLine,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prettyDate, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.ink)),
                        Text(
                          shift != null
                              ? (shift.schedule.isNotEmpty ? '${shift.name} · ${shift.schedule}' : shift.name)
                              : s.freeDay,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted, fontFeatures: kTabularNums),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onCreateAlarm,
                    icon: Icon(Icons.alarm_add, size: 17, color: p.ink),
                    label: Text(
                      shift?.alarmLabel ?? 'Alarma',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink, fontFeatures: kTabularNums),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: p.surface,
                      side: BorderSide(color: p.gridLine),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      minimumSize: Size.zero,
                    ),
                  ),
                ],
              ),
              if (widget.partnerMode) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF5C8D73).withAlpha(26),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${widget.partnerName}: ${widget.partnerEntry != null ? "${widget.partnerEntry!.label} (${widget.partnerEntry!.shiftCode})" : s.freeDay}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF5C8D73)),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text('Turno rápido', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted, letterSpacing: 0.4)),
              const SizedBox(height: 6),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...widget.shifts.map((sh) {
                      final active = _entry.shiftCode == sh.code;
                      final col = p.shiftColor(Color(sh.colorValue), isDark: Theme.of(context).brightness == Brightness.dark);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${sh.code} · ${sh.name}'),
                          selected: active,
                          selectedColor: col,
                          visualDensity: VisualDensity.compact,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active ? ShiftoPalette.contrastText(col) : p.ink,
                          ),
                          onSelected: (_) => _applyEntry(_entry.copyWith(shiftCode: sh.code)),
                        ),
                      );
                    }),
                    ChoiceChip(
                      label: Text(s.freeDay),
                      selected: _entry.shiftCode == null,
                      visualDensity: VisualDensity.compact,
                      labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink),
                      onSelected: (_) => _applyEntry(_entry.copyWith(clearShift: true)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('Nómina y cambios', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted, letterSpacing: 0.4)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: const Text('Festivo'),
                    selected: _entry.isHoliday,
                    selectedColor: const Color(0xFFD96B52).withAlpha(55),
                    checkmarkColor: const Color(0xFFD96B52),
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _entry.isHoliday ? const Color(0xFFD96B52) : p.ink,
                    ),
                    onSelected: (v) => _applyEntry(_entry.copyWith(isHoliday: v)),
                  ),
                  ActionChip(
                    avatar: Icon(Icons.more_time, size: 15, color: _entry.extraHours > 0 ? const Color(0xFF5C8D73) : p.ink),
                    label: Text(
                      _entry.extraHours > 0 ? '${_fmtExtraShort(_entry.extraHours)} extra' : 'Horas extra',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _entry.extraHours > 0 ? const Color(0xFF5C8D73) : p.ink,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      final h = await showExtraHoursDialog(
                        context: context,
                        palette: p,
                        initialHours: _entry.extraHours,
                      );
                      if (h != null) await _applyEntry(_entry.copyWith(extraHours: h));
                    },
                  ),
                  ActionChip(
                    label: Text(
                      swapLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _entry.swapDir > 0
                            ? const Color(0xFF5C8D73)
                            : (_entry.swapDir < 0 ? const Color(0xFFD96B52) : p.ink),
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      final res = await showSwapEditorDialog(
                        context: context,
                        palette: p,
                        initialPerson: _entry.swapPerson,
                        initialDir: _entry.swapDir,
                        recentCoworkers: widget.recentCoworkers,
                      );
                      if (res != null) {
                        await _applyEntry(_entry.copyWith(swapPerson: res.person, swapDir: res.dir));
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Notas del día (${_notes.length})',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.muted, letterSpacing: 0.4),
              ),
              const SizedBox(height: 6),
              if (_notes.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Sin notas para este día.', style: TextStyle(fontSize: 12, color: p.muted)),
                )
              else
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.gridLine),
                  ),
                  child: Column(
                    children: _notes.map((n) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => _handleToggle(n),
                              child: Icon(
                                n.isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                                size: 20,
                                color: n.isDone ? const Color(0xFF5C8D73) : p.muted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _handleToggle(n),
                                child: Text(
                                  n.text,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: n.isDone ? p.muted : p.ink,
                                    decoration: n.isDone ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => _handleDelete(n),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(Icons.close, size: 16, color: p.muted),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLength: DbHelper.maxNoteLength,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitNote(),
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                      style: TextStyle(fontSize: 13.5, color: p.ink),
                      decoration: InputDecoration(
                        hintText: 'Añadir nota o recordatorio...',
                        hintStyle: TextStyle(color: p.muted, fontSize: 13),
                        filled: true,
                        fillColor: p.surface,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: p.gridLine),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submitNote,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.ink,
                      foregroundColor: p.surface,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      minimumSize: Size.zero,
                    ),
                    child: const Icon(Icons.add, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
