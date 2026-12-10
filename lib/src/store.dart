part of '../main.dart';

class Store extends ChangeNotifier {
  late Database db;
  String? owner;
  bool firebase = false,
  onboarded = false,
  loading = false,
  closed = false;
  String? error;
  bool awaitingUpload = false;
  bool fromCache = false;
  final rows = <String, RowData>{};
  StreamSubscription<QuerySnapshot<RowData>>? subscription;
  final alarms = FlutterLocalNotificationsPlugin();
  Future<void> alarmQueue = Future.value();
  CollectionReference<RowData> get remote => FirebaseFirestore.instance.collection('users').doc(owner).collection('records');
  bool get guest => owner == 'guest';
  RowData get prefs => rows['settings'] ?? {};
  List<RowData> of(String kind) => rows.values.where((r) => r['kind'] == kind).toList();
  String courseName(dynamic id) => rows[id]?['name'] ?? 'Course';
  Color courseColor(dynamic id) => Color(rows[id]?['color'] ?? ink.toARGB32());
  final homeWidget = MarginbellWidget();
  void changed() {
    if (!closed) unawaited(homeWidget.refresh(this));
    if (!closed)notifyListeners();
  }
  void report(Object e) {
    error = e.toString();
    changed();
  }
  Future<void> open() async {
    homeWidget.attach(this);
    db = await openDatabase(
      'marginbell-v1.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE records(owner TEXT,id TEXT,body TEXT,PRIMARY KEY(owner,id))');
        await db.execute('CREATE TABLE flags(key TEXT PRIMARY KEY,value TEXT)');
      }
    );
    try {
      await Firebase.initializeApp();
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
      firebase = true;
    }
    catch (_) {
      firebase = false;
    }
    zones.initializeTimeZones();
    await alarms.initialize(const InitializationSettings(android: AndroidInitializationSettings('ic_reminder')));
    onboarded = await flag('onboarded') == 'yes';
    final user = firebase?FirebaseAuth.instance.currentUser: null;
    if (user != null || await flag('guest') == 'yes') await enter(user?.uid ?? 'guest');
    if (owner == null) await homeWidget.refresh(this);
  }
  Future<String?> flag(String key) async => (await db.query('flags', where: 'key=?', whereArgs: [key])).firstOrNull?['value'] as String?;
  Future<void> setFlag(String key, String v) => db.insert('flags', {'key': key, 'value': v}, conflictAlgorithm: ConflictAlgorithm.replace).then((_) {});
  Future<void> enter(String id) async {
    await subscription?.cancel();
    owner = id;
    rows.clear();
    error = null;
    await setFlag('guest', guest?'yes': 'no');
    for (final r in await db.query('records', where: 'owner=?', whereArgs: [id])) {
      final data = jsonDecode(r['body'] as String) as RowData;
      rows[data['id']] = data;
    }
    if (!guest) {
      loading = true;
      subscription = remote.snapshots(includeMetadataChanges: true).listen(
        (snap) {
          if (owner != id) return;
          awaitingUpload = snap.metadata.hasPendingWrites;
          fromCache = snap.metadata.isFromCache;
          final localSettings = prefs,
          localId = rows['id'];
          rows.clear();
          if (localSettings.isNotEmpty)rows['settings'] = localSettings;
          for (final doc in snap.docs) {
            final data = doc.data();
            if (data['kind'] == 'id' && prefs['idSync'] != true)continue;
            rows[doc.id] = data;
          }
          if (prefs['idSync'] != true && localId != null)rows['id'] = localId;
          loading = false;
          changed();
          schedule();
        },
        onError: (Object e) {
          loading = false;
          report(e);
        }
      );
    }else {
      loading = false;
      schedule();
    }
    changed();
  }
  Future<void> signout() async {
    await subscription?.cancel();
    subscription = null;
    if (!guest && firebase) await FirebaseAuth.instance.signOut();
    await setFlag('guest', 'no');
    owner = null;
    rows.clear();
    loading = false;
    error = null;
    schedule();
    changed();
  }
  Future<void> local(RowData r) => db.insert(
    'records',
    {'owner': owner, 'id': r['id'], 'body': jsonEncode(r)},
    conflictAlgorithm: ConflictAlgorithm.replace
  ).then((_) {});
  // Firestore writes enter its durable Android queue. A server acknowledgement
  // can wait for connectivity, so it must not hold an edit screen open.
  Future<void> put(RowData r) async {
    if (utf8.encode(jsonEncode(r)).length>890000) throw const FormatException('This item is too large. Split it into smaller items.');
    final isLocal = guest || r['kind'] == 'settings' || r['kind'] == 'id';
    if (isLocal) await local(r);
    rows[r['id']] = r;
    if (!guest && r['kind'] != 'settings' && (r['kind'] != 'id' || prefs['idSync'] == true)) {
      final uid = owner;
      unawaited(
        remote.doc(r['id']).set(r).catchError((Object e) {
          if (owner == uid)report(e);
        })
      );
    }
    changed();
    if (r['kind'] == 'task' || r['kind'] == 'settings')schedule();
  }
  Future<void> setting(String key, dynamic value) => put({...prefs, 'id': 'settings', 'kind': 'settings', key: value});
  Future<void> remove(RowData root) async {
    final ids = {root['id'] as String};
    // Visit descendants before deleting so course and folder removal cascades.
    while (true) {
      final count = ids.length;
      for (final r in rows.values) {
        if (ids.contains(r['course']) || ids.contains(r['folder']))ids.add(r['id']);
      }
      if (count == ids.length)break;
    }
    if (!guest && ids.length>499) throw StateError('Remove some folders or tasks first (one deletion supports 499 records).');
    final batch = guest?null: FirebaseFirestore.instance.batch();
    await db.transaction(
      (txn) async {
        for (final id in ids) {
          await txn.delete('records', where: 'owner=? AND id=?', whereArgs: [owner, id]);
          if (id != 'settings' && (id != 'id' || prefs['idSync'] == true))batch?.delete(remote.doc(id));
        }
      }
    );
    if (batch != null)unawaited(batch.commit().catchError((Object e) {
      report(e);
    }));
    rows.removeWhere((id, _) => ids.contains(id));
    changed();
    schedule();
  }
  void schedule() {
    alarmQueue = alarmQueue.then((_) => refreshAlarms()).catchError((Object e) {
      report(e);
    });
  }
  // Serialize rebuilds across edits and account switches. Only the active
  // workspace should leave reminders on this installation.
  Future<void> refreshAlarms() async {
    await alarms.cancelAll();
    if (owner == null || prefs['notify'] == false) return;
    final now = DateTime.now();
    int id = 0;
    for (final t in of('task').where((t) => t['done'] != true)) {
      for (final offset in t['reminders'] as List? ?? []) {
        final when = DateTime.fromMillisecondsSinceEpoch(t['due']).subtract(Duration(minutes: offset));
        if (when.isAfter(now)) await alarms.zonedSchedule(
          ++id,
          'Upcoming · ${courseName(t['course'])}',
          t['title'],
          tz.TZDateTime.from(when, tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails('course_tasks', 'Task reminders', importance: Importance.high, priority: Priority.high)
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle
        );
      }
    }
  }
  Future<bool> permission() async => await alarms.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? true;
  @override void dispose() {
    closed = true;
    subscription?.cancel();
    super.dispose();
  }
}
