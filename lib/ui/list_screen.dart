import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/memo.dart';
import '../state/app_state.dart';
import 'compose_sheet.dart';
import 'theme.dart';
import 'widgets/goofy.dart';

class ListScreen extends StatelessWidget {
  const ListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final urgent = app.urgent;
    final later = app.later;
    final finished = app.finished;

    Widget header(String text, Color color) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        );

    return Scaffold(
      appBar: AppBar(title: Text(s.t('memos')), backgroundColor: AppColors.ground),
      body: RefreshIndicator(
        onRefresh: app.syncNow,
        child: (urgent.isEmpty && later.isEmpty && finished.isEmpty)
            ? ListView(padding: const EdgeInsets.all(32), children: [
                const SizedBox(height: 40),
                const Center(child: Mascot(size: 96)),
                const SizedBox(height: 16),
                Text(s.t('emptyList'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              ])
            : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
                if (urgent.isNotEmpty) ...[
                  header(s.t('urgent'), const Color(0xFFB02A14)),
                  for (final m in urgent) _MemoTile(memo: m, urgent: true),
                ],
                if (later.isNotEmpty) ...[
                  header(s.t('later'), AppColors.muted),
                  for (final m in later) _MemoTile(memo: m),
                ],
                if (finished.isNotEmpty) ...[
                  header(s.t('finished'), AppColors.muted),
                  for (final m in finished) _MemoTile(memo: m, faded: true),
                ],
              ]),
      ),
    );
  }
}

class _MemoTile extends StatelessWidget {
  final Memo memo;
  final bool urgent;
  final bool faded;

  const _MemoTile({required this.memo, this.urgent = false, this.faded = false});

  String _subtitle(AppState app) {
    final s = app.s;
    final parts = <String>[formatDue(memo.due, app.lang)];
    switch (memo.repeat.kind) {
      case RepeatKind.none:
        break;
      case RepeatKind.minutes:
        parts.add(s.t('rMinutes', {'n': '${memo.repeat.every}'}));
      case RepeatKind.hours:
        parts.add(s.t('rHours', {'n': '${memo.repeat.every}'}));
      case RepeatKind.daily:
        parts.add(s.t('rDaily'));
      case RepeatKind.weekly:
        parts.add(s.t('rWeekly'));
      case RepeatKind.monthly:
        parts.add(s.t('rMonthly'));
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final s = app.s;
    final bg = urgent ? AppColors.urgentBg : Colors.white;
    final fg = urgent ? AppColors.urgentInk : AppColors.ink;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(memo.id),
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [const Icon(Icons.check, color: AppColors.ok), const SizedBox(width: 8), Text(s.t('markDone'))]),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(color: AppColors.urgentBg, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.delete_outline, color: AppColors.urgentInk),
        ),
        onDismissed: (dir) {
          if (dir == DismissDirection.startToEnd) {
            app.markDone(memo, !memo.done);
          } else {
            app.delete(memo);
          }
        },
        child: Opacity(
          opacity: faded ? 0.6 : 1,
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showComposeSheet(context, editing: memo),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: memo.photo != null
                        ? Image.memory(memo.photo!, width: 44, height: 44, fit: BoxFit.cover)
                        : Container(width: 44, height: 44, color: const Color(0xFFE9E7E1),
                            child: const Icon(Icons.sticky_note_2_outlined, color: AppColors.muted)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(memo.title,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: fg,
                              decoration: memo.done ? TextDecoration.lineThrough : null)),
                      const SizedBox(height: 2),
                      Text(_subtitle(app), style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.8))),
                    ]),
                  ),
                  if (memo.urgentFlag) Icon(Icons.priority_high, size: 18, color: fg),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
