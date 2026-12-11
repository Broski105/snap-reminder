import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../l10n/strings.dart';
import '../models/memo.dart';
import '../services/account.dart';
import '../services/duplicates.dart';
import '../services/notifications.dart';
import '../services/platform_bridge.dart';
import '../services/quotes.dart';
import '../services/reminder_plan.dart';
import '../services/storage.dart';

class AppState extends ChangeNotifier {
  final storage = Storage();
  final account = Account();
  final notifier = Notifier();
  late final QuoteService quotes;

  final List<Memo> _memos = [];
  bool syncing = false;
  StreamSubscription? _authSub;

  static const _uuid = Uuid();
  String newId() => _uuid.v4();

  Future<void> init() async {
    await storage.init();
    quotes = QuoteService(storage);
    await quotes.init();
    _memos
      ..clear()
      ..addAll(storage.allMemos());
    await _purgeOld();
    await notifier.init();
    await account.init();
    _authSub = account.changes().listen((u) {
      notifyListeners();
      if (u != null) unawaited(syncNow());
    });
    await refreshReminders();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  // ---------------- settings ----------------
  String get lang => storage.get<String>('lang') ?? _systemLang();
  String get voiceLang => storage.get<String>('voiceLang') ?? lang;
  bool get onboarded => storage.get<bool>('onboarded') ?? false;
  String get quoteCategory => storage.get<String>('quoteCategory') ?? 'security';
  bool get quoteMix => storage.get<bool>('quoteMix') ?? false;
  int get quoteHour => storage.get<int>('quoteHour') ?? 8;
  S get s => S(lang);

  static String _systemLang() {
    final code = PlatformDispatcher.instance.locale.languageCode;
    return code == 'fr' ? 'fr' : 'en';
  }

  Future<void> _setting(String key, Object? value) async {
    await storage.set(key, value);
    notifyListeners();
  }

  Future<void> setLang(String v) async {
    await _setting('lang', v);
    await refreshReminders();
  }

  Future<void> setVoiceLang(String v) => _setting('voiceLang', v);
  Future<void> finishOnboarding() => _setting('onboarded', true);

  Future<void> setQuoteCategory(String id, {bool mix = false}) async {
    await storage.set('quoteCategory', id);
    await storage.set('quoteMix', mix);
    notifyListeners();
    await refreshReminders();
  }

  Future<void> setQuoteHour(int h) async {
    await _setting('quoteHour', h);
    await refreshReminders();
  }

  // ---------------- memos ----------------
  List<Memo> get active =>
      _memos.where((m) => !m.deleted && !m.isOver(DateTime.now())).toList()
        ..sort((a, b) => a.due.compareTo(b.due));

  List<Memo> get urgent {
    final now = DateTime.now();
    return active.where((m) => m.isUrgent(now)).toList();
  }

  List<Memo> get later {
    final now = DateTime.now();
    return active.where((m) => !m.isUrgent(now)).toList();
  }

  List<Memo> get finished {
    final now = DateTime.now();
    return _memos.where((m) => !m.deleted && m.isOver(now)).toList()
      ..sort((a, b) => b.due.compareTo(a.due));
  }

  Memo? byId(String id) {
    for (final m in _memos) {
      if (m.id == id) return m;
    }
    return null;
  }

  DuplicateResult checkDuplicate(Memo candidate) =>
      Duplicates.check(candidate, _memos);

  Future<void> save(Memo m) async {
    m.updatedAt = DateTime.now();
    final i = _memos.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      _memos[i] = m;
    } else {
      _memos.add(m);
    }
    await storage.putMemo(m);
    notifyListeners();
    unawaited(_pushSafe(m));
    await refreshReminders();
  }

  Future<void> markDone(Memo m, [bool done = true]) async {
    m.done = done;
    await save(m);
  }

  Future<void> delete(Memo m) async {
    m.deleted = true;
    m.photo = null;
    await save(m);
  }

  Future<void> _pushSafe(Memo m) async {
    if (!account.signedIn) return;
    try {
      await account.push(m);
    } catch (e) {
      debugPrint('push failed: $e');
    }
  }

  /// Finished memos are kept 30 days, unless pinned, then removed.
  Future<void> _purgeOld() async {
    final limit = DateTime.now().subtract(const Duration(days: 30));
    final old = _memos
        .where((m) => (m.deleted || m.isOver(DateTime.now())) && !m.pinned && m.updatedAt.isBefore(limit))
        .toList();
    for (final m in old) {
      _memos.remove(m);
      await storage.removeMemo(m.id);
    }
  }

  // ---------------- sync ----------------
  Future<void> signIn() async {
    await account.signIn();
    notifyListeners();
  }

  Future<void> signOut() async {
    await account.signOut();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await account.deleteEverything();
    notifyListeners();
  }

  /// Merges the phone and the server: the most recent edit wins, and two
  /// memos with the same subject at the same minute are merged into one.
  Future<void> syncNow() async {
    if (!account.signedIn || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      final remote = await account.pullAll();
      final remoteById = {for (final r in remote) r.id: r};
      for (final r in remote) {
        final local = byId(r.id);
        if (local == null || r.updatedAt.isAfter(local.updatedAt)) {
          _memos.removeWhere((x) => x.id == r.id);
          _memos.add(r);
          await storage.putMemo(r);
        }
      }
      for (final m in List<Memo>.from(_memos)) {
        final r = remoteById[m.id];
        if (r == null || m.updatedAt.isAfter(r.updatedAt)) await account.push(m);
      }
      await _mergeDuplicates();
    } catch (e) {
      debugPrint('sync failed: $e');
    } finally {
      syncing = false;
      notifyListeners();
      await refreshReminders();
    }
  }

  Future<void> _mergeDuplicates() async {
    final seen = <String, Memo>{};
    final live = _memos.where((m) => !m.deleted && !m.done).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    for (final m in live) {
      final key = '${Duplicates.subjectKey(m.title)}|${m.dueMinute.toIso8601String()}';
      if (seen.containsKey(key)) {
        m.deleted = true;
        m.updatedAt = DateTime.now();
        await storage.putMemo(m);
        await _pushSafe(m);
      } else {
        seen[key] = m;
      }
    }
  }

  // ---------------- quotes, reminders, widget ----------------
  Quote? quoteFor(DateTime day) =>
      quotes.forDay(day, lang: lang, categoryId: quoteCategory, mix: quoteMix);

  Future<void> refreshReminders() async {
    final now = DateTime.now();
    final tomorrowQuote = quoteFor(now)?.text;
    final plan = ReminderPlan.build(
      memos: _memos,
      now: now,
      quoteText: tomorrowQuote,
      quoteHour: quoteHour,
    );
    try {
      await notifier.apply(plan, s);
    } catch (e) {
      debugPrint('scheduling failed: $e');
    }
    final next = active.isEmpty ? null : active.first.title;
    await PlatformBridge.updateWidget(
      quote: quoteFor(now)?.text ?? '',
      urgent: urgent.length,
      next: next,
    );
  }
}
