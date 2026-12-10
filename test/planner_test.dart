import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marginbell/main.dart';

void main() {
  final noon = DateTime(2026, 12, 8, 12);
  RowData task(DateTime due) => {
    'id': 't1', 'kind': 'task', 'course': 'c1', 'title': 'EDP lab',
    'due': due.millisecondsSinceEpoch, 'done': false, 'priority': 'High',
    'type': 'Task', 'reminders': [60, 1440], 'subs': [],
  };
  final course = {'id':'c1','kind':'course','name':'Event Driven Programming','color':0xff494392};
  String backup(List<dynamic> rows) => jsonEncode({'app':'marginbell','version':1,'records':rows});

  test('filters separate completed from actionable deadlines', () {
    final later = task(noon.add(const Duration(hours:1)));
    expect(taskMatches(later,'Today',noon),isTrue);
    expect(taskMatches(later,'Upcoming',noon),isTrue);
    expect(taskMatches(later,'Overdue',noon),isFalse);
    final earlier = task(noon.subtract(const Duration(minutes:1)));
    expect(taskMatches(earlier,'Overdue',noon),isTrue);
    earlier['done']=true;
    expect(taskMatches(earlier,'Overdue',noon),isFalse);
    expect(taskMatches(earlier,'Completed',noon),isTrue);
  });
  test('checklist progress handles an empty list and partial completion', () {
    final t=task(noon);
    expect(progress(t),0);
    t['subs']=[{'done':false},{'done':true}];
    expect(progress(t),.5);
    t['done']=true;
    expect(progress(t),1);
  });
  test('recurrence wraps over weekend and handles exact start', () {
    final meeting={'days':[1,3],'start':540};
    expect(nextOccurrence(meeting,DateTime(2026,12,6,22)),DateTime(2026,12,7,9));
    expect(nextOccurrence(meeting,DateTime(2026,12,7,9)),DateTime(2026,12,7,9));
    expect(nextOccurrence(meeting,DateTime(2026,12,7,9,1)),DateTime(2026,12,9,9));
  });
  test('backup graph accepts a complete workspace in any order',(){
    expect(decodeBackup(backup([task(noon),course])).length,2);
  });
  test('import rejects missing parents, duplicate IDs and invalid time fields',(){
    expect(()=>decodeBackup(backup([task(noon)])),throwsFormatException);
    expect(()=>decodeBackup(backup([course,course])),throwsFormatException);
    expect(()=>decodeBackup(backup([course,{...task(noon),'due':'tomorrow'}])),throwsFormatException);
    expect(()=>decodeBackup(backup([course,{...task(noon),'id':'settings'}])),throwsFormatException);
  });
  testWidgets('an empty course list can open its editor', (tester) async {
    final store=Store()..owner='guest';
    await tester.pumpWidget(Scope(store,child:const MaterialApp(home:Courses())));
    expect(find.text('Add your first subject to start planning.'),findsOneWidget);
    await tester.tap(find.text('Course'));await tester.pumpAndSettle();
    expect(find.text('New course'),findsOneWidget);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));await tester.pump();
    expect(find.text('Enter Course name'),findsOneWidget);
  });
}
