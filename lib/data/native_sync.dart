import 'dart:convert';
import 'package:flutter/services.dart';
import 'calendar_importer.dart';
import 'db_helper.dart';

typedef DeviceCalendarList = List<DeviceCalendarInfo>;

class DeviceCalendarInfo {
  final int id;
  final String name;
  final String account;
  final int color;

  const DeviceCalendarInfo({
    required this.id,
    required this.name,
    required this.account,
    required this.color,
  });
}

class IncomingFilePayload {
  final String name;
  final String content;

  const IncomingFilePayload({required this.name, required this.content});
}

class NativeSync {
  static const MethodChannel _ch = MethodChannel('app.shifto/native');

  static void listenIncomingFiles(void Function(IncomingFilePayload file) onFile) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingFile' && call.arguments is Map) {
        final m = call.arguments as Map;
        final name = (m['name'] ?? 'archivo.shifto').toString();
        final content = (m['content'] ?? '').toString();
        if (content.isNotEmpty) {
          onFile(IncomingFilePayload(name: name, content: content));
        }
      }
    });
  }

  static Future<IncomingFilePayload?> consumePendingFile() async {
    try {
      final res = await _ch.invokeMethod('consumePendingFile');
      if (res is Map) {
        final name = (res['name'] ?? 'archivo.shifto').toString();
        final content = (res['content'] ?? '').toString();
        if (content.isNotEmpty) {
          return IncomingFilePayload(name: name, content: content);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> push({
    required bool isDark,
    required bool isPro,
    required bool partnerMode,
    required String partnerName,
    required ShiftTypeList shifts,
    required DayEntryMap entries,
    required DayNoteMap notesByDay,
    required PartnerEntryMap partnerEntries,
  }) async {
    final shiftJson = <String, dynamic>{};
    for (final s in shifts) {
      shiftJson[s.code] = {
        'name': s.name,
        'color': s.colorValue,
        'schedule': s.schedule,
      };
    }

    final allKeys = <String>{...entries.keys, ...notesByDay.keys};
    final entryJson = <String, dynamic>{};
    for (final k in allKeys) {
      final code = entries[k]?.shiftCode ?? '';
      final notes = notesByDay[k] ?? const <DayNote>[];
      final summary = notes.map((n) => n.text).join(' · ');
      if (code.isNotEmpty || summary.isNotEmpty) {
        entryJson[k] = {'code': code, 'note': summary};
      }
    }

    final partnerJson = <String, dynamic>{};
    if (partnerMode) {
      for (final pe in partnerEntries.values) {
        partnerJson[pe.dateKey] = {
          'code': pe.shiftCode,
          'color': pe.colorValue,
          'label': pe.label,
        };
      }
    }

    final payload = jsonEncode({
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
      'isDark': isDark,
      'isPro': isPro,
      'partnerMode': partnerMode && partnerEntries.isNotEmpty,
      'partnerName': partnerName,
      'shifts': shiftJson,
      'entries': entryJson,
      'partner': partnerJson,
    });

    try {
      await _ch.invokeMethod('syncData', {'payload': payload});
    } catch (_) {}
  }

  static Future<bool> setAlarm({
    required int hour,
    required int minute,
    required String message,
  }) async {
    try {
      final ok = await _ch.invokeMethod<bool>('setAlarm', {
        'hour': hour,
        'minute': minute,
        'message': message,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<DeviceCalendarList> listDeviceCalendars() async {
    final res = await _ch.invokeMethod('listDeviceCalendars');
    final list = <DeviceCalendarInfo>[];
    if (res is List) {
      for (final item in res) {
        if (item is Map) {
          list.add(DeviceCalendarInfo(
            id: (item['id'] as num?)?.toInt() ?? 0,
            name: (item['name'] ?? 'Calendario').toString(),
            account: (item['account'] ?? '').toString(),
            color: ((item['color'] as num?)?.toInt() ?? 0xFFE5A93B) | 0xFF000000,
          ));
        }
      }
    }
    return list;
  }

  static Future<ImportedEventList> readDeviceCalendarEvents({
    required int calendarId,
    required int year,
  }) async {
    final res = await _ch.invokeMethod('readDeviceCalendarEvents', {
      'calendarId': calendarId,
      'year': year,
    });
    final list = <ImportedCalendarEvent>[];
    if (res is List) {
      for (final item in res) {
        if (item is Map) {
          final dk = (item['dateKey'] ?? '').toString();
          final title = (item['title'] ?? '').toString().trim();
          if (dk.isNotEmpty && title.isNotEmpty) {
            list.add(ImportedCalendarEvent(dateKey: dk, title: title));
          }
        }
      }
    }
    return list;
  }
}
