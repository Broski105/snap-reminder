import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/memo.dart';
import '../services/parser.dart';
import '../services/platform_bridge.dart';
import '../state/app_state.dart';
import 'theme.dart';
import 'widgets/goofy.dart';

/// Opens the memo editor. Returns true when a memo was saved.
Future<bool?> showComposeSheet(BuildContext context,
    {Uint8List? photo, bool startVoice = false, Memo? editing}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.ground,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (_) => ComposeSheet(photo: photo, startVoice: startVoice, editing: editing),
  );
}

class ComposeSheet extends StatefulWidget {
  final Uint8List? photo;
  final bool startVoice;
  final Memo? editing;

  const ComposeSheet({super.key, this.photo, this.startVoice = false, this.editing});

  @override
  State<ComposeSheet> createState() => _ComposeSheetState();
}

class _RepeatChoice {
  final String key;
  final Repeat repeat;
  const _RepeatChoice(this.key, this.repeat);
}

class _ComposeSheetState extends State<ComposeSheet> {
  final _text = TextEditingController();
  final _speech = SpeechToText();
  bool _listening = false;
  bool _manualDate = false;
  String? _error;

  late String _id;
  late DateTime _due;
  Set<int> _remind = {0};
  Repeat _repeat = Repeat.none;
  bool _urgent = false;
  Uint8List? _photo;
  String _parsedTitle = '';
  DateTime? _createdAt;

  static const _repeatChoices = [
    _RepeatChoice('rNone', Repeat.none),
    _RepeatChoice('rMinutes', Repeat(RepeatKind.minutes, every: 15)),
    _RepeatChoice('rMinutes', Repeat(RepeatKind.minutes, every: 30)),
    _RepeatChoice('rHours', Repeat(RepeatKind.hours, every: 1)),
    _RepeatChoice('rHours', Repeat(RepeatKind.hours, every: 2)),
    _RepeatChoice('rDaily', Repeat(RepeatKind.daily)),
    _RepeatChoice('rWeekly', Repeat(RepeatKind.weekly)),
    _RepeatChoice('rMonthly', Repeat(RepeatKind.monthly)),
  ];

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _load(widget.editing, app);
    _photo ??= widget.photo;
    if (widget.startVoice) WidgetsBinding.instance.addPostFrameCallback((_) => _toggleVoice());
  }

  void _load(Memo? m, AppState app) {
    if (m != null) {
      _id = m.id;
      _text.text = m.title;
      _parsedTitle = m.title;
      _due = m.due;
      _remind = m.remindBefore.toSet();
      _repeat = m.repeat;
      _urgent = m.urgentFlag;
      _photo = m.photo;
      _createdAt = m.createdAt;
      _manualDate = true;
    } else {
      _id = app.newId();
      final now = DateTime.now();
      _due = DateTime(now.year, now.month, now.day, now.hour + 1);
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _text.dispose();
    super.dispose();
  }

  void _onText(String v) {
    final p = Parser.parse(v, DateTime.now());
    setState(() {
      _parsedTitle = p.title;
      if (!_manualDate && p.due != null) _due = p.due!;
      if (!p.repeat.isNone) _repeat = p.repeat;
      _error = null;
    });
  }

  Future<void> _toggleVoice() async {
    final app = context.read<AppState>();
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final ok = await _speech.initialize(
      onStatus: (st) {
        if (st == 'done' || st == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!ok) {
      setState(() => _error = app.s.t('voiceUnavailable'));
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      localeId: app.voiceLang == 'fr' ? 'fr_FR' : 'en_US',
      listenOptions: SpeechListenOptions(partialResults: true, listenMode: ListenMode.dictation),
      onResult: (SpeechRecognitionResult r) {
        _text.text = r.recognizedWords;
        _text.selection = TextSelection.collapsed(offset: _text.text.length);
        _onText(r.recognizedWords);
      },
    );
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (d != null) {
      setState(() {
        _manualDate = true;
        _due = DateTime(d.year, d.month, d.day, _due.hour, _due.minute);
      });
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_due));
    if (t != null) {
      setState(() {
        _manualDate = true;
        _due = DateTime(_due.year, _due.month, _due.day, t.hour, t.minute);
      });
    }
  }

  Memo _build() => Memo(
        id: _id,
        title: (_parsedTitle.isNotEmpty ? _parsedTitle : _text.text).trim(),
        due: DateTime(_due.year, _due.month, _due.day, _due.hour, _due.minute),
        remindBefore: (_remind.isEmpty ? {0} : _remind).toList()..sort(),
        repeat: _repeat,
        urgentFlag: _urgent,
        photo: _photo,
        createdAt: _createdAt,
      );

  Future<void> _save() async {
    final app = context.read<AppState>();
    final s = app.s;
    final memo = _build();
    if (memo.title.isEmpty) {
      setState(() => _error = s.t('needTitle'));
      return;
    }
    final dup = app.checkDuplicate(memo);
    if (dup.blockedBy != null) {
      final open = await _showDuplicate(dup.blockedBy!, blocked: true);
      if (open == true && mounted) {
        setState(() => _load(dup.blockedBy, app));
      }
      return;
    }
    if (dup.similarTo != null) {
      final create = await _showDuplicate(dup.similarTo!, blocked: false);
      if (create != false) return;
    }
    await app.save(memo);
    // Only iPhone web users need the Calendar: Android schedules its own
    // notifications, so nothing is ever downloaded there.
    if (PlatformBridge.isWeb && PlatformBridge.isIos && mounted) {
      await _offerCalendar(memo);
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Blocked: returns true to open the existing memo.
  /// Similar: returns false to create anyway.
  Future<bool?> _showDuplicate(Memo existing, {required bool blocked}) {
    final app = context.read<AppState>();
    final s = app.s;
    final date = formatDue(existing.due, app.lang);
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Mascot(size: 64, mood: 1),
            const SizedBox(height: 10),
            Text(s.t(blocked ? 'dupTitle' : 'simTitle'),
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(s.t(blocked ? 'dupBody' : 'simBody', {'title': existing.title, 'date': date}),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.45)),
            const SizedBox(height: 16),
            if (blocked) ...[
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('dupOpen'))),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => Navigator.pop(ctx, null), child: Text(s.t('dupChange'))),
            ] else ...[
              FilledButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('createAnyway'))),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => Navigator.pop(ctx, null), child: Text(s.t('cancel'))),
            ],
          ]),
        ),
      ),
    );
  }

  Future<void> _offerCalendar(Memo memo) async {
    final s = context.read<AppState>().s;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('addCalendar')),
        content: Text(s.t('calendarHint')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () async {
              await PlatformBridge.addToCalendar(memo);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(s.t('addCalendar')),
          ),
        ],
      ),
    );
  }

  String _repeatLabel(_RepeatChoice c, AppState app) =>
      app.s.t(c.key, {'n': '${c.repeat.every}'});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final reminderChoices = {0: s.t('atTime'), 10: s.t('min10'), 30: s.t('min30'), 60: s.t('h1'), 1440: s.t('h24')};
    final currentRepeat = _repeatChoices.firstWhere(
        (c) => c.repeat.kind == _repeat.kind && c.repeat.every == _repeat.every,
        orElse: () => _repeatChoices.first);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
                width: 40, height: 5,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(3))),
          ),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_photo != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(_photo!, width: 64, height: 64, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: TextField(
                controller: _text,
                autofocus: !widget.startVoice && widget.editing == null,
                minLines: 1,
                maxLines: 3,
                onChanged: _onText,
                decoration: InputDecoration(
                  labelText: s.t('whatWhen'),
                  hintText: s.t('composeHint'),
                  errorText: _error,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(children: [
              IconButton.filled(
                tooltip: s.t('listening'),
                style: IconButton.styleFrom(
                    backgroundColor: _listening ? AppColors.accent : AppColors.ink,
                    foregroundColor: _listening ? AppColors.ink : Colors.white,
                    minimumSize: const Size(48, 48)),
                icon: Icon(_listening ? Icons.stop : Icons.mic_none),
                onPressed: _toggleVoice,
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 32), padding: EdgeInsets.zero),
                onPressed: () => app.setVoiceLang(app.voiceLang == 'fr' ? 'en' : 'fr'),
                child: Text(app.voiceLang.toUpperCase(), style: const TextStyle(fontSize: 12)),
              ),
            ]),
          ]),
          if (_listening)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.t('listening'), style: const TextStyle(color: AppColors.muted)),
            ),
          if (_parsedTitle.isNotEmpty && _parsedTitle != _text.text.trim())
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('→ $_parsedTitle',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _pickDate,
                icon: const Icon(Icons.event, size: 18),
                label: Text(formatDay(_due, app.lang)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(formatTime(_due)),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Text(s.t('reminders'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in reminderChoices.entries)
              FilterChip(
                label: Text(e.value),
                selected: _remind.contains(e.key),
                onSelected: (on) => setState(() => on ? _remind.add(e.key) : _remind.remove(e.key)),
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Text(s.t('repeat'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButton<_RepeatChoice>(
                isExpanded: true,
                value: currentRepeat,
                items: [
                  for (final c in _repeatChoices)
                    DropdownMenuItem(value: c, child: Text(_repeatLabel(c, app))),
                ],
                onChanged: (c) => setState(() => _repeat = c?.repeat ?? Repeat.none),
              ),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('urgentToggle')),
            value: _urgent,
            onChanged: (v) => setState(() => _urgent = v),
          ),
          const SizedBox(height: 6),
          FilledButton(onPressed: _save, child: Text(s.t('save'))),
          if (widget.editing != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                await app.delete(widget.editing!);
                if (context.mounted) Navigator.of(context).pop(false);
              },
              child: Text(s.t('delete'), style: const TextStyle(color: Color(0xFFB02A14))),
            ),
          ],
        ]),
      ),
    );
  }
}
