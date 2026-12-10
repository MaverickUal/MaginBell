part of '../main.dart';

/// Validate the entire graph before replacing any rows from a backup.
List<RowData> decodeBackup(String source) {
  final raw = jsonDecode(source);
  Never invalid(String reason) => throw FormatException('Invalid backup: $reason');
  if (raw is! Map || raw['app'] != 'marginbell' || raw['version'] != 1 || raw['records'] is! List) {
    invalid('unrecognized file or version');
  }
  final records = children(raw['records']);
  final byId = <String,
  RowData> {};
  bool validId(dynamic id) => id is String && RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(id);
  bool validDate(dynamic n) => n is int && n >= -2208988800000 && n < 7258118400000;
  bool color(dynamic n) => n is int && n >= 0xff000000 && n <= 0xffffffff;
  void check(bool ok, String field) {
    if (!ok) invalid(field);
  }
  for (final r in records) {
    final id = r['id'],
    kind = r['kind'];
    check(validId(id) && !byId.containsKey(id), 'duplicate or invalid ID');
    check(kinds.contains(kind), 'unknown record type');
    check((id == 'id') == (kind == 'id') && (id == 'settings') == (kind == 'settings'), 'reserved ID');
    check(utf8.encode(jsonEncode(r)).length <= 890000, 'record size');
    byId[id] = r;
  }
  for (final r in records) {
    void strings(List<String> keys) {
      for (final k in keys) {
        check(r[k] is String && (r[k] as String).trim().isNotEmpty, k);
      }
    }
    void optional(List<String> keys) {
      for (final k in keys) {
        check(r[k] == null || r[k] is String, k);
      }
    }
    void parent(String key, String kind) => check(byId[r[key]]?['kind'] == kind, 'missing $kind');
    void blob(String key) {
      check(r[key] is String && base64Decode(r[key]).length <= 614400, key);
    }
    switch (r['kind']) {
      case 'course':
      strings(['name']);
      optional(['code', 'room', 'instructor']);
      check(color(r['color']), 'course color');
      case 'class':
      parent('course', 'course');
      optional(['room']);
      final days = r['days'];
      check(days is List && days.isNotEmpty && days.every((n) => n is int && n >= 1 && n <= 7), 'weekdays');
      check(
        r['start'] is int && r['end'] is int && r['start'] >= 0 && r['end'] < 1440 && r['start'] < r['end'],
        'meeting times'
      );
      case 'task':
      parent('course', 'course');
      strings(['title']);
      optional(['description']);
      check(
        validDate(r['due']) && priorities.contains(r['priority']) && ['Exam', 'Task'].contains(r['type']),
        'task fields'
      );
      check(r['done'] is bool && r['subs'] is List, 'task state');
      for (final sub in children(r['subs'])) {
        check(validId(sub['id']) && sub['title'] is String && sub['done'] is bool, 'checklist');
      }
      check(
        r['reminders'] is List && (r['reminders'] as List).every((n) => [60, 1440].contains(n)),
        'reminders'
      );
      case 'folder':
      parent('course', 'course');
      strings(['name']);
      case 'note':
      parent('folder', 'folder');
      strings(['title']);
      check(['Note', 'Link', 'Image', 'PDF'].contains(r['type']), 'material type');
      if (r['type'] == 'Note') {
        check(r['blocks'] is List && r['blocks'].isNotEmpty, 'note content');
        for (final b in children(r['blocks'])) {
          check(
            validId(b['id']) && b['text'] is String && ['Body', 'Heading', 'Bold', 'Italic', 'Bullet'].contains(b['style']),
            'paragraph'
          );
        }
      }else if (r['type'] == 'Link') {
        final u = Uri.tryParse(r['url'] as String);
        check(u != null && ['https', 'http'].contains(u.scheme) && u.host.isNotEmpty, 'web link');
      }else {
        strings(['filename']);
        blob('data');
      }
      case 'set':
      parent('folder', 'folder');
      strings(['title']);
      check(r['cards'] is List && r['cards'].isNotEmpty, 'empty deck');
      for (final card in children(r['cards'])) {
        check(
          validId(card['id']) && card['front'] is String && card['back'] is String && card['known'] is bool,
          'flashcard'
        );
      }
      case 'id':
      strings(['name', 'number', 'program', 'school', 'valid']);
      check(
        DateTime.tryParse(r['valid']) != null && ['Campus', 'Fieldwork', 'Folio'].contains(r['template']),
        'card template or date'
      );
      if (r['photo'] != null)blob('photo');
      if (r['logo'] != null)blob('logo');
      case 'settings':
      check(r['theme'] == null || ['system', 'light', 'dark'].contains(r['theme']), 'theme');
      check(r['accent'] == null || color(r['accent']), 'accent');
    }
  }
  return records;
}
