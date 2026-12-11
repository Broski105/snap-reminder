import 'dart:typed_data';

/// How a memo repeats after its first due time.
enum RepeatKind { none, minutes, hours, daily, weekly, monthly }

class Repeat {
  final RepeatKind kind;

  /// Interval for [RepeatKind.minutes] and [RepeatKind.hours].
  final int every;

  /// Last moment a repetition may fire (null = keep repeating).
  final DateTime? until;

  const Repeat(this.kind, {this.every = 1, this.until});

  static const none = Repeat(RepeatKind.none);

  bool get isNone => kind == RepeatKind.none;

  /// The occurrence that follows [from].
  DateTime next(DateTime from) {
    switch (kind) {
      case RepeatKind.none:
        return from;
      case RepeatKind.minutes:
        return from.add(Duration(minutes: every));
      case RepeatKind.hours:
        return from.add(Duration(hours: every));
      case RepeatKind.daily:
        return DateTime(from.year, from.month, from.day + 1, from.hour, from.minute);
      case RepeatKind.weekly:
        return DateTime(from.year, from.month, from.day + 7, from.hour, from.minute);
      case RepeatKind.monthly:
        return DateTime(from.year, from.month + 1, from.day, from.hour, from.minute);
    }
  }

  Map<String, dynamic> toMap() => {
        'kind': kind.name,
        'every': every,
        'until': until?.toIso8601String(),
      };

  factory Repeat.fromMap(Map? m) {
    if (m == null) return Repeat.none;
    return Repeat(
      RepeatKind.values.firstWhere((k) => k.name == m['kind'],
          orElse: () => RepeatKind.none),
      every: (m['every'] as num?)?.toInt() ?? 1,
      until: m['until'] == null ? null : DateTime.tryParse(m['until']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Repeat &&
      other.kind == kind &&
      other.every == every &&
      other.until == until;

  @override
  int get hashCode => Object.hash(kind, every, until);
}

class Memo {
  final String id;
  String title;

  /// Due date and time, local, to the minute.
  DateTime due;

  /// Reminders before [due], in minutes (0 = at the due time).
  List<int> remindBefore;
  Repeat repeat;
  bool urgentFlag;
  bool pinned;
  bool done;
  bool deleted;
  DateTime createdAt;
  DateTime updatedAt;

  /// Compressed JPEG, kept locally and synced inside the memo.
  Uint8List? photo;

  Memo({
    required this.id,
    required this.title,
    required this.due,
    this.remindBefore = const [0],
    this.repeat = Repeat.none,
    this.urgentFlag = false,
    this.pinned = false,
    this.done = false,
    this.deleted = false,
    this.photo,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// The due moment truncated to the minute: the time part of the duplicate key.
  DateTime get dueMinute =>
      DateTime(due.year, due.month, due.day, due.hour, due.minute);

  Map<String, dynamic> toMap({bool withPhoto = false}) => {
        'id': id,
        'title': title,
        'due': due.toIso8601String(),
        'remindBefore': remindBefore,
        'repeat': repeat.toMap(),
        'urgentFlag': urgentFlag,
        'pinned': pinned,
        'done': done,
        'deleted': deleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (withPhoto && photo != null) 'photo': photo,
      };

  factory Memo.fromMap(Map m) => Memo(
        id: m['id'] as String,
        title: (m['title'] ?? '') as String,
        due: DateTime.parse(m['due'] as String),
        remindBefore: ((m['remindBefore'] as List?) ?? const [0])
            .map((e) => (e as num).toInt())
            .toList(),
        repeat: Repeat.fromMap(m['repeat'] as Map?),
        urgentFlag: (m['urgentFlag'] ?? false) as bool,
        pinned: (m['pinned'] ?? false) as bool,
        done: (m['done'] ?? false) as bool,
        deleted: (m['deleted'] ?? false) as bool,
        createdAt: DateTime.tryParse('${m['createdAt']}') ?? DateTime.now(),
        updatedAt: DateTime.tryParse('${m['updatedAt']}') ?? DateTime.now(),
        photo: m['photo'] is Uint8List
            ? m['photo'] as Uint8List
            : (m['photo'] is List
                ? Uint8List.fromList((m['photo'] as List).cast<int>())
                : null),
      );

  /// Urgent when flagged by hand or due within the next 48 hours.
  bool isUrgent(DateTime now) =>
      !done &&
      (urgentFlag ||
          (due.isAfter(now.subtract(const Duration(minutes: 1))) &&
              due.difference(now) <= const Duration(hours: 48)));

  /// Past and not repeating any more.
  bool isOver(DateTime now) {
    if (done) return true;
    if (!repeat.isNone) {
      final until = repeat.until;
      return until != null && now.isAfter(until);
    }
    return now.isAfter(due.add(const Duration(minutes: 1)));
  }
}
