import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

typedef JsonMap = Map<String, dynamic>;
typedef StringMap = Map<String, String>;
typedef DayEntryMap = Map<String, DayEntry>;
typedef DayEntryList = List<DayEntry>;
typedef ShiftTypeList = List<ShiftType>;
typedef ShiftTypeMap = Map<String, ShiftType>;
typedef PartnerEntryMap = Map<String, PartnerDayEntry>;
typedef StringOrNullList = List<String?>;
typedef DayNoteList = List<DayNote>;
typedef DayNoteMap = Map<String, DayNoteList>;
typedef ImportedNoteList = List<ImportedNoteInput>;

class ImportedNoteInput {
  final String dateKey;
  final String text;
  const ImportedNoteInput({required this.dateKey, required this.text});
}

class ShiftType {
  final String code;
  final String name;
  final int colorValue;
  final double hours;
  final String schedule;
  final int sortOrder;
  final int? alarmHour;
  final int? alarmMinute;
  final int annualQuota;

  const ShiftType({
    required this.code,
    required this.name,
    required this.colorValue,
    required this.hours,
    required this.schedule,
    this.sortOrder = 0,
    this.alarmHour,
    this.alarmMinute,
    this.annualQuota = 0,
  });

  String? get alarmLabel {
    if (alarmHour == null || alarmMinute == null) return null;
    return '${alarmHour.toString().padLeft(2, '0')}:${alarmMinute.toString().padLeft(2, '0')}';
  }
}

class DayEntry {
  final String dateKey;
  final String? shiftCode;
  final String note;
  final bool isHoliday;
  final double extraHours;
  final String swapPerson;
  final int swapDir; // 1 = se lo hago yo (me debe 1), -1 = me lo hace (le debo 1), 0 = ninguno

  const DayEntry({
    required this.dateKey,
    this.shiftCode,
    this.note = '',
    this.isHoliday = false,
    this.extraHours = 0,
    this.swapPerson = '',
    this.swapDir = 0,
  });

  bool get isEmptyEntry =>
      shiftCode == null && !isHoliday && extraHours <= 0 && swapDir == 0;

  DayEntry copyWith({
    String? shiftCode,
    bool clearShift = false,
    bool? isHoliday,
    double? extraHours,
    String? swapPerson,
    int? swapDir,
  }) {
    return DayEntry(
      dateKey: dateKey,
      shiftCode: clearShift ? null : (shiftCode ?? this.shiftCode),
      note: note,
      isHoliday: isHoliday ?? this.isHoliday,
      extraHours: extraHours ?? this.extraHours,
      swapPerson: swapPerson ?? this.swapPerson,
      swapDir: swapDir ?? this.swapDir,
    );
  }
}

class DayNote {
  final int id;
  final String dateKey;
  final String text;
  final bool isDone;

  const DayNote({
    required this.id,
    required this.dateKey,
    required this.text,
    this.isDone = false,
  });
}

class PartnerDayEntry {
  final String dateKey;
  final String shiftCode;
  final int colorValue;
  final String label;

  const PartnerDayEntry({
    required this.dateKey,
    required this.shiftCode,
    required this.colorValue,
    required this.label,
  });
}

class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();
  static Database? _db;

  static const ShiftTypeList defaultShifts = [
    ShiftType(code: 'M', name: 'Mañana', colorValue: 0xFFE5A93B, hours: 8, schedule: '06:00 – 14:00', sortOrder: 0, alarmHour: 5, alarmMinute: 0),
    ShiftType(code: 'T', name: 'Tarde', colorValue: 0xFFD96B52, hours: 8, schedule: '14:00 – 22:00', sortOrder: 1, alarmHour: 12, alarmMinute: 30),
    ShiftType(code: 'N', name: 'Noche', colorValue: 0xFF4A6FA5, hours: 8, schedule: '22:00 – 06:00', sortOrder: 2, alarmHour: 20, alarmMinute: 30),
    ShiftType(code: 'V', name: 'Vacaciones', colorValue: 0xFF5C8D73, hours: 0, schedule: '00:00 – 24:00', sortOrder: 3),
  ];

  static final RegExp dateKeyRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp shiftCodeRegex = RegExp(r'^[A-Z0-9]{1,3}$');
  static const int maxNoteLength = 250;

  /// Calcula los 10 festivos nacionales de España para cualquier año (100 % offline).
  static List<String> spainNationalHolidays(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final easterMonth = (h + l - 7 * m + 114) ~/ 31;
    final easterDay = ((h + l - 7 * m + 114) % 31) + 1;
    final goodFriday = DateTime(year, easterMonth, easterDay).subtract(const Duration(days: 2));

    String fmt(int mo, int da) =>
        '${year.toString().padLeft(4, '0')}-${mo.toString().padLeft(2, '0')}-${da.toString().padLeft(2, '0')}';

    return [
      fmt(1, 1),   // Año Nuevo
      fmt(1, 6),   // Reyes
      '${goodFriday.year.toString().padLeft(4, '0')}-${goodFriday.month.toString().padLeft(2, '0')}-${goodFriday.day.toString().padLeft(2, '0')}',
      fmt(5, 1),   // Día del Trabajo
      fmt(8, 15),  // Asunción
      fmt(10, 12), // Fiesta Nacional
      fmt(11, 1),  // Todos los Santos
      fmt(12, 6),  // Constitución
      fmt(12, 8),  // Inmaculada
      fmt(12, 25), // Navidad
    ];
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'shifto_v1.db');
    _db = await openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE day_entries (
            date_key TEXT PRIMARY KEY,
            shift_code TEXT,
            note TEXT NOT NULL DEFAULT '',
            is_holiday INTEGER NOT NULL DEFAULT 0,
            extra_hours REAL NOT NULL DEFAULT 0,
            swap_person TEXT NOT NULL DEFAULT '',
            swap_dir INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await _createV2Tables(db);
        await _upgradeToV3(db);
        await _upgradeToV4(db);
        await _upgradeToV5(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createV2Tables(db);
        if (oldVersion < 3) await _upgradeToV3(db);
        if (oldVersion < 4) await _upgradeToV4(db);
        if (oldVersion < 5) await _upgradeToV5(db);
      },
    );
    return _db!;
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS shift_types (
        code TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        hours REAL NOT NULL DEFAULT 8,
        schedule TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        alarm_hour INTEGER,
        alarm_minute INTEGER,
        annual_quota INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_entries (
        date_key TEXT PRIMARY KEY,
        shift_code TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        label TEXT NOT NULL DEFAULT ''
      )
    ''');
    final existing = await db.query('shift_types', limit: 1);
    if (existing.isEmpty) {
      for (final s in defaultShifts) {
        await db.insert('shift_types', {
          'code': s.code,
          'name': s.name,
          'color_value': s.colorValue,
          'hours': s.hours,
          'schedule': s.schedule,
          'sort_order': s.sortOrder,
          'alarm_hour': s.alarmHour,
          'alarm_minute': s.alarmMinute,
          'annual_quota': s.annualQuota,
        });
      }
    }
  }

  Future<void> _upgradeToV3(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(shift_types)');
    final names = cols.map((c) => c['name'].toString()).toSet();
    if (!names.contains('alarm_hour')) {
      await db.execute('ALTER TABLE shift_types ADD COLUMN alarm_hour INTEGER');
    }
    if (!names.contains('alarm_minute')) {
      await db.execute('ALTER TABLE shift_types ADD COLUMN alarm_minute INTEGER');
    }
    await db.execute("UPDATE shift_types SET alarm_hour = 5, alarm_minute = 0 WHERE code = 'M' AND alarm_hour IS NULL");
    await db.execute("UPDATE shift_types SET alarm_hour = 12, alarm_minute = 30 WHERE code = 'T' AND alarm_hour IS NULL");
    await db.execute("UPDATE shift_types SET alarm_hour = 20, alarm_minute = 30 WHERE code = 'N' AND alarm_hour IS NULL");

    await db.execute('''
      CREATE TABLE IF NOT EXISTS day_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date_key TEXT NOT NULL,
        text TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_day_notes_date ON day_notes(date_key)');

    final oldRows = await db.query('day_entries', where: "note IS NOT NULL AND TRIM(note) != ''");
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final r in oldRows) {
      final dk = r['date_key'] as String;
      final txt = _sanitize((r['note'] as String?) ?? '', maxNoteLength);
      if (txt.isEmpty) continue;
      final already = await db.query('day_notes', where: 'date_key = ? AND text = ?', whereArgs: [dk, txt], limit: 1);
      if (already.isEmpty) {
        await db.insert('day_notes', {'date_key': dk, 'text': txt, 'is_done': 0, 'created_at': nowMs});
      }
      await db.update('day_entries', {'note': ''}, where: 'date_key = ?', whereArgs: [dk]);
    }
  }

  Future<void> _upgradeToV4(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(day_entries)');
    final names = cols.map((c) => c['name'].toString()).toSet();
    if (!names.contains('is_holiday')) {
      await db.execute('ALTER TABLE day_entries ADD COLUMN is_holiday INTEGER NOT NULL DEFAULT 0');
    }
    if (!names.contains('extra_hours')) {
      await db.execute('ALTER TABLE day_entries ADD COLUMN extra_hours REAL NOT NULL DEFAULT 0');
    }
    if (!names.contains('swap_person')) {
      await db.execute("ALTER TABLE day_entries ADD COLUMN swap_person TEXT NOT NULL DEFAULT ''");
    }
    if (!names.contains('swap_dir')) {
      await db.execute('ALTER TABLE day_entries ADD COLUMN swap_dir INTEGER NOT NULL DEFAULT 0');
    }
  }

  String _sanitize(String raw, int maxLen) {
    final cleaned = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '').trim();
    if (cleaned.length > maxLen) return cleaned.substring(0, maxLen);
    return cleaned;
  }

  DayEntry _entryFromRow(Map<String, Object?> row) {
    return DayEntry(
      dateKey: row['date_key'] as String,
      shiftCode: row['shift_code'] as String?,
      isHoliday: ((row['is_holiday'] as int?) ?? 0) == 1,
      extraHours: ((row['extra_hours'] as num?) ?? 0).toDouble(),
      swapPerson: (row['swap_person'] as String?) ?? '',
      swapDir: (row['swap_dir'] as int?) ?? 0,
    );
  }

  // ---- TURNOS PERSONALIZABLES ----
  Future<ShiftTypeList> getShiftTypes() async {
    final db = await database;
    final rows = await db.query('shift_types', orderBy: 'sort_order ASC, code ASC');
    return rows
        .map((r) => ShiftType(
              code: r['code'] as String,
              name: r['name'] as String,
              colorValue: r['color_value'] as int,
              hours: (r['hours'] as num).toDouble(),
              schedule: (r['schedule'] as String?) ?? '',
              sortOrder: (r['sort_order'] as int?) ?? 0,
              alarmHour: r['alarm_hour'] as int?,
              alarmMinute: r['alarm_minute'] as int?,
              annualQuota: (r['annual_quota'] as int?) ?? 0,
            ))
        .toList();
  }

  Future<void> saveShiftType(ShiftType shift, {String? previousCode}) async {
    final code = shift.code.trim().toUpperCase();
    if (!shiftCodeRegex.hasMatch(code)) {
      throw ArgumentError('Sigla inválida (1-3 letras/números)');
    }
    final db = await database;
    await db.transaction((txn) async {
      if (previousCode != null && previousCode != code) {
        await txn.delete('shift_types', where: 'code = ?', whereArgs: [previousCode]);
        await txn.update('day_entries', {'shift_code': code}, where: 'shift_code = ?', whereArgs: [previousCode]);
      }
      await txn.insert(
        'shift_types',
        {
          'code': code,
          'name': _sanitize(shift.name, 24),
          'color_value': shift.colorValue,
          'hours': shift.hours.clamp(0.0, 24.0),
          'schedule': _sanitize(shift.schedule, 24),
          'sort_order': shift.sortOrder,
          'alarm_hour': shift.alarmHour?.clamp(0, 23),
          'alarm_minute': shift.alarmMinute?.clamp(0, 59),
          'annual_quota': shift.annualQuota.clamp(0, 366),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> deleteShiftType(String code) async {
    final db = await database;
    await db.delete('shift_types', where: 'code = ?', whereArgs: [code]);
  }

  // ---- ENTRADAS DEL CALENDARIO (CON FESTIVOS, EXTRAS Y CAMBIOS) ----
  Future<DayEntryMap> getEntriesForYear(int year) async {
    final db = await database;
    final rows = await db.query('day_entries', where: 'date_key LIKE ?', whereArgs: ['$year-%']);
    final result = <String, DayEntry>{};
    for (final row in rows) {
      final entry = _entryFromRow(row);
      if (!entry.isEmptyEntry) result[entry.dateKey] = entry;
    }
    return result;
  }

  Future<DayEntryMap> getEntriesInRange(String startKey, String endKey) async {
    final db = await database;
    final rows = await db.query(
      'day_entries',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
    );
    final result = <String, DayEntry>{};
    for (final row in rows) {
      final entry = _entryFromRow(row);
      if (!entry.isEmptyEntry) result[entry.dateKey] = entry;
    }
    return result;
  }

  Future<DayEntryList> getAllSwaps() async {
    final db = await database;
    final rows = await db.query(
      'day_entries',
      where: "swap_dir != 0 AND TRIM(swap_person) != ''",
      orderBy: 'date_key DESC',
      limit: 300,
    );
    return rows.map(_entryFromRow).toList();
  }

  Future<void> saveDayEntry(DayEntry entry) async {
    if (!dateKeyRegex.hasMatch(entry.dateKey)) throw ArgumentError('Fecha inválida');
    if (entry.shiftCode != null && !shiftCodeRegex.hasMatch(entry.shiftCode!)) {
      throw ArgumentError('Turno inválido');
    }
    final cleanPerson = _sanitize(entry.swapPerson, 30);
    final cleanDir = cleanPerson.isEmpty ? 0 : entry.swapDir.clamp(-1, 1);
    final cleanExtras = entry.extraHours.clamp(0.0, 24.0);
    final normalized = DayEntry(
      dateKey: entry.dateKey,
      shiftCode: entry.shiftCode,
      isHoliday: entry.isHoliday,
      extraHours: cleanExtras,
      swapPerson: cleanDir == 0 ? '' : cleanPerson,
      swapDir: cleanDir,
    );

    final db = await database;
    if (normalized.isEmptyEntry) {
      await db.delete('day_entries', where: 'date_key = ?', whereArgs: [normalized.dateKey]);
      return;
    }
    await db.insert(
      'day_entries',
      {
        'date_key': normalized.dateKey,
        'shift_code': normalized.shiftCode,
        'note': '',
        'is_holiday': normalized.isHoliday ? 1 : 0,
        'extra_hours': normalized.extraHours,
        'swap_person': normalized.swapPerson,
        'swap_dir': normalized.swapDir,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveShiftForDay({required String dateKey, String? shiftCode}) async {
    if (!dateKeyRegex.hasMatch(dateKey)) throw ArgumentError('Fecha inválida');
    if (shiftCode != null && !shiftCodeRegex.hasMatch(shiftCode)) throw ArgumentError('Turno inválido');

    final db = await database;
    final rows = await db.query('day_entries', where: 'date_key = ?', whereArgs: [dateKey], limit: 1);
    final base = rows.isNotEmpty ? _entryFromRow(rows.first) : DayEntry(dateKey: dateKey);
    await saveDayEntry(base.copyWith(shiftCode: shiftCode, clearShift: shiftCode == null));
  }

  Future<void> setHolidaysBatch(List<String> dateKeys, {bool isHoliday = true}) async {
    if (dateKeys.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final dk in dateKeys) {
        if (!dateKeyRegex.hasMatch(dk)) continue;
        final rows = await txn.query('day_entries', where: 'date_key = ?', whereArgs: [dk], limit: 1);
        final base = rows.isNotEmpty ? _entryFromRow(rows.first) : DayEntry(dateKey: dk);
        final next = base.copyWith(isHoliday: isHoliday);
        if (next.isEmptyEntry) {
          await txn.delete('day_entries', where: 'date_key = ?', whereArgs: [dk]);
        } else {
          await txn.insert(
            'day_entries',
            {
              'date_key': next.dateKey,
              'shift_code': next.shiftCode,
              'note': '',
              'is_holiday': next.isHoliday ? 1 : 0,
              'extra_hours': next.extraHours,
              'swap_person': next.swapPerson,
              'swap_dir': next.swapDir,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<void> applyPatternBatch({
    required DateTime startDate,
    required StringOrNullList pattern,
    required int totalDays,
  }) async {
    if (pattern.isEmpty || totalDays <= 0) return;
    final db = await database;
    final endDate = DateTime(startDate.year, startDate.month, startDate.day + totalDays - 1);
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'day_entries',
        where: 'date_key >= ? AND date_key <= ?',
        whereArgs: [fmt(startDate), fmt(endDate)],
      );
      final existing = <String, DayEntry>{
        for (final r in existingRows) r['date_key'] as String: _entryFromRow(r),
      };

      final batch = txn.batch();
      for (int i = 0; i < totalDays; i++) {
        final d = DateTime(startDate.year, startDate.month, startDate.day + i);
        final key = fmt(d);
        final code = pattern[i % pattern.length];
        final prev = existing[key] ?? DayEntry(dateKey: key);
        final next = prev.copyWith(shiftCode: code, clearShift: code == null);
        if (next.isEmptyEntry) {
          batch.delete('day_entries', where: 'date_key = ?', whereArgs: [key]);
        } else {
          batch.insert(
            'day_entries',
            {
              'date_key': next.dateKey,
              'shift_code': next.shiftCode,
              'note': '',
              'is_holiday': next.isHoliday ? 1 : 0,
              'extra_hours': next.extraHours,
              'swap_person': next.swapPerson,
              'swap_dir': next.swapDir,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<int> applyImportedBatch({
    required StringMap shiftsToWrite,
    required ImportedNoteList notesToWrite,
    required bool overwriteExistingShifts,
  }) async {
    final db = await database;
    int importedCount = 0;

    await db.transaction((txn) async {
      final allRows = await txn.query('day_entries');
      final existingMap = <String, DayEntry>{
        for (final r in allRows) r['date_key'] as String: _entryFromRow(r),
      };

      for (final entry in shiftsToWrite.entries) {
        final dk = entry.key;
        final code = entry.value.trim().toUpperCase();
        if (!dateKeyRegex.hasMatch(dk) || !shiftCodeRegex.hasMatch(code)) continue;
        final prev = existingMap[dk];
        if (!overwriteExistingShifts && prev?.shiftCode != null) continue;
        final next = (prev ?? DayEntry(dateKey: dk)).copyWith(shiftCode: code);
        await txn.insert(
          'day_entries',
          {
            'date_key': next.dateKey,
            'shift_code': next.shiftCode,
            'note': '',
            'is_holiday': next.isHoliday ? 1 : 0,
            'extra_hours': next.extraHours,
            'swap_person': next.swapPerson,
            'swap_dir': next.swapDir,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        importedCount++;
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      int idx = 0;
      for (final n in notesToWrite) {
        if (!dateKeyRegex.hasMatch(n.dateKey)) continue;
        final txt = _sanitize(n.text, maxNoteLength);
        if (txt.isEmpty) continue;
        final dup = await txn.query(
          'day_notes',
          columns: ['id'],
          where: 'date_key = ? AND text = ?',
          whereArgs: [n.dateKey, txt],
          limit: 1,
        );
        if (dup.isEmpty) {
          await txn.insert('day_notes', {
            'date_key': n.dateKey,
            'text': txt,
            'is_done': 0,
            'created_at': nowMs + idx,
          });
          importedCount++;
        }
        idx++;
      }
    });
    return importedCount;
  }

  // ---- MÚLTIPLES NOTAS POR DÍA ----
  Future<DayNoteMap> getNotesForYear(int year) async {
    final db = await database;
    final rows = await db.query(
      'day_notes',
      where: 'date_key LIKE ?',
      whereArgs: ['$year-%'],
      orderBy: 'is_done ASC, id ASC',
    );
    final result = <String, DayNoteList>{};
    for (final r in rows) {
      final key = r['date_key'] as String;
      final note = DayNote(
        id: r['id'] as int,
        dateKey: key,
        text: r['text'] as String,
        isDone: ((r['is_done'] as int?) ?? 0) == 1,
      );
      result.putIfAbsent(key, () => <DayNote>[]).add(note);
    }
    return result;
  }

  Future<DayNoteList> getNotesInRange(
    String startKey,
    String endKey, {
    bool descending = false,
  }) async {
    final db = await database;
    final rows = await db.query(
      'day_notes',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
      orderBy: descending ? 'date_key DESC, id DESC' : 'date_key ASC, id ASC',
      limit: 150,
    );
    return rows
        .map((r) => DayNote(
              id: r['id'] as int,
              dateKey: r['date_key'] as String,
              text: r['text'] as String,
              isDone: ((r['is_done'] as int?) ?? 0) == 1,
            ))
        .toList();
  }

  Future<DayNoteList> searchNotes(String query) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return <DayNote>[];
    final db = await database;
    final rows = await db.query(
      'day_notes',
      where: 'LOWER(text) LIKE ?',
      whereArgs: ['%$clean%'],
      orderBy: 'date_key DESC, id DESC',
      limit: 100,
    );
    return rows
        .map((r) => DayNote(
              id: r['id'] as int,
              dateKey: r['date_key'] as String,
              text: r['text'] as String,
              isDone: ((r['is_done'] as int?) ?? 0) == 1,
            ))
        .toList();
  }

  Future<DayNote?> addNote({required String dateKey, required String text}) async {
    if (!dateKeyRegex.hasMatch(dateKey)) throw ArgumentError('Fecha inválida');
    final clean = _sanitize(text, maxNoteLength);
    if (clean.isEmpty) return null;
    final db = await database;
    final id = await db.insert('day_notes', {
      'date_key': dateKey,
      'text': clean,
      'is_done': 0,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    return DayNote(id: id, dateKey: dateKey, text: clean, isDone: false);
  }

  Future<void> toggleNoteDone(int id, bool isDone) async {
    final db = await database;
    await db.update('day_notes', {'is_done': isDone ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteNote(int id) async {
    final db = await database;
    await db.delete('day_notes', where: 'id = ?', whereArgs: [id]);
  }

  // ---- MODO PAREJA ----
  Future<PartnerEntryMap> getPartnerEntriesForYear(int year) async {
    final db = await database;
    final rows = await db.query('partner_entries', where: 'date_key LIKE ?', whereArgs: ['$year-%']);
    final result = <String, PartnerDayEntry>{};
    for (final row in rows) {
      final key = row['date_key'] as String;
      result[key] = PartnerDayEntry(
        dateKey: key,
        shiftCode: row['shift_code'] as String,
        colorValue: row['color_value'] as int,
        label: (row['label'] as String?) ?? '',
      );
    }
    return result;
  }

  Future<PartnerEntryMap> getPartnerEntriesInRange(String startKey, String endKey) async {
    final db = await database;
    final rows = await db.query(
      'partner_entries',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startKey, endKey],
    );
    final result = <String, PartnerDayEntry>{};
    for (final row in rows) {
      final key = row['date_key'] as String;
      result[key] = PartnerDayEntry(
        dateKey: key,
        shiftCode: row['shift_code'] as String,
        colorValue: row['color_value'] as int,
        label: (row['label'] as String?) ?? '',
      );
    }
    return result;
  }

  Future<void> replacePartnerEntries(PartnerEntryMap entries) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('partner_entries');
      final batch = txn.batch();
      for (final e in entries.values) {
        batch.insert(
          'partner_entries',
          {
            'date_key': e.dateKey,
            'shift_code': e.shiftCode,
            'color_value': e.colorValue,
            'label': _sanitize(e.label, 24),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> clearPartnerEntries() async {
    final db = await database;
    await db.delete('partner_entries');
  }

  // ---- COPIA DE SEGURIDAD COMPLETA LOCAL ----
  Future<JsonMap> exportFullBackup() async {
    final db = await database;
    final shifts = await db.query('shift_types', orderBy: 'sort_order ASC');
    final entries = await db.query('day_entries');
    final notes = await db.query('day_notes', orderBy: 'id ASC');
    final outEntries = [];
    for (final r in entries) {
      final e = _entryFromRow(r);
      if (e.isEmptyEntry) continue;
      final item = <String, dynamic>{'d': e.dateKey};
      if (e.shiftCode != null) item['c'] = e.shiftCode;
      if (e.isHoliday) item['h'] = 1;
      if (e.extraHours > 0) item['xh'] = e.extraHours;
      if (e.swapDir != 0 && e.swapPerson.isNotEmpty) {
        item['sp'] = e.swapPerson;
        item['sd'] = e.swapDir;
      }
      outEntries.add(item);
    }
    return {
      'v': 1,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'shifts': shifts,
      'entries': outEntries,
      'notes': notes.map((n) => {'d': n['date_key'], 't': n['text'], 'ok': n['is_done']}).toList(),
    };
  }

  Future<void> restoreFullBackup(JsonMap data) async {
    final db = await database;
    final rawShifts = data['shifts'];
    final rawEntries = data['entries'];
    final rawNotes = data['notes'];

    await db.transaction((txn) async {
      if (rawShifts is List && rawShifts.isNotEmpty) {
        await txn.delete('shift_types');
        int idx = 0;
        for (final s in rawShifts) {
          if (s is! Map) continue;
          final code = (s['code'] ?? '').toString().trim().toUpperCase();
          if (!shiftCodeRegex.hasMatch(code)) continue;
          await txn.insert(
            'shift_types',
            {
              'code': code,
              'name': _sanitize((s['name'] ?? code).toString(), 24),
              'color_value': (s['color_value'] is int ? s['color_value'] as int : 0xFFE5A93B) | 0xFF000000,
              'hours': ((s['hours'] is num ? (s['hours'] as num).toDouble() : 8.0)).clamp(0.0, 24.0),
              'schedule': _sanitize((s['schedule'] ?? '').toString(), 24),
              'sort_order': s['sort_order'] is int ? s['sort_order'] as int : idx,
              'alarm_hour': s['alarm_hour'] is int ? (s['alarm_hour'] as int).clamp(0, 23) : null,
              'alarm_minute': s['alarm_minute'] is int ? (s['alarm_minute'] as int).clamp(0, 59) : null,
              'annual_quota': s['annual_quota'] is int ? (s['annual_quota'] as int).clamp(0, 366) : 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          idx++;
        }
      }

      if (rawEntries is List) {
        await txn.delete('day_entries');
        int count = 0;
        for (final e in rawEntries) {
          if (count >= 4000) break;
          if (e is! Map) continue;
          final dk = (e['d'] ?? '').toString();
          if (!dateKeyRegex.hasMatch(dk)) continue;
          final rawCode = (e['c'] ?? '').toString().trim().toUpperCase();
          final String? code = shiftCodeRegex.hasMatch(rawCode) ? rawCode : null;
          final isHol = e['h'] == 1 || e['h'] == true ? 1 : 0;
          final xh = (e['xh'] is num ? (e['xh'] as num).toDouble() : 0.0).clamp(0.0, 24.0);
          final sp = _sanitize((e['sp'] ?? '').toString(), 30);
          final sd = sp.isEmpty ? 0 : (e['sd'] is int ? (e['sd'] as int).clamp(-1, 1) : 0);
          if (code == null && isHol == 0 && xh <= 0 && sd == 0) continue;
          await txn.insert(
            'day_entries',
            {
              'date_key': dk,
              'shift_code': code,
              'note': '',
              'is_holiday': isHol,
              'extra_hours': xh,
              'swap_person': sd == 0 ? '' : sp,
              'swap_dir': sd,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          count++;
        }
      }

      if (rawNotes is List) {
        await txn.delete('day_notes');
        int count = 0;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        for (final n in rawNotes) {
          if (count >= 5000) break;
          if (n is! Map) continue;
          final dk = (n['d'] ?? '').toString();
          final txt = _sanitize((n['t'] ?? '').toString(), maxNoteLength);
          if (!dateKeyRegex.hasMatch(dk) || txt.isEmpty) continue;
          final ok = n['ok'] == 1 || n['ok'] == true ? 1 : 0;
          await txn.insert('day_notes', {'date_key': dk, 'text': txt, 'is_done': ok, 'created_at': nowMs + count});
          count++;
        }
      }
    });
  }

  Future<void> _upgradeToV5(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(shift_types)');
    final names = cols.map((c) => c['name'].toString()).toSet();
    if (!names.contains('annual_quota')) {
      await db.execute('ALTER TABLE shift_types ADD COLUMN annual_quota INTEGER NOT NULL DEFAULT 0');
    }
  }

  Future<void> clearShiftsInRange({
    required DateTime startDate,
    required int totalDays,
  }) async {
    if (totalDays <= 0) return;
    await applyPatternBatch(startDate: startDate, pattern: const [null], totalDays: totalDays);
  }

  Future<void> restoreShiftSnapshot({
    required DateTime startDate,
    required int totalDays,
    required DayEntryMap snapshot,
  }) async {
    if (totalDays <= 0) return;
    final db = await database;
    final endDate = DateTime(startDate.year, startDate.month, startDate.day + totalDays - 1);
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    await db.transaction((txn) async {
      final currentRows = await txn.query(
        'day_entries',
        where: 'date_key >= ? AND date_key <= ?',
        whereArgs: [fmt(startDate), fmt(endDate)],
      );
      final current = <String, DayEntry>{
        for (final r in currentRows) r['date_key'] as String: _entryFromRow(r),
      };
      final batch = txn.batch();
      for (int i = 0; i < totalDays; i++) {
        final d = DateTime(startDate.year, startDate.month, startDate.day + i);
        final key = fmt(d);
        final prevCode = snapshot[key]?.shiftCode;
        final cur = current[key] ?? DayEntry(dateKey: key);
        final next = cur.copyWith(shiftCode: prevCode, clearShift: prevCode == null);
        if (next.isEmptyEntry) {
          batch.delete('day_entries', where: 'date_key = ?', whereArgs: [key]);
        } else {
          batch.insert(
            'day_entries',
            {
              'date_key': next.dateKey,
              'shift_code': next.shiftCode,
              'note': '',
              'is_holiday': next.isHoliday ? 1 : 0,
              'extra_hours': next.extraHours,
              'swap_person': next.swapPerson,
              'swap_dir': next.swapDir,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await batch.commit(noResult: true);
    });
  }
}
