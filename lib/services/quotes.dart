import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'storage.dart';

class QuoteCategory {
  final String id;
  final String fr;
  final String en;
  final bool builtIn;

  const QuoteCategory(this.id, this.fr, this.en, {this.builtIn = false});

  String name(String lang) => lang == 'fr' ? fr : en;
}

class Quote {
  final String text;
  final String? source;
  final String categoryId;

  const Quote(this.text, this.categoryId, {this.source});
}

/// Daily quotes: 8 packs ship inside the app (offline); other packs are
/// downloaded once from GitHub Pages when the user is signed in.
class QuoteService {
  static const builtIn = <QuoteCategory>[
    QuoteCategory('motivation', 'Motivation', 'Motivation', builtIn: true),
    QuoteCategory('wisdom', 'Sagesse et philosophie', 'Wisdom and philosophy', builtIn: true),
    QuoteCategory('faith', 'Foi · versets', 'Faith · verses', builtIn: true),
    QuoteCategory('security', 'Sécurité numérique', 'Digital security', builtIn: true),
    QuoteCategory('culture', 'Culture générale', 'General knowledge', builtIn: true),
    QuoteCategory('science', 'Sciences', 'Science', builtIn: true),
    QuoteCategory('productivity', 'Productivité', 'Productivity', builtIn: true),
    QuoteCategory('wellbeing', 'Bien-être', 'Well-being', builtIn: true),
  ];

  final Storage storage;
  final Map<String, List<Map<String, dynamic>>> _entries = {};
  List<QuoteCategory> online = [];

  QuoteService(this.storage);

  Future<void> init() async {
    for (final c in builtIn) {
      final raw = await rootBundle.loadString('assets/packs/${c.id}.json');
      _entries[c.id] = _entriesOf(jsonDecode(raw) as Map<String, dynamic>);
    }
    for (final id in (storage.get<List>('downloadedPacks') ?? const []).cast<String>()) {
      final p = storage.pack(id);
      if (p != null) _entries[id] = _entriesOf(p);
    }
    final cached = storage.pack('_catalog');
    if (cached != null) online = _catalogOf(cached);
  }

  static List<Map<String, dynamic>> _entriesOf(Map p) => ((p['entries'] as List?) ?? const [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  static List<QuoteCategory> _catalogOf(Map c) => ((c['categories'] as List?) ?? const [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .map((e) => QuoteCategory('${e['id']}', '${e['fr']}', '${e['en']}'))
      .where((c) => builtIn.every((b) => b.id != c.id))
      .toList();

  bool isAvailable(String id) => _entries.containsKey(id);

  /// Downloads the list of online categories (needs internet).
  Future<void> refreshCatalog() async {
    final res = await http
        .get(Uri.parse('${Env.packsBaseUrl}/catalog.json'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('catalog ${res.statusCode}');
    final map = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    await storage.putPack('_catalog', map);
    online = _catalogOf(map);
  }

  /// Downloads one pack once; afterwards it works offline.
  Future<void> download(String id) async {
    final res = await http
        .get(Uri.parse('${Env.packsBaseUrl}/$id.json'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('pack ${res.statusCode}');
    final map = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    await storage.putPack(id, map);
    final list = (storage.get<List>('downloadedPacks') ?? []).cast<String>().toSet()..add(id);
    await storage.set('downloadedPacks', list.toList());
    _entries[id] = _entriesOf(map);
  }

  /// The quote for [day]: random but stable for the whole day, without
  /// repeats until the pack has been gone through.
  Quote? forDay(DateTime day, {required String lang, required String categoryId, required bool mix}) {
    final ids = mix
        ? _entries.keys.toList()
        : [isAvailable(categoryId) ? categoryId : builtIn.first.id];
    ids.sort();
    final pool = <(String, Map<String, dynamic>)>[
      for (final id in ids) for (final e in _entries[id]!) (id, e),
    ];
    if (pool.isEmpty) return null;
    final dayIndex = day.difference(DateTime(2024, 1, 1)).inDays;
    final round = dayIndex ~/ pool.length;
    final order = List<int>.generate(pool.length, (i) => i)..shuffle(Random(round * 7919 + ids.join().hashCode));
    final (catId, e) = pool[order[dayIndex % pool.length]];
    final text = (e[lang] ?? e['en'] ?? e['fr'] ?? '').toString();
    return Quote(text, catId, source: e['src']?.toString());
  }
}
