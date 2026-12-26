import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../data/backup_codec.dart';
import '../data/calendar_importer.dart';
import '../data/db_helper.dart';
import '../data/native_sync.dart';
import '../data/partner_codec.dart';
import '../l10n/app_strings.dart';
import '../theme/shifto_theme.dart';

const List<int> kShiftColorChoices = [
  0xFFE5A93B,
  0xFFD96B52,
  0xFF4A6FA5,
  0xFF5C8D73,
  0xFF8B6BB1,
  0xFFD982A3,
  0xFF3E9299,
  0xFFC94B4B,
  0xFF7B8794,
  0xFF6B8E23,
  0xFFD47B2B,
  0xFF2D3A4A,
];

Widget buildProTag() {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFE5A93B).withAlpha(45),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xFFE5A93B), width: 0.9),
    ),
    child: const Text(
      'VERSIÓN PRO',
      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: Color(0xFFB57B14)),
    ),
  );
}

Widget _guideStep(String numStr, String title, String body, ShiftoPalette p) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFE5A93B),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(numStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF161614))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.ink)),
              const SizedBox(height: 2),
              Text(body, style: TextStyle(fontSize: 12, color: p.muted, height: 1.35)),
            ],
          ),
        ),
      ],
    ),
  );
}

// ============================================================================
// VENTANA EXPLICATIVA: CÓMO IMPORTAR DESDE SHIFTER / GOOGLE CALENDAR / .ICS
// ============================================================================
Future<void> showImportGuideDialog(BuildContext context, ShiftoPalette p) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      title: Row(
        children: [
          const Icon(Icons.help_outline, color: Color(0xFFE5A93B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Cómo importar tus turnos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.ink)),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Puedes traer tu cuadrante desde otra app o desde Google Calendar directamente en tu teléfono, sin cuentas ni servidores.',
              style: TextStyle(fontSize: 12, color: p.muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            _guideStep(
              '1',
              'Si vienes de Shifter u otra app de turnos',
              'Abre tu app anterior y activa su opción de sincronizar con el calendario del móvil / Google Calendar (o exporta un archivo .ics si la app lo permite).',
              p,
            ),
            _guideStep(
              '2',
              'Si ya los tienes en Google o Samsung Calendar',
              'Pulsa «Leer calendario del móvil», concede permiso de solo lectura, elige el calendario y el año que quieres traer.',
              p,
            ),
            _guideStep(
              '3',
              'Si tienes un archivo .ics',
              'Pulsa «Abrir archivo .ics» y selecciona el archivo descargado (válido para Google Calendar web, Apple Calendar, Outlook y otras apps).',
              p,
            ),
            _guideStep(
              '4',
              'Empareja cada nombre en 10 segundos',
              'Shifto agrupará todos los títulos que encuentre. Elige cuáles corresponden a tus turnos (M, T, N...), cuáles guardar como notas y cuáles ignorar.',
              p,
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF5C8D73).withAlpha(30),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Privacidad garantizada: Shifto nunca modifica tu calendario original ni envía nada por internet.',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.ink),
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.surface),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

// ============================================================================
// VENTANA EXPLICATIVA: CÓMO FUNCIONA EL MODO PAREJA
// ============================================================================
Future<void> showPartnerGuideDialog(BuildContext context, ShiftoPalette p) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      title: Row(
        children: [
          const Icon(Icons.people_outline, color: Color(0xFF5C8D73)),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Cómo funciona el Modo Pareja', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.ink)),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'El Modo Pareja muestra el turno de tu pareja en una franja debajo del tuyo en cada día y resalta en verde con estrella los días libres que coincidís.',
              style: TextStyle(fontSize: 12, color: p.muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            _guideStep(
              '1',
              'Persona A · Envía su cuadrante (Gratis)',
              'Entra en «Pareja» → pestaña «Enviar mío», escribe su nombre y elige: enseñar el código QR en pantalla, mandar el archivo .shifto por WhatsApp/Telegram o pulsar «Copiar».',
              p,
            ),
            _guideStep(
              '2',
              'Persona B · Carga el cuadrante (Versión Pro)',
              'Entra en «Pareja» → pestaña «Cargar pareja» y escanea el QR con la cámara, abre el archivo .shifto recibido o pega el código copiado.',
              p,
            ),
            _guideStep(
              '3',
              'Cuando cambien los turnos',
              'Como no usamos servidores ni cuentas, basta con repetir el envío cuando haya un cuadrante nuevo o un cambio importante.',
              p,
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF5C8D73).withAlpha(30),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Tus notas personales nunca se incluyen: solo se comparten las siglas de turno y sus colores.',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.ink),
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.surface),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

// ============================================================================
// 1. GESTIONAR TURNOS PERSONALIZABLES (CON ALARMA POR DEFECTO)
// ============================================================================
class ShiftManagerSheet extends StatefulWidget {
  final ShiftTypeList shifts;
  final ShiftoPalette palette;
  final VoidCallback onChanged;

  const ShiftManagerSheet({
    super.key,
    required this.shifts,
    required this.palette,
    required this.onChanged,
  });

  @override
  State<ShiftManagerSheet> createState() => _ShiftManagerSheetState();
}

class _ShiftManagerSheetState extends State<ShiftManagerSheet> {
  late ShiftTypeList _list;

  @override
  void initState() {
    super.initState();
    _list = List<ShiftType>.from(widget.shifts);
  }

  Future<void> _reload() async {
    final fresh = await DbHelper.instance.getShiftTypes();
    if (!mounted) return;
    setState(() => _list = fresh);
    widget.onChanged();
  }

  Future<void> _openEditor([ShiftType? existing]) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final schedCtrl = TextEditingController(text: existing?.schedule ?? '08:00 – 16:00');
    final hoursCtrl = TextEditingController(text: (existing?.hours ?? 8).toStringAsFixed(0));
    final quotaCtrl = TextEditingController(text: (existing != null && existing.annualQuota > 0) ? existing.annualQuota.toString() : '');
    int chosenColor = existing?.colorValue ?? kShiftColorChoices[0];
    TimeOfDay? alarmTime = (existing?.alarmHour != null && existing?.alarmMinute != null)
        ? TimeOfDay(hour: existing!.alarmHour!, minute: existing.alarmMinute!)
        : null;
    final p = widget.palette;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: p.surface,
          title: Text(existing == null ? 'Nuevo turno' : 'Editar turno ${existing.code}', style: TextStyle(color: p.ink)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 85,
                      child: TextField(
                        controller: codeCtrl,
                        maxLength: 3,
                        textCapitalization: TextCapitalization.characters,
                        style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
                        decoration: InputDecoration(
                          labelText: 'Sigla',
                          hintText: 'G',
                          counterText: '',
                          labelStyle: TextStyle(color: p.muted),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: nameCtrl,
                        maxLength: 24,
                        style: TextStyle(color: p.ink),
                        decoration: InputDecoration(
                          labelText: 'Nombre',
                          hintText: 'Guardia 24h',
                          counterText: '',
                          labelStyle: TextStyle(color: p.muted),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: schedCtrl,
                        style: TextStyle(color: p.ink),
                        decoration: InputDecoration(labelText: 'Horario', labelStyle: TextStyle(color: p.muted)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: hoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: TextStyle(color: p.ink),
                        decoration: InputDecoration(labelText: 'Horas', labelStyle: TextStyle(color: p.muted)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: quotaCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: p.ink),
                  decoration: InputDecoration(
                    labelText: AppStrings.of(context).annualQuotaLabel,
                    hintText: 'Ej. 22',
                    labelStyle: TextStyle(color: p.muted),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Alarma sugerida para este turno', style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: alarmTime ?? const TimeOfDay(hour: 6, minute: 0),
                          );
                          if (picked != null) setLocal(() => alarmTime = picked);
                        },
                        icon: Icon(Icons.alarm, size: 18, color: p.ink),
                        label: Text(
                          alarmTime != null
                              ? '${alarmTime!.hour.toString().padLeft(2, '0')}:${alarmTime!.minute.toString().padLeft(2, '0')}'
                              : 'Sin alarma',
                          style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (alarmTime != null)
                      IconButton(
                        icon: Icon(Icons.close, size: 18, color: p.muted),
                        onPressed: () => setLocal(() => alarmTime = null),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Color', style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kShiftColorChoices.map((c) {
                    final active = chosenColor == c;
                    return GestureDetector(
                      onTap: () => setLocal(() => chosenColor = c),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: active ? Border.all(color: p.ink, width: 3) : null,
                        ),
                        child: active ? Icon(Icons.check, size: 16, color: ShiftoPalette.contrastText(Color(c))) : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                final code = codeCtrl.text.trim().toUpperCase();
                if (!DbHelper.shiftCodeRegex.hasMatch(code)) return;
                final hours = double.tryParse(hoursCtrl.text.replaceAll(',', '.')) ?? 8.0;
                await DbHelper.instance.saveShiftType(
                  ShiftType(
                    code: code,
                    name: nameCtrl.text.trim().isEmpty ? code : nameCtrl.text.trim(),
                    colorValue: chosenColor,
                    hours: hours,
                    schedule: schedCtrl.text.trim(),
                    sortOrder: existing?.sortOrder ?? _list.length,
                    alarmHour: alarmTime?.hour,
                    alarmMinute: alarmTime?.minute,
                    annualQuota: int.tryParse(quotaCtrl.text.trim()) ?? 0,
                  ),
                  previousCode: existing?.code,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                await _reload();
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Mis turnos y alarmas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink)),
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nuevo'),
                style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.surface),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _list.length,
              itemBuilder: (_, i) {
                final sh = _list[i];
                final alarmInfo = sh.alarmLabel != null ? ' · Alarma ${sh.alarmLabel}' : '';
                final quotaInfo = sh.annualQuota > 0 ? ' · ${sh.annualQuota}d/año' : '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.gridLine),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Color(sh.colorValue),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        sh.code,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: ShiftoPalette.contrastText(Color(sh.colorValue)),
                        ),
                      ),
                    ),
                    title: Text(sh.name, style: TextStyle(fontWeight: FontWeight.w700, color: p.ink)),
                    subtitle: Text('${sh.schedule} · ${sh.hours.toStringAsFixed(0)}h$quotaInfo$alarmInfo',
                        style: TextStyle(fontSize: 12, color: p.muted)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.edit_outlined, size: 20, color: p.ink),
                          onPressed: () => _openEditor(sh),
                        ),
                        if (_list.length > 1)
                          IconButton(
                            icon: Icon(Icons.delete_outline, size: 20, color: p.muted),
                            onPressed: () async {
                              await DbHelper.instance.deleteShiftType(sh.code);
                              await _reload();
                            },
                          ),
                      ],
                    ),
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
// 2. GENERADOR DE PATRONES LARGOS
// ============================================================================
class PatternGeneratorSheet extends StatefulWidget {
  final DateTime initialDate;
  final ShiftTypeList shifts;
  final ShiftoPalette palette;
  final VoidCallback onApplied;
  final bool canUndo;
  final Future<void> Function()? onUndo;
  final void Function(DateTime start, int days, DayEntryMap snapshot)? onSnapshotCaptured;

  const PatternGeneratorSheet({
    super.key,
    required this.initialDate,
    required this.shifts,
    required this.palette,
    required this.onApplied,
    this.canUndo = false,
    this.onUndo,
    this.onSnapshotCaptured,
  });

  @override
  State<PatternGeneratorSheet> createState() => _PatternGeneratorSheetState();
}

class _PatternGeneratorSheetState extends State<PatternGeneratorSheet> {
  late DateTime _startDate;
  final StringOrNullList _sequence = [];
  int _durationDays = 90;

  @override
  void initState() {
    super.initState();
    _startDate = widget.initialDate;
  }

  void _loadPreset(StringOrNullList preset) {
    setState(() {
      _sequence
        ..clear()
        ..addAll(preset);
    });
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  String _fmtKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _captureSnapshot() async {
    final end = DateTime(_startDate.year, _startDate.month, _startDate.day + _durationDays - 1);
    final snap = await DbHelper.instance.getEntriesInRange(_fmtKey(_startDate), _fmtKey(end));
    widget.onSnapshotCaptured?.call(_startDate, _durationDays, snap);
  }

  Future<void> _apply() async {
    if (_sequence.isEmpty) return;
    await _captureSnapshot();
    await DbHelper.instance.applyPatternBatch(
      startDate: _startDate,
      pattern: _sequence,
      totalDays: _durationDays,
    );
    HapticFeedback.mediumImpact();
    widget.onApplied();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _clearRange() async {
    final p = widget.palette;
    final st = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(st.clearRangeBtn, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
        content: Text(
          'Se borrarán los turnos durante $_durationDays días desde ${_startDate.day}/${_startDate.month}/${_startDate.year}. Tus notas y festivos se conservan.',
          style: TextStyle(fontSize: 13, color: p.muted),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(st.cancelBtn)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD96B52), foregroundColor: Colors.white),
            child: Text(st.clearRangeBtn),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _captureSnapshot();
    await DbHelper.instance.clearShiftsInRange(startDate: _startDate, totalDays: _durationDays);
    HapticFeedback.mediumImpact();
    widget.onApplied();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final shiftByCode = <String, ShiftType>{};
    for (final s in widget.shifts) {
      shiftByCode[s.code] = s;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Patrones largos / Ciclos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink)),
            const SizedBox(height: 10),
            Text('Plantillas rápidas', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('5M·2L·5T·2L·5N·2L'),
                  onPressed: () => _loadPreset([
                    'M', 'M', 'M', 'M', 'M', null, null,
                    'T', 'T', 'T', 'T', 'T', null, null,
                    'N', 'N', 'N', 'N', 'N', null, null,
                  ]),
                ),
                ActionChip(
                  label: const Text('6×4 (2M·2T·2N·4L)'),
                  onPressed: () => _loadPreset(['M', 'M', 'T', 'T', 'N', 'N', null, null, null, null]),
                ),
                ActionChip(
                  label: const Text('4×2 (4M·2L·4T·2L)'),
                  onPressed: () => _loadPreset(['M', 'M', 'M', 'M', null, null, 'T', 'T', 'T', 'T', null, null]),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Pulsa para construir tu ciclo (${_sequence.length} días):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...widget.shifts.map((sh) => FilledButton.tonal(
                      onPressed: () => setState(() => _sequence.add(sh.code)),
                      style: FilledButton.styleFrom(
                        backgroundColor: Color(sh.colorValue),
                        foregroundColor: ShiftoPalette.contrastText(Color(sh.colorValue)),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Text('+ ${sh.code}'),
                    )),
                OutlinedButton(
                  onPressed: () => setState(() => _sequence.add(null)),
                  child: Text('+ Libre', style: TextStyle(color: p.ink)),
                ),
                if (_sequence.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.backspace_outlined, color: p.muted),
                    onPressed: () => setState(() => _sequence.removeLast()),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.gridLine),
              ),
              child: _sequence.isEmpty
                  ? Text('Tu secuencia aparecerá aquí...', style: TextStyle(color: p.muted, fontSize: 13))
                  : Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: _sequence.map((code) {
                        final sh = code != null ? shiftByCode[code] : null;
                        final bg = sh != null ? Color(sh.colorValue) : p.gridLine;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            code ?? 'L',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: ShiftoPalette.contrastText(bg),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickStartDate,
                    icon: Icon(Icons.calendar_today, size: 16, color: p.ink),
                    label: Text(
                      'Inicio: ${_startDate.day}/${_startDate.month}/${_startDate.year}',
                      style: TextStyle(color: p.ink, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _durationDays,
                  dropdownColor: p.surface,
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
                  items: const [
                    DropdownMenuItem(value: 30, child: Text('1 mes')),
                    DropdownMenuItem(value: 90, child: Text('3 meses')),
                    DropdownMenuItem(value: 180, child: Text('6 meses')),
                    DropdownMenuItem(value: 365, child: Text('1 año (365d)')),
                  ],
                  onChanged: (v) => setState(() => _durationDays = v ?? 90),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _sequence.isEmpty ? null : _apply,
                style: FilledButton.styleFrom(
                  backgroundColor: p.ink,
                  foregroundColor: p.surface,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text('Aplicar patrón ($_durationDays días)'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _clearRange,
                    icon: const Icon(Icons.cleaning_services_outlined, size: 16, color: Color(0xFFD96B52)),
                    label: Text(AppStrings.of(context).clearRangeBtn, style: const TextStyle(fontSize: 12, color: Color(0xFFD96B52))),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFD96B52))),
                  ),
                ),
                if (widget.canUndo && widget.onUndo != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await widget.onUndo!();
                        if (context.mounted) Navigator.pop(context);
                      },
                      icon: Icon(Icons.undo, size: 16, color: p.ink),
                      label: Text(AppStrings.of(context).undoLastPattern, style: TextStyle(fontSize: 12, color: p.ink)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: p.gridLine)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 3. MODO PAREJA (CON GUÍA PASO A PASO Y ETIQUETAS DE VERSIÓN PRO SIN PRECIO)
// ============================================================================
class PartnerSyncSheet extends StatefulWidget {
  final int year;
  final bool isPro;
  final String partnerName;
  final bool partnerEnabled;
  final ShiftTypeList shifts;
  final DayEntryMap entries;
  final ShiftoPalette palette;
  final void Function(String name, PartnerEntryMap imported, bool isDemoPreview) onPartnerLoaded;
  final VoidCallback onClearPartner;

  const PartnerSyncSheet({
    super.key,
    required this.year,
    required this.isPro,
    required this.partnerName,
    required this.partnerEnabled,
    required this.shifts,
    required this.entries,
    required this.palette,
    required this.onPartnerLoaded,
    required this.onClearPartner,
  });

  @override
  State<PartnerSyncSheet> createState() => _PartnerSyncSheetState();
}

class _PartnerSyncSheetState extends State<PartnerSyncSheet> {
  int _tab = 0;
  String? _statusMsg;
  final TextEditingController _myNameCtrl = TextEditingController(text: 'Mi cuadrante');
  late String _encoded;

  @override
  void initState() {
    super.initState();
    _rebuildCode();
  }

  @override
  void dispose() {
    _myNameCtrl.dispose();
    super.dispose();
  }

  void _rebuildCode() {
    _encoded = PartnerCodec.encode(
      ownerName: _myNameCtrl.text,
      year: widget.year,
      shifts: widget.shifts,
      entries: widget.entries,
    );
  }

  Future<void> _shareFile() async {
    _rebuildCode();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/cuadrante_${widget.year}.shifto');
    await file.writeAsString(_encoded);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Cuadrante Shifto ${widget.year}',
      text: 'Te paso mi cuadrante de turnos ${widget.year} para cargarlo en Shifto.',
    );
  }

  Future<void> _importFromRaw(String raw) async {
    try {
      final decoded = PartnerCodec.decode(raw);
      if (widget.isPro) {
        await DbHelper.instance.replacePartnerEntries(decoded.entries);
      }
      widget.onPartnerLoaded(decoded.ownerName, decoded.entries, !widget.isPro);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _statusMsg = 'Error: ${e.toString().replaceFirst("FormatException: ", "")}');
    }
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any);
    if (res == null || res.files.isEmpty) return;
    final file = res.files.first;
    if (file.size > 65536) {
      setState(() => _statusMsg = 'Archivo demasiado grande para ser un cuadrante .shifto');
      return;
    }
    if (file.path == null) return;
    final content = await File(file.path!).readAsString();
    await _importFromRaw(content);
  }

  Future<void> _scanQr() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    if (scanned != null && mounted) {
      await _importFromRaw(scanned);
    }
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text == null || data!.text!.trim().isEmpty) {
      setState(() => _statusMsg = 'El portapapeles está vacío');
      return;
    }
    await _importFromRaw(data.text!);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final qrFits = _encoded.length <= 2200;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Modo Pareja', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink)),
                ),
                TextButton.icon(
                  onPressed: () => showPartnerGuideDialog(context, p),
                  icon: const Icon(Icons.help_outline, size: 17),
                  label: const Text('Cómo funciona', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            Text(
              'Sin servidores ni cuentas: nunca se comparten tus notas privadas, solo turnos y colores.',
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Enviar (Gratis)'), icon: Icon(Icons.qr_code_2, size: 17)),
                ButtonSegment(value: 1, label: Text('Cargar (Pro)'), icon: Icon(Icons.people_outline, size: 17)),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 14),
            if (_tab == 0) ...[
              TextField(
                controller: _myNameCtrl,
                maxLength: 24,
                style: TextStyle(color: p.ink),
                onChanged: (_) => setState(_rebuildCode),
                decoration: InputDecoration(
                  labelText: 'Tu nombre para tu pareja',
                  counterText: '',
                  isDense: true,
                  labelStyle: TextStyle(color: p.muted),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (qrFits)
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.gridLine),
                    ),
                    child: QrImageView(
                      data: _encoded,
                      version: QrVersions.auto,
                      size: 195,
                      backgroundColor: Colors.white,
                    ),
                  ),
                )
              else
                Text(
                  'Año muy denso para QR; usa el botón «Archivo .shifto» para enviarlo por WhatsApp.',
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _shareFile,
                      icon: const Icon(Icons.share, size: 18),
                      label: const Text('Archivo .shifto'),
                      style: FilledButton.styleFrom(backgroundColor: p.ink, foregroundColor: p.surface),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _encoded));
                      setState(() => _statusMsg = 'Código copiado para pegar en WhatsApp');
                    },
                    icon: Icon(Icons.copy, size: 18, color: p.ink),
                    label: Text('Copiar', style: TextStyle(color: p.ink)),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  buildProTag(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isPro
                          ? 'Cargar y guardar pareja está activo.'
                          : 'Puedes probarlo en vista previa de Versión Pro.',
                      style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _scanQr,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Escanear código QR de mi pareja'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.ink,
                    foregroundColor: p.surface,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickFile,
                      icon: Icon(Icons.folder_open, size: 18, color: p.ink),
                      label: Text('Abrir .shifto', style: TextStyle(color: p.ink)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pasteClipboard,
                      icon: Icon(Icons.paste, size: 18, color: p.ink),
                      label: Text('Pegar código', style: TextStyle(color: p.ink)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () {
                    final demo = PartnerCodec.buildDemoEntries(widget.year);
                    widget.onPartnerLoaded('Ejemplo', demo, !widget.isPro);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Probar con cuadrante de ejemplo'),
                ),
              ),
              if (widget.partnerEnabled)
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () async {
                      await DbHelper.instance.clearPartnerEntries();
                      widget.onClearPartner();
                      if (context.mounted) Navigator.pop(context);
                    },
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFFD96B52)),
                    child: Text('Eliminar capa de ${widget.partnerName}'),
                  ),
                ),
            ],
            if (_statusMsg != null) ...[
              const SizedBox(height: 10),
              Text(_statusMsg!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFD96B52))),
            ],
          ],
        ),
      ),
    );
  }
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  bool _handled = false;
  bool _torchOn = false;
  late final MobileScannerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _retryCamera() async {
    try {
      await _controller.stop();
    } catch (_) {}
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Escanear QR Shifto'),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      body: MobileScanner(
        controller: _controller,
        errorBuilder: (context, error) {
          final detail = error.errorDetails?.message ?? error.errorCode.name;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam_off_outlined, color: Color(0xFFE5A93B), size: 48),
                  const SizedBox(height: 12),
                  const Text(
                    'No se pudo abrir la cámara',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _retryCamera,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        },
        onDetect: (BarcodeCapture capture) {
          if (_handled) return;
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.startsWith(PartnerCodec.prefix)) {
              _handled = true;
              Navigator.pop(context, value);
              break;
            }
          }
        },
      ),
    );
  }
}

// ============================================================================
// 4. IMPORTADOR LOCAL DE CALENDARIOS (GOOGLE / SAMSUNG / SHIFTER / .ICS)
// ============================================================================
class CalendarImportSheet extends StatefulWidget {
  final int initialYear;
  final ShiftTypeList shifts;
  final ShiftoPalette palette;
  final void Function(int count) onImported;

  const CalendarImportSheet({
    super.key,
    required this.initialYear,
    required this.shifts,
    required this.palette,
    required this.onImported,
  });

  @override
  State<CalendarImportSheet> createState() => _CalendarImportSheetState();
}

class _CalendarImportSheetState extends State<CalendarImportSheet> {
  late int _year;
  bool _loading = false;
  String? _status;

  // Paso 1B: elegir calendario del móvil
  DeviceCalendarList? _deviceCalendars;

  // Paso 2: emparejar títulos encontrados
  ImportedGroupList? _groups;
  String _sourceLabel = '';
  final StringMap _mapping = {};
  bool _overwriteShifts = false;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
  }

  void _prepareGroups(ImportedEventList events, String label) {
    if (events.isEmpty) {
      setState(() {
        _loading = false;
        _status = 'No se encontraron eventos en $_year para "$label". Prueba cambiando de año o de calendario.';
      });
      return;
    }
    final grouped = CalendarImporter.groupEvents(events);
    _mapping.clear();
    for (final g in grouped) {
      _mapping[g.title] = CalendarImporter.guessAction(g, widget.shifts);
    }
    setState(() {
      _loading = false;
      _status = null;
      _sourceLabel = label;
      _groups = grouped;
    });
  }

  Future<void> _loadDeviceCalendars() async {
    setState(() {
      _loading = true;
      _status = null;
      _groups = null;
    });
    try {
      final cals = await NativeSync.listDeviceCalendars();
      if (!mounted) return;
      if (cals.isEmpty) {
        setState(() {
          _loading = false;
          _status = 'No se encontraron calendarios locales en este móvil.';
        });
      } else {
        setState(() {
          _loading = false;
          _deviceCalendars = cals;
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _status = e.code == 'PERMISSION_DENIED'
            ? 'Necesitas conceder el permiso de lectura de calendario para traer tus turnos.'
            : 'No se pudo leer el calendario del teléfono.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _status = 'Error leyendo los calendarios del móvil.';
      });
    }
  }

  Future<void> _selectDeviceCalendar(DeviceCalendarInfo cal) async {
    setState(() {
      _loading = true;
      _status = null;
    });
    final events = await NativeSync.readDeviceCalendarEvents(calendarId: cal.id, year: _year);
    if (!mounted) return;
    _prepareGroups(events, cal.name);
  }

  Future<void> _pickIcsFile() async {
    setState(() {
      _loading = true;
      _status = null;
      _deviceCalendars = null;
      _groups = null;
    });
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.any);
      if (res == null || res.files.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final file = res.files.first;
      if (file.size > CalendarImporter.maxIcsChars) {
        if (mounted) {
          setState(() {
            _loading = false;
            _status = 'El archivo es demasiado grande (máximo 2 MB).';
          });
        }
        return;
      }
      if (file.path == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final content = await File(file.path!).readAsString();
      final events = CalendarImporter.parseIcs(content, filterYear: _year);
      if (!mounted) return;
      _prepareGroups(events, file.name);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _status = 'Error: ${e.toString().replaceFirst("FormatException: ", "")}';
      });
    }
  }

  Future<void> _confirmImport() async {
    final groups = _groups;
    if (groups == null) return;
    setState(() => _loading = true);

    final shiftsToWrite = <String, String>{};
    final notesToWrite = <ImportedNoteInput>[];

    for (final g in groups) {
      final action = _mapping[g.title] ?? CalendarImporter.actionIgnore;
      if (action == CalendarImporter.actionIgnore) continue;
      if (action == CalendarImporter.actionNote) {
        for (final dk in g.dateKeys) {
          notesToWrite.add(ImportedNoteInput(dateKey: dk, text: g.title));
        }
      } else {
        for (final dk in g.dateKeys) {
          shiftsToWrite[dk] = action;
        }
      }
    }

    final total = await DbHelper.instance.applyImportedBatch(
      shiftsToWrite: shiftsToWrite,
      notesToWrite: notesToWrite,
      overwriteExistingShifts: _overwriteShifts,
    );
    HapticFeedback.mediumImpact();
    widget.onImported(total);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Importar calendario', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink)),
              ),
              TextButton.icon(
                onPressed: () => showImportGuideDialog(context, p),
                icon: const Icon(Icons.help_outline, size: 17),
                label: const Text('Cómo hacerlo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          Text(
            'Trae turnos y citas desde Google Calendar, Samsung Calendar, Shifter o un archivo .ics (100 % local).',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 12),

          // Selector de año (visible antes del mapeo)
          if (_groups == null) ...[
            Row(
              children: [
                Text('Año a importar:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink)),
                const SizedBox(width: 10),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _year--),
                  icon: Icon(Icons.chevron_left, color: p.ink),
                ),
                Text('$_year', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: p.ink)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _year++),
                  icon: Icon(Icons.chevron_right, color: p.ink),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loading ? null : _loadDeviceCalendars,
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Leer calendario del móvil (Google / Samsung)'),
                style: FilledButton.styleFrom(
                  backgroundColor: p.ink,
                  foregroundColor: p.surface,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _pickIcsFile,
                icon: Icon(Icons.file_open_outlined, color: p.ink),
                label: Text('Abrir archivo de calendario (.ics)', style: TextStyle(color: p.ink)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: BorderSide(color: p.gridLine),
                ),
              ),
            ),
          ],

          if (_loading) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],

          if (_status != null) ...[
            const SizedBox(height: 10),
            Text(_status!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFD96B52))),
          ],

          // Lista de calendarios encontrados en el móvil
          if (!_loading && _deviceCalendars != null && _groups == null) ...[
            const SizedBox(height: 12),
            Text('Elige qué calendario leer ($_year):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.muted)),
            const SizedBox(height: 6),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _deviceCalendars!.length,
                itemBuilder: (_, i) {
                  final cal = _deviceCalendars![i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.gridLine),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(radius: 8, backgroundColor: Color(cal.color)),
                      title: Text(cal.name, style: TextStyle(fontWeight: FontWeight.w700, color: p.ink, fontSize: 13)),
                      subtitle: cal.account.isNotEmpty
                          ? Text(cal.account, style: TextStyle(fontSize: 11, color: p.muted))
                          : null,
                      trailing: Icon(Icons.chevron_right, color: p.muted, size: 18),
                      onTap: () => _selectDeviceCalendar(cal),
                    ),
                  );
                },
              ),
            ),
          ],

          // Pantalla de emparejamiento (Paso 2)
          if (!_loading && _groups != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Origen: $_sourceLabel ($_year)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.ink),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _groups = null),
                  child: const Text('Cambiar'),
                ),
              ],
            ),
            Text(
              'Elige qué es cada evento encontrado (${_groups!.length} grupos):',
              style: TextStyle(fontSize: 12, color: p.muted),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _groups!.length,
                itemBuilder: (_, i) {
                  final g = _groups![i];
                  final selected = _mapping[g.title] ?? CalendarImporter.actionIgnore;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.gridLine),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink),
                              ),
                              Text('${g.dateKeys.length} días', style: TextStyle(fontSize: 11, color: p.muted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          value: selected,
                          dropdownColor: p.surface,
                          underline: const SizedBox.shrink(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink),
                          items: [
                            ...widget.shifts.map((sh) => DropdownMenuItem(
                                  value: sh.code,
                                  child: Text('Turno ${sh.code} (${sh.name})'),
                                )),
                            const DropdownMenuItem(value: CalendarImporter.actionNote, child: Text('Guardar como nota')),
                            const DropdownMenuItem(value: CalendarImporter.actionIgnore, child: Text('Ignorar')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _mapping[g.title] = v);
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _overwriteShifts,
              onChanged: (v) => setState(() => _overwriteShifts = v ?? false),
              title: Text(
                'Sobrescribir turnos ya pintados en Shifto',
                style: TextStyle(fontSize: 12, color: p.ink, fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _confirmImport,
                style: FilledButton.styleFrom(
                  backgroundColor: p.ink,
                  foregroundColor: p.surface,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text('Importar selección a Shifto'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// 5. COPIA DE SEGURIDAD LOCAL COMPLETA (TURNOS + TODAS LAS NOTAS)
// ============================================================================
class BackupSheet extends StatefulWidget {
  final ShiftoPalette palette;
  final VoidCallback onRestored;

  const BackupSheet({
    super.key,
    required this.palette,
    required this.onRestored,
  });

  @override
  State<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<BackupSheet> {
  String? _status;

  Future<void> _exportBackup() async {
    try {
      final raw = await DbHelper.instance.exportFullBackup();
      final encoded = BackupCodec.encode(raw);
      final now = DateTime.now();
      final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/shifto_$stamp.shiftobck');
      await file.writeAsString(encoded);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'Copia de seguridad Shifto ($stamp)',
        text: 'Copia local completa de mis turnos y notas en Shifto.',
      );
      if (mounted) setState(() => _status = 'Copia lista para guardar en Drive, WhatsApp o tu móvil.');
    } catch (e) {
      if (mounted) setState(() => _status = 'No se pudo exportar: $e');
    }
  }

  Future<void> _importBackup() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.any);
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.size > 600000) {
        setState(() => _status = 'Archivo demasiado grande para ser una copia de Shifto.');
        return;
      }
      if (file.path == null) return;
      final content = await File(file.path!).readAsString();
      final decoded = BackupCodec.decode(content);
      final nEntries = (decoded['entries'] is List) ? (decoded['entries'] as List).length : 0;
      final nNotes = (decoded['notes'] is List) ? (decoded['notes'] as List).length : 0;
      if (!mounted) return;
      final p = widget.palette;
      final st = AppStrings.of(context);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          title: Text(st.confirmRestoreTitle, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800)),
          content: Text(
            'Se sustituirán tus datos actuales por los de esta copia ($nEntries días registrados y $nNotes notas).',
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
      widget.onRestored();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _status = 'Error: ${e.toString().replaceFirst("FormatException: ", "")}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Copia de seguridad local', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink)),
          const SizedBox(height: 6),
          Text(
            'Guarda tus turnos personalizados, todo tu calendario y todas tus notas en un archivo .shiftobck verificado.',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _exportBackup,
              icon: const Icon(Icons.save_alt),
              label: const Text('Exportar copia completa (.shiftobck)'),
              style: FilledButton.styleFrom(
                backgroundColor: p.ink,
                foregroundColor: p.surface,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _importBackup,
              icon: Icon(Icons.restore, color: p.ink),
              label: Text('Restaurar desde archivo .shiftobck', style: TextStyle(color: p.ink)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                side: BorderSide(color: p.gridLine),
              ),
            ),
          ),
          if (_status != null) ...[
            const SizedBox(height: 12),
            Text(_status!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFD96B52))),
          ],
        ],
      ),
    );
  }
}
