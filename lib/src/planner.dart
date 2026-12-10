part of '../main.dart';

typedef Fields = List<Widget> Function(BuildContext, RowData, VoidCallback);
class Editor extends StatefulWidget {
  final String title;
  final RowData initial;
  final Fields fields;
  final Future<void> Function(BuildContext, RowData) save;
  const Editor(this.title, this.initial, this.fields, this.save, {super.key});
  @override State<Editor> createState() => _EditorState();
}
class _EditorState extends State<Editor> {
  late final RowData draft = jsonDecode(jsonEncode(widget.initial));
  final key = GlobalKey<FormState>();
  bool busy = false;
  String? message;
  void refresh() {
    if (mounted) setState(() {});
  }
  Future<void> save() async {
    if (!key.currentState!.validate()) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await widget.save(context, draft);
      if (mounted)Navigator.pop(context);
    }
    catch (e) {
      if (mounted) setState(() => message = e.toString());
    }
    finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Form(
      key: key,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ...widget.fields(c, draft, refresh).map((w) => Padding(padding: const EdgeInsets.only(bottom: 14), child: w)),
          if (message != null)Text(message!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
          FilledButton(onPressed: busy?null: save, child: Text(busy?'Saving…': 'Save'))
        ]
      )
    )
  );
}
Widget field(RowData d, String key, String label, {bool required = false, int lines = 1, VoidCallback? refresh}) => TextFormField(
  key: ValueKey(key),
  initialValue: d[key]?.toString() ?? '',
  maxLines: lines,
  decoration: InputDecoration(labelText: label, alignLabelWithHint: lines>1),
  onChanged: (v) {
    d[key] = v;
    refresh?.call();
  },
  validator: (v) => required && (v ?? '').trim().isEmpty?'Enter $label': null
);
Widget select<T>(String label, T value, Map<T, String> values, void Function(T) change) => DropdownButtonFormField<T>(
  value: values.containsKey(value)?value: null,
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: values.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
  onChanged: (v) {
    if (v != null)change(v);
  },
  validator: (v) => v == null?'Choose $label': null
);
Widget colorPicker(RowData d, String key, VoidCallback refresh) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Wrap(
      children: [
        for (final v in palette)IconButton(
          tooltip: 'Color #${v.toRadixString(16).substring(2)}',
          onPressed: () {
            d[key] = v;
            refresh();
          },
          icon: Icon(d[key] == v?Icons.check_circle: Icons.circle, color: Color(v))
        )
      ]
    ),
    TextFormField(
      key: ValueKey(d[key]),
      initialValue: (d[key] as int).toRadixString(16).substring(2),
      decoration: const InputDecoration(labelText: 'Custom hex color (RRGGBB)'),
      validator: (v) => RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(v ?? '')?null: 'Enter six hexadecimal digits',
      onChanged: (v) {
        if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(v))d[key] = 0xff000000|int.parse(v, radix: 16);
      }
    )
  ]
);
Future<void> deleteItem(BuildContext c, RowData r) async {
  final s = Scope.of(c);
  if (await confirm(c, 'Delete this item?', 'This also removes items filed underneath it.')) await s.remove(r);
}
Widget removeButton(BuildContext c, RowData r) => IconButton(
  tooltip: 'Delete',
  icon: const Icon(Icons.delete_outline),
  onPressed: () => run(c, () => deleteItem(c, r))
);
Future<void> courseEditor(BuildContext c, [RowData? row]) => go(
  c,
  Editor(
    row == null?'New course': 'Edit course',
    row ?? {'id': newId(), 'kind': 'course', 'code': '', 'instructor': '', 'room': '', 'color': palette.first},
    (c, d, f) => [
      field(d, 'name', 'Course name', required: true),
      field(d, 'code', 'Code'),
      field(d, 'instructor', 'Instructor'),
      field(d, 'room', 'Room'),
      colorPicker(d, 'color', f),
      subjectIconPicker(d, f)
    ],
    (c, d) => Scope.of(c).put(d)
  )
);
class Courses extends StatelessWidget {
  const Courses({super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    items = s.of('course');
    return page(
      'Courses',
      [
        if (items.isEmpty)empty('Add your first subject to start planning.'),
        ...items.map(
          (r) => tile(
            r['name'],
            sub: r['code'],
            icon: subjectIcons[r['icon']] ?? Icons.bookmark,
            color: Color(r['color']),
            tap: () => go(c, CourseDetail(r['id']))
          )
        )
      ],
      fab: addButton('Course', () => courseEditor(c))
    );
  }
}
class CourseDetail extends StatelessWidget {
  final String id;
  const CourseDetail(this.id, {super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    r = s.rows[id];
    if (r == null) return page('Course', [empty('This course has been removed.')]);
    final tasks = s.of('task').where((t) => t['course'] == id),
    classes = s.of('class').where((t) => t['course'] == id),
    folders = s.of('folder').where((t) => t['course'] == id);
    return page(
      r['name'],
      [
        Text([r['code'], r['instructor'], r['room']].whereType<String>().where((v) => v.isNotEmpty).join(' · ')),
        titleLine('Tasks'),
        ...tasks.map((t) => taskTile(c, t)),
        if (tasks.isEmpty)empty('No tasks yet.'),
        TextButton(onPressed: () => taskEditor(c, course: id), child: const Text('Add task')),
        titleLine('Schedule'),
        ...classes.map((t) => classTile(c, t)),
        if (classes.isEmpty)empty('No class meetings yet.'),
        TextButton(onPressed: () => classEditor(c, course: id), child: const Text('Add class')),
        titleLine('Notes and study sets'),
        ...folders.map((f) => folderTile(c, f)),
        if (folders.isEmpty)empty('Create a folder for your study materials.'),
        TextButton(onPressed: () => folderEditor(c, id), child: const Text('Add folder'))
      ],
      actions: [
        IconButton(tooltip: 'Edit course', icon: const Icon(Icons.edit_outlined), onPressed: () => courseEditor(c, r)),
        removeButton(c, r)
      ]
    );
  }
}
Future<bool> hasCourse(BuildContext c) async {
  if (Scope.of(c).of('course').isNotEmpty) return true;
  if (await confirm(c, 'Add a course first', 'Tasks and classes belong to a subject.') && c.mounted) await courseEditor(c);
  return c.mounted && Scope.of(c).of('course').isNotEmpty;
}
Widget courseChoice(BuildContext c, RowData d, VoidCallback f) {
  final s = Scope.of(c);
  return select<String>(
    'Course',
    d['course'],
    {for (final r in s.of('course'))r['id'] as String: r['name'] as String},
    (v) {
      d['course'] = v;
      f();
    }
  );
}
Future<DateTime?> pickDate(BuildContext c, DateTime initial) => showDatePicker(
  context: c,
  initialDate: initial,
  firstDate: DateTime(math.min(1970, initial.year)),
  lastDate: DateTime(math.max(2150, initial.year))
);
Future<int?> pickTime(BuildContext c, int min) async {
  final t = await showTimePicker(context: c, initialTime: TimeOfDay(hour: min~/60, minute: min%60));
  return t == null?null: t.hour*60+t.minute;
}
Future<void> taskEditor(BuildContext c, {String? course, RowData? row}) async {
  if (!await hasCourse(c) || !c.mounted) return;
  final s = Scope.of(c);
  await go(
    c,
    Editor(
      row == null?'New task': 'Edit task',
      row ?? {
        'id': newId(),
        'kind': 'task',
        'course': course ?? s.of('course').first['id'],
        'due': DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
        'priority': 'Normal',
        'description': '',
        'type': 'Task',
        'done': false,
        'subs': [],
        'reminders': []
      },
      (c, d, f) {
        final due = DateTime.fromMillisecondsSinceEpoch(d['due']);
        return [
          field(d, 'title', 'Title', required: true),
          field(d, 'description', 'Description', lines: 3),
          courseChoice(c, d, f),
          select<String>(
            'Type',
            d['type'],
            const {'Task': 'Task', 'Exam': 'Exam'},
            (v) {
              d['type'] = v;
              f();
            }
          ),
          select<String>(
            'Priority',
            d['priority'],
            {for (final p in priorities)p: p},
            (v) {
              d['priority'] = v;
              f();
            }
          ),
          tile(
            dayLabel(due),
            icon: Icons.event,
            tap: () async {
              final x = await pickDate(c, due);
              if (x != null) {
                d['due'] = DateTime(x.year, x.month, x.day, due.hour, due.minute).millisecondsSinceEpoch;
                f();
              }
            }
          ),
          tile(
            clock(due.hour*60+due.minute),
            icon: Icons.schedule,
            tap: () async {
              final t = await pickTime(c, due.hour*60+due.minute);
              if (t != null) {
                d['due'] = DateTime(due.year, due.month, due.day, t~/60, t%60).millisecondsSinceEpoch;
                f();
              }
            }
          ),
          titleLine('Checklist'),
          for (final sub in d['subs'])Row(
            key: ValueKey(sub['id']),
            children: [
              Expanded(child: field(sub, 'title', 'Step', required: true)),
              IconButton(
                tooltip: 'Remove step',
                onPressed: () {
                  d['subs'].remove(sub);
                  f();
                },
                icon: const Icon(Icons.remove_circle_outline)
              )
            ]
          ),
          TextButton(
            onPressed: () {
              d['subs'].add({'id': newId(), 'title': '', 'done': false});
              f();
            },
            child: const Text('Add step')
          ),
          titleLine('Remind me'),
          for (final n in [60, 1440])CheckboxListTile(
            title: Text(n == 60?'1 hour before': '1 day before'),
            value: (d['reminders'] as List).contains(n),
            onChanged: (v) {
              if (v == true) {
                d['reminders'].add(n);
              }else {
                d['reminders'].remove(n);
              }
              f();
            }
          )
        ];
      },
      (c, d) async {
        if (d['reminders'].isNotEmpty && s.prefs['notify'] != false && !await s.permission() && c.mounted)toast(c, 'Task saved without notification permission. Enable notifications in Android settings.');
        await s.put(d);
      }
    )
  );
}
Widget taskTile(BuildContext c, RowData r) {
  final s = Scope.of(c);
  return Card(
    child: ListTile(
      leading: Checkbox(value: r['done'], onChanged: (v) => run(c, () => s.put({...r, 'done': v}))),
      title: Text(r['title']),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s.courseName(r['course'])} · ${r['priority']} · ${dueLabel(r)}'),
          LinearProgressIndicator(value: progress(r), semanticsLabel: 'Task progress')
        ]
      ),
      onTap: () => go(c, TaskDetail(r['id']))
    )
  );
}
class Tasks extends StatefulWidget {
  const Tasks({super.key});
  @override State<Tasks> createState() => _TasksState();
}
class _TasksState extends State<Tasks> {
  String filter = 'All',
  sort = 'Date';
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    now = DateTime.now();
    final items = s.of('task').where((r) => taskMatches(r, filter, now)).toList()..sort(
      (a, b) {
        final cmp = sort == 'Priority'?priorities.indexOf(b['priority']).compareTo(priorities.indexOf(a['priority'])): sort == 'Course'?s.courseName(a['course']).compareTo(s.courseName(b['course'])): 0;
        return cmp != 0?cmp: (a['due'] as int).compareTo(b['due']);
      }
    );
    return page(
      'Tasks',
      [
        Wrap(
          spacing: 6,
          children: [
            for (final v in ['All', 'Today', 'Upcoming', 'Overdue', 'Completed'])ChoiceChip(label: Text(v), selected: filter == v, onSelected: (_) => setState(() => filter = v))
          ]
        ),
        select<String>(
          'Sort by',
          sort,
          const {'Date': 'Due date', 'Priority': 'Priority', 'Course': 'Course'},
          (v) => setState(() => sort = v)
        ),
        if (items.isEmpty)empty('No tasks in this view.'),
        ...items.map((r) => taskTile(c, r))
      ],
      fab: addButton('Task', () => taskEditor(c))
    );
  }
}
class TaskDetail extends StatelessWidget {
  final String id;
  const TaskDetail(this.id, {super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    t = s.rows[id];
    if (t == null) return page('Task', [empty('This task has been removed.')]);
    final subs = children(t['subs']);
    return page(
      t['title'],
      [
        Text('${s.courseName(t['course'])} · ${t['priority']} · ${t['type']}'),
        titleLine(dueLabel(t)),
        Text(t['description'] ?? ''),
        SwitchListTile(
          title: const Text('Completed'),
          value: t['done'],
          onChanged: (v) => run(c, () => s.put({...t, 'done': v}))
        ),
        titleLine('Checklist · ${(100*progress(t)).round()}%'),
        LinearProgressIndicator(value: progress(t)),
        if (subs.isEmpty)empty('Edit this task to add steps.'),
        for (final sub in subs)CheckboxListTile(
          title: Text(sub['title']),
          value: sub['done'],
          onChanged: (v) => run(
            c,
            () async {
              sub['done'] = v;
              await s.put({...t, 'subs': subs, 'done': subs.every((x) => x['done'] == true)});
            }
          )
        ),
        titleLine('Reminders'),
        Text(
          (t['reminders'] as List).isEmpty?'None': (t['reminders'] as List).map((n) => n == 60?'1 hour before': '1 day before').join(' · ')
        )
      ],
      actions: [
        IconButton(tooltip: 'Edit task', onPressed: () => taskEditor(c, row: t), icon: const Icon(Icons.edit_outlined)),
        removeButton(c, t)
      ]
    );
  }
}
Future<void> classEditor(BuildContext c, {String? course, RowData? row}) async {
  if (!await hasCourse(c) || !c.mounted) return;
  final s = Scope.of(c),
  id = course ?? Scope.of(c).of('course').first['id'];
  await go(
    c,
    Editor(
      'Class meeting',
      row ?? {
        'kind': 'class',
        'id': newId(),
        'course': id,
        'room': s.rows[id]?['room'] ?? '',
        'start': 540,
        'end': 600,
        'days': [DateTime.now().weekday]
      },
      (c, d, f) => [
        courseChoice(c, d, f),
        field(d, 'room', 'Room'),
        for (final k in ['start', 'end'])tile(
          '${k=='start'?'Starts':'Ends'} · ${clock(d[k])}',
          icon: Icons.schedule,
          tap: () async {
            final t = await pickTime(c, d[k]);
            if (t != null) {
              d[k] = t;
              f();
            }
          }
        ),
        Wrap(
          spacing: 6,
          children: [
            for (var i = 1;i<=7;i++)FilterChip(
              label: Text(weekdays[i-1]),
              selected: d['days'].contains(i),
              onSelected: (v) {
                if (v) {
                  d['days'].add(i);
                }else {
                  d['days'].remove(i);
                }
                f();
              }
            )
          ]
        )
      ],
      (c, d) async {
        if (d['end']<=d['start'] || d['days'].isEmpty) throw const FormatException('Choose meeting days and an end time after the start.');
        await s.put(d);
      }
    )
  );
}
Widget classTile(BuildContext c, RowData r) {
  final s = Scope.of(c);
  return tile(
    s.courseName(r['course']),
    sub: '${clock(r['start'])}–${clock(r['end'])} · ${r['room']??''}\n${(r['days'] as List).map((x)=>weekdays[x-1]).join(' / ')}',
    icon: Icons.bookmark,
    color: s.courseColor(r['course']),
    tap: () => classEditor(c, row: r),
    end: removeButton(c, r)
  );
}
class Timetable extends StatelessWidget {
  const Timetable({super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    items = s.of('class')..sort((a, b) => (a['start'] as int).compareTo(b['start']));
    return page(
      'Weekly timetable',
      [
        for (var i = 1;i<=7;i++)...[
          titleLine(weekdays[i-1]),
          if (!items.any((r) => r['days'].contains(i)))empty('No classes'),
          ...items.where((r) => r['days'].contains(i)).map(
            (r) => Container(
              decoration: BoxDecoration(border: Border(left: BorderSide(width: 5, color: s.courseColor(r['course'])))),
              child: classTile(c, r)
            )
          )
        ]
      ],
      fab: addButton('Class', () => classEditor(c))
    );
  }
}
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override State<CalendarPage> createState() => _CalendarState();
}
class _CalendarState extends State<CalendarPage> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    first = DateTime(day.year, day.month),
    count = DateTime(day.year, day.month+1, 0).day;
    final tasks = s.of('task');
    List<RowData> on(DateTime d) => tasks.where((r) => DateUtils.isSameDay(DateTime.fromMillisecondsSinceEpoch(r['due']), d)).toList();
    final classes = s.of('class').where((r) => r['days'].contains(day.weekday)).toList()..sort((a, b) => (a['start'] as int).compareTo(b['start']));
    return page(
      'Calendar',
      [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(() => day = DateTime(day.year, day.month-1)),
              icon: const Icon(Icons.chevron_left)
            ),
            Expanded(child: Center(child: Text(MaterialLocalizations.of(c).formatMonthYear(day)))),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => setState(() => day = DateTime(day.year, day.month+1)),
              icon: const Icon(Icons.chevron_right)
            )
          ]
        ),
        LayoutBuilder(
          builder: (c, b) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: math.max(336.0, b.maxWidth),
              child: Column(
                children: [
                  Row(children: [for (final w in weekdays)Expanded(child: Center(child: Text(w)))]),
                  GridView(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 2, mainAxisExtent: 54),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (var i = 1;i<first.weekday;i++)const SizedBox(),
                      for (var n = 1;n<=count;n++)Builder(
                        builder: (c) {
                          final d = DateTime(day.year, day.month, n),
                          ts = on(d);
                          return Semantics(
                            label: '${dayLabel(d)}, ${ts.length} tasks',
                            selected: n == day.day,
                            child: InkWell(
                              onTap: () => setState(() => day = d),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: n == day.day?Theme.of(c).colorScheme.secondaryContainer: null,
                                  borderRadius: BorderRadius.circular(12)
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('$n'),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        for (final type in ['Task', 'Exam']) if (ts.any((t) => t['type'] == type))Icon(
                                          Icons.circle,
                                          size: 7,
                                          color: type == 'Exam'?Theme.of(c).colorScheme.error: Theme.of(c).colorScheme.primary
                                        )
                                      ]
                                    )
                                  ]
                                )
                              )
                            )
                          );
                        }
                      )
                    ]
                  )
                ]
              )
            )
          )
        ),
        titleLine(dayLabel(day)),
        ...on(day).map((r) => taskTile(c, r)),
        ...classes.map((r) => classTile(c, r)),
        if (on(day).isEmpty && classes.isEmpty)empty('No tasks or classes on this day.')
      ]
    );
  }
}
