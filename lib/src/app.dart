part of '../main.dart';

class Scope extends InheritedNotifier<Store> {
  const Scope(Store store, {required super.child}): super(notifier: store);
  static Store of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
}
void toast(BuildContext c, Object msg) {
  if (c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(msg.toString())));
}
Future<void> run(BuildContext c, Future<void> Function() action) async {
  try {
    await action();
  }
  catch (e) {
    if (c.mounted)toast(c, e);
  }
}
/// Keep account and import operations in the same workspace until they finish.
Future<void> busyAction(BuildContext context, Future<void> Function() action) async {
  final navigator = Navigator.of(context);
  final progress = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator(semanticsLabel: 'Working')),
    ),
  );
  unawaited(navigator.push(progress));
  try {
    await action();
  } catch (error) {
    if (context.mounted) toast(context, error);
  } finally {
    if (progress.isActive) navigator.removeRoute(progress);
  }
}

Future<T?> go<T>(BuildContext c, Widget page) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));
Future<bool> confirm(BuildContext c, String title, String body) async => await showDialog<bool>(
  context: c,
  builder: (c) => AlertDialog(
    title: Text(title),
    content: Text(body),
    actions: [
      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continue'))
    ]
  )
) ?? false;
Widget titleLine(String title) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
  child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))
);
Widget tile(String text, {String? sub, IconData? icon, Color? color, VoidCallback? tap, Widget? end}) => Card(
  child: ListTile(
    minVerticalPadding: 12,
    leading: icon == null ? null : Builder(builder: (context) {
      final colors = Theme.of(context).colorScheme;
      final tint = color ?? colors.primary;
      return DecoratedBox(
        decoration: BoxDecoration(color: tint.withAlpha(24), borderRadius: BorderRadius.circular(13)),
        child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, color: tint, size: 22)),
      );
    }),
    title: Text(text),
    subtitle: sub == null?null: Text(sub),
    trailing: end ?? (tap == null?null: const Icon(Icons.chevron_right)),
    onTap: tap
  )
);
Widget empty(String msg) => Padding(padding: const EdgeInsets.all(18), child: Text(msg));
Widget page(String title, List<Widget> contents, {Widget? fab, List<Widget>? actions}) => Scaffold(
  appBar: AppBar(title: Text(title), actions: actions),
  floatingActionButton: fab,
  body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: contents)
);
Widget addButton(String label, VoidCallback tap) => FloatingActionButton.extended(onPressed: tap, icon: const Icon(Icons.add), label: Text(label));

class Marginbell extends StatefulWidget {
  const Marginbell({super.key});
  @override State<Marginbell> createState() => _MarginbellState();
}
class _MarginbellState extends State<Marginbell> {
  final store = Store();
  late Future<void> boot;
  @override void initState() {
    super.initState();
    boot = store.open();
  }
  @override void dispose() {
    store.dispose();
    super.dispose();
  }
  @override Widget build(BuildContext c) => Scope(
    store,
    child: ListenableBuilder(
      listenable: store,
      builder: (c, _) {
        ThemeData theme(Brightness brightness) {
          final colors = ColorScheme.fromSeed(
            seedColor: Color(store.prefs['accent'] ?? ink.toARGB32()),
            brightness: brightness,
          ).copyWith(tertiary: brightness == Brightness.dark ? const Color(0xff86dfcf) : mint);
          final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
          return ThemeData(
            useMaterial3: true,
            colorScheme: colors,
            scaffoldBackgroundColor: colors.surfaceContainerLow,
            appBarTheme: AppBarTheme(
              backgroundColor: colors.surfaceContainerLow, foregroundColor: colors.onSurface,
              elevation: 0, centerTitle: false,
              titleTextStyle: TextStyle(fontSize: 23, color: colors.onSurface, fontWeight: FontWeight.w700),
            ),
            cardTheme: CardThemeData(
              elevation: 0, color: colors.surface, margin: const EdgeInsets.symmetric(vertical: 4),
              shape: shape.copyWith(side: BorderSide(color: colors.outlineVariant.withAlpha(160))),
            ),
            navigationBarTheme: NavigationBarThemeData(
              elevation: 0, backgroundColor: colors.surface, indicatorColor: colors.primaryContainer,
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true, fillColor: colors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.outline)),
            ),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48), shape: shape)),
            textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
            snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
          );
        }
        return MaterialApp(
          title: 'Marginbell',
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: ThemeMode.values.byName(store.prefs['theme'] ?? 'system'),
          home: FutureBuilder<void>(
            future: boot,
            builder: (c, snap) {
              if (snap.hasError) return page(
                'Could not open Marginbell',
                [
                  Text('${snap.error}'),
                  FilledButton(onPressed: () => setState(() => boot = store.open()), child: const Text('Retry'))
                ]
              );
              if (snap.connectionState != ConnectionState.done) return const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [Icon(Icons.bookmarks_outlined, size: 60), Text('Marginbell'), CircularProgressIndicator()]
                  )
                )
              );
              if (!store.onboarded) return const Welcome();
              if (store.owner == null) return const Accounts();
              return Shell(key: ValueKey(store.owner));
            }
          )
        );
      }
    )
  );
}
class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override State<Welcome> createState() => _WelcomeState();
}
class _WelcomeState extends State<Welcome> {
  int index = 0;
  @override Widget build(BuildContext c) {
    final s = Scope.of(c);
    const headlines = ['Make room for your week', 'Keep a course together', 'Study on your own terms'];
    const copy = [
      'Plan classes and see what is due today.',
      'Group tasks, notes and flashcards by subject.',
      'Start offline as a guest or sign in to sync your coursework.'
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Icon(
                [Icons.view_week_outlined, Icons.folder_open, Icons.style_outlined][index],
                size: 80,
                color: Theme.of(c).colorScheme.primary
              ),
              const SizedBox(height: 28),
              Text(headlines[index], style: Theme.of(c).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(copy[index], style: Theme.of(c).textTheme.bodyLarge),
              const Spacer(),
              Text('${index+1} of 3'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => run(
                  c,
                  () async {
                    if (index<2) {
                      setState(() => index++);
                      return;
                    }await s.setFlag('onboarded', 'yes');
                    s.onboarded = true;
                    s.changed();
                  }
                ),
                child: Text(index == 2?'Get started': 'Next')
              )
            ]
          )
        )
      )
    );
  }
}
class Accounts extends StatefulWidget {
  const Accounts({super.key});
  @override State<Accounts> createState() => _AccountsState();
}
class _AccountsState extends State<Accounts> {
  bool signup = false,
  busy = false;
  String email = '',
  password = '';
  Future<void> submit(String method) async {
    final s = Scope.of(context);
    setState(() => busy = true);
    try {
      if (method == 'guest') {
        await s.enter('guest');
        return;
      }
      if (!s.firebase) throw StateError('Firebase setup is required for sign-in. Guest mode is available.');
      final auth = FirebaseAuth.instance;
      UserCredential cred;
      if (method == 'google') {
        final account = await GoogleSignIn().signIn();
        if (account == null) return;
        final token = await account.authentication;
        cred = await auth.signInWithCredential(GoogleAuthProvider.credential(accessToken: token.accessToken, idToken: token.idToken));
      }else {
        cred = signup?await auth.createUserWithEmailAndPassword(email: email.trim(), password: password): await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      }
      await s.enter(cred.user!.uid);
      unawaited(
        FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({'email': cred.user!.email, 'displayName': cred.user!.displayName}, SetOptions(merge: true)).catchError((Object e) {
          s.report(e);
        })
      );
    }
    catch (e) {
      if (mounted)toast(context, e);
    }
    finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext c) => page(
    'Marginbell',
    [
      titleLine(signup?'Create your account': 'Welcome back'),
      const SizedBox(height: 16),
      TextField(
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email'),
        onChanged: (v) => email = v
      ),
      const SizedBox(height: 12),
      TextField(
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Password'),
        onChanged: (v) => password = v
      ),
      const SizedBox(height: 16),
      if (busy)const LinearProgressIndicator(),
      FilledButton(onPressed: busy?null: () => submit('email'), child: Text(signup?'Sign up': 'Log in')),
      TextButton(
        onPressed: busy?null: () => setState(() => signup = !signup),
        child: Text(signup?'Already have an account? Log in': 'Create an account')
      ),
      OutlinedButton(onPressed: busy?null: () => submit('google'), child: const Text('Continue with Google')),
      TextButton(onPressed: busy?null: () => submit('guest'), child: const Text('Continue as a guest'))
    ]
  );
}
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override State<Shell> createState() => _ShellState();
}
class _ShellState extends State<Shell> {
  int tab = 0;
  Timer? timer;
  @override void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }
  @override void dispose() {
    timer?.cancel();
    super.dispose();
  }
  @override Widget build(BuildContext c) {
    final s = Scope.of(c);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (s.loading)const LinearProgressIndicator(),
            if (s.error != null)MaterialBanner(
              content: Text(s.error!),
              actions: [
                TextButton(
                  onPressed: () {
                    s.error = null;
                    s.changed();
                  },
                  child: const Text('Dismiss')
                )
              ]
            ),
            Expanded(child: [const Home(), const Tasks(), const Timetable(), const Study(), const SettingsPage()][tab])
          ]
        )
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(selectedIcon: Icon(Icons.home), icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
          NavigationDestination(selectedIcon: Icon(Icons.view_week), icon: Icon(Icons.view_week_outlined), label: 'Timetable'),
          NavigationDestination(selectedIcon: Icon(Icons.style), icon: Icon(Icons.style_outlined), label: 'Study'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Settings')
        ]
      )
    );
  }
}
class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Scope.of(context);
    final now = DateTime.now();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    final meetings = store.of('class')
        .map((row) => (row, nextOccurrence(row, now)))
        .where((item) => item.$2 != null)
        .toList()
      ..sort((a, b) => a.$2!.compareTo(b.$2!));
    final due = store.of('task').where((row) =>
        DateUtils.isSameDay(DateTime.fromMillisecondsSinceEpoch(row['due']), now)).toList()
      ..sort((a, b) => (a['due'] as int).compareTo(b['due']));
    final pending = due.where((row) => row['done'] != true).toList();
    final completed = due.length - pending.length;
    final next = meetings.firstOrNull;
    final meeting = next?.$1;
    final date = next?.$2;
    final room = meeting?['room']?.toString().trim() ?? '';
    final courses = store.of('course');
    final time = date == null ? '' : dates.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Row(children: [
            DecoratedBox(
              decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(10)),
              child: Padding(padding: const EdgeInsets.all(8),
                child: Icon(Icons.bookmarks, size: 20, color: colors.onPrimary)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('Marginbell', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            IconButton(tooltip: 'Open calendar', onPressed: () => go(context, const CalendarPage()),
              icon: const Icon(Icons.calendar_month_outlined)),
          ]),
          const SizedBox(height: 24),
          Text(dates.formatFullDate(now), style: theme.textTheme.labelLarge?.copyWith(color: colors.onSurfaceVariant)),
          Text('Today', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.3)),
          const SizedBox(height: 16),
          _ClassPanel(
            title: meeting == null ? 'Plan your first class' : store.courseName(meeting['course']),
            detail: meeting == null || date == null
                ? 'Add a meeting to your timetable.'
                : [DateUtils.isSameDay(now, date) ? 'Today' : dates.formatShortDate(date), time,
                    if (room.isNotEmpty) room].join(' · '),
            action: meeting == null ? 'Add class' : 'View timetable',
            onTap: () {
              if (meeting == null) {
                classEditor(context);
              } else {
                go(context, const Timetable());
              }
            },
          ),
          const SizedBox(height: 21),
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12, children: [
              Text('Due today', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              TextButton.icon(onPressed: () => taskEditor(context),
                icon: const Icon(Icons.add, size: 18), label: const Text('Add task')),
          ]),
          if (due.isNotEmpty) ...[
            Text('$completed of ${due.length} completed', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
            const SizedBox(height: 6),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
              minHeight: 6, value: completed / due.length, semanticsLabel: 'Today’s task completion',
            )),
            const SizedBox(height: 10),
          ],
          if (pending.isEmpty)
            tile(due.isEmpty ? 'Nothing due today' : 'All tasks complete',
              icon: Icons.check_circle_outline, color: colors.tertiary),
          ...pending.map((row) => taskTile(context, row)),
          titleLine('Your workspace'),
          tile('Courses', sub: '${courses.length} ${courses.length == 1 ? 'subject' : 'subjects'}',
            icon: Icons.auto_stories_outlined, tap: () => go(context, const Courses())),
          tile('Calendar', icon: Icons.calendar_month_outlined, tap: () => go(context, const CalendarPage())),
          tile('Student ID studio', icon: Icons.badge_outlined, tap: () => go(context, const IdStudio())),
        ],
      ),
    );
  }
}

class _ClassPanel extends StatelessWidget {
  final String title, detail, action;
  final VoidCallback onTap;
  const _ClassPanel({required this.title, required this.detail, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(26)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(children: [
          Positioned(right: -31, top: -34, child: ExcludeSemantics(child: Transform.rotate(
            angle: -.19, child: Icon(Icons.bookmarks_outlined,
              size: 162, color: colors.onPrimary.withAlpha(18)),
          ))),
          Padding(padding: const EdgeInsets.all(22), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.schedule, size: 18, color: colors.onPrimary),
                const SizedBox(width: 8),
                Expanded(child: Text('Next class', style: theme.textTheme.labelLarge?.copyWith(color: colors.onPrimary))),
              ]),
              const SizedBox(height: 17),
              Text(title, style: theme.textTheme.headlineMedium?.copyWith(
                color: colors.onPrimary, fontWeight: FontWeight.w700, height: 1.12)),
              const SizedBox(height: 7),
              Text(detail, style: theme.textTheme.bodyMedium?.copyWith(color: colors.onPrimary)),
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onTap,
                style: FilledButton.styleFrom(backgroundColor: colors.onPrimary, foregroundColor: colors.primary,
                  minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: Text(action),
              ),
            ],
          )),
        ]),
      ),
    );
  }
}
