part of '../main.dart';

typedef RowData = Map<String, dynamic>;
const ink = Color(0xff494392);
const mint = Color(0xff19756d);
const palette = [0xff494392, 0xff19756d, 0xff9e4762, 0xff8a5c22, 0xff376394, 0xff745588];
const kinds = {'course', 'task', 'class', 'folder', 'note', 'set', 'id', 'settings'};
const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const priorities = ['Low', 'Normal', 'High'];
const uuid = Uuid();
String newId() => uuid.v4();
String dayLabel(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,"0")}-${d.day.toString().padLeft(2,"0")}';
String clock(int minutes) => '${(minutes~/60).toString().padLeft(2,"0")}:${(minutes%60).toString().padLeft(2,"0")}';
String dueLabel(RowData r) {
  final d = DateTime.fromMillisecondsSinceEpoch(r['due']);
  return '${dayLabel(d)} · ${clock(d.hour*60+d.minute)}';
}
List<RowData> children(dynamic items) => List<RowData>.from((items as List? ?? []).map((v) => Map<String, dynamic>.from(v as Map)));
double progress(RowData t) {
  if (t['done'] == true) return 1;
  final subs = children(t['subs']);
  return subs.isEmpty?0: subs.where((x) => x['done'] == true).length/subs.length;
}
bool taskMatches(RowData t, String filter, DateTime now) {
  if (filter == 'All') return true;
  if (filter == 'Completed') return t['done'] == true;
  if (t['done'] == true) return false;
  final due = DateTime.fromMillisecondsSinceEpoch(t['due']);
  if (filter == 'Today') return DateUtils.isSameDay(due, now);
  if (filter == 'Overdue') return due.isBefore(now);
  return !due.isBefore(now);
}
DateTime? nextOccurrence(RowData r, DateTime now) {
  for (int i = 0;i<=7;i++) {
    final start = r['start'] as int;
    final day = DateTime(now.year, now.month, now.day+i, start~/60, start%60);
    if ((r['days'] as List).contains(day.weekday) && !day.isBefore(now)) return day;
  }
  return null;
}
