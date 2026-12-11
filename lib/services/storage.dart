import 'dart:typed_data';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/memo.dart';

/// Local database (Hive): works offline on Android and in the browser.
class Storage {
  static const _memos = 'memos';
  static const _photos = 'photos';
  static const _settings = 'settings';
  static const _packs = 'packs';

  late Box _memoBox;
  late Box _photoBox;
  late Box _settingsBox;
  late Box _packBox;

  Future<void> init() async {
    await Hive.initFlutter('snap_reminder');
    _memoBox = await Hive.openBox(_memos);
    _photoBox = await Hive.openBox(_photos);
    _settingsBox = await Hive.openBox(_settings);
    _packBox = await Hive.openBox(_packs);
  }

  // ---- memos ----
  List<Memo> allMemos() {
    final list = <Memo>[];
    for (final raw in _memoBox.values) {
      try {
        final m = Memo.fromMap(Map<String, dynamic>.from(raw as Map));
        m.photo = _photoBox.get(m.id) as Uint8List?;
        list.add(m);
      } catch (_) {
        // Skip a corrupted entry rather than crash.
      }
    }
    return list;
  }

  Future<void> putMemo(Memo m) async {
    await _memoBox.put(m.id, m.toMap());
    if (m.photo != null) {
      await _photoBox.put(m.id, m.photo);
    } else {
      await _photoBox.delete(m.id);
    }
  }

  Future<void> removeMemo(String id) async {
    await _memoBox.delete(id);
    await _photoBox.delete(id);
  }

  // ---- settings ----
  T? get<T>(String key) => _settingsBox.get(key) as T?;
  Future<void> set(String key, Object? value) => value == null
      ? _settingsBox.delete(key)
      : _settingsBox.put(key, value);

  // ---- downloaded quote packs ----
  Map<String, dynamic>? pack(String id) {
    final raw = _packBox.get(id);
    return raw == null ? null : Map<String, dynamic>.from(raw as Map);
  }

  Future<void> putPack(String id, Map<String, dynamic> pack) =>
      _packBox.put(id, pack);
}
