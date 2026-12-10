part of '../main.dart';

class IdStudio extends StatefulWidget {
  const IdStudio({super.key});
  @override State<IdStudio> createState() => _IdStudioState();
}
class _IdStudioState extends State<IdStudio> {
  final boundary = GlobalKey();
  Future<void> edit(BuildContext c, RowData? r) => go(
    c,
    Editor(
      'Edit student card',
      r ?? {'id': 'id', 'kind': 'id', 'template': 'Campus', 'valid': dayLabel(DateTime.now())},
      (c, d, f) => [
        field(d, 'name', 'Name', required: true),
        field(d, 'number', 'Student number', required: true),
        field(d, 'program', 'Program', required: true),
        field(d, 'school', 'School', required: true),
        tile(d['logo'] == null ? 'Add school logo' : 'Replace school logo',
          sub: 'PNG or JPEG · up to 600 KB', icon: Icons.school_outlined,
          tap: () => run(c, () async {
            final file = await pickSmall(['png', 'jpg', 'jpeg']);
            if (file == null) return;
            // Keep the logo compact enough to share a Firestore document with the portrait.
            final codec = await ui.instantiateImageCodec(file.bytes!, targetWidth: 112);
            try {
              final frame = await codec.getNextFrame();
              try {
                final bytes = await frame.image.toByteData(format: ui.ImageByteFormat.png);
                if (bytes == null || bytes.lengthInBytes > 32000) {
                  throw const FormatException('Choose a smaller or simpler school logo.');
                }
                d['logo'] = base64Encode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
                f();
              } finally { frame.image.dispose(); }
            } finally { codec.dispose(); }
          })),
        if (d['logo'] != null) TextButton(onPressed: () {d.remove('logo'); f();}, child: const Text('Remove school logo')),
        tile(
          'Valid until · ${d['valid']}',
          icon: Icons.date_range,
          tap: () async {
            final dt = await pickDate(c, DateTime.parse(d['valid']));
            if (dt != null) {
              d['valid'] = dayLabel(dt);
              f();
            }
          }
        ),
        select<String>(
          'Template',
          d['template'],
          const {'Campus': 'Campus', 'Fieldwork': 'Fieldwork', 'Folio': 'Folio'},
          (v) {
            d['template'] = v;
            f();
          }
        ),
        tile(
          d['photo'] == null?'Add photo': 'Replace photo',
          sub: 'PNG or JPEG · up to 600 KB',
          icon: Icons.photo_outlined,
          tap: () => run(
            c,
            () async {
              final p = await pickSmall(['png', 'jpg', 'jpeg']);
              if (p != null) {
                final codec = await ui.instantiateImageCodec(p.bytes!, targetWidth: 240);
                codec.dispose();
                d['photo'] = base64Encode(p.bytes!);
                f();
              }
            }
          )
        ),
        if (d['photo'] != null)TextButton(
          onPressed: () {
            d.remove('photo');
            f();
          },
          child: const Text('Remove photo')
        )
      ],
      (c, d) => Scope.of(c).put(d)
    )
  );
  Future<void> export(BuildContext c) async {
    final render = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await render.toImage(pixelRatio: 3);
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data != null && c.mounted) await saveBytes(c, 'marginbell-student-card.png', data.buffer.asUint8List());
    }
    finally {
      img.dispose();
    }
  }
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    r = s.rows['id'];
    if (r == null) return page(
      'Student ID studio',
      [
        empty('Create a personal student reference card.'),
        FilledButton(onPressed: () => edit(c, null), child: const Text('Create card'))
      ]
    );
    final style = r['template'],
    bg = style == 'Campus'?ink: style == 'Fieldwork'?const Color(0xff145850): const Color(0xff37445b);
    final portrait = CircleAvatar(
      radius: 36,
      backgroundColor: Colors.white24,
      backgroundImage: r['photo'] == null?null: MemoryImage(base64Decode(r['photo'])),
      child: r['photo'] == null?const Icon(Icons.person_outline, color: Colors.white, size: 36): null
    );
    return page(
      'Student ID studio',
      [
        RepaintBoundary(
          key: boundary,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(style == 'Folio'?4: 20)),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontSize: 16),
              child: Column(
                crossAxisAlignment: style == 'Fieldwork'?CrossAxisAlignment.center: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    if (r['logo'] != null) ...[
                      Container(width: 50, height: 50, padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                        child: Image.memory(base64Decode(r['logo']), fit: BoxFit.contain,
                          semanticLabel: 'School logo', errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: Text(r['school'], style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2))),
                  ]),
                  const Divider(color: Colors.white38),
                  if (style != 'Folio')portrait,
                  const SizedBox(height: 8),
                  Text(r['name'], style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
                  Text(r['program']),
                  if (style == 'Folio')Align(alignment: Alignment.centerRight, child: portrait),
                  const SizedBox(height: 16),
                  Text('Student number · ${r['number']}'),
                  Text('Valid until · ${r['valid']}'),
                  const SizedBox(height: 12),
                  const Text('Personal student reference', style: TextStyle(fontSize: 14))
                ]
              )
            )
          )
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => run(c, () => export(c)),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Export PNG')
        ),
        TextButton(onPressed: () => edit(c, r), child: const Text('Edit card'))
      ],
      actions: [removeButton(c, r)]
    );
  }
}

Future<void> idSync(BuildContext c, Store s, bool enable) async {
  if (enable) {
    if (
      !await confirm(
        c,
        'Sync student card?',
        'Your card fields, photo and school logo will be stored in your private Firebase workspace. An existing card on this device takes precedence.'
      )
    ) return;
    final local = s.rows['id'];
    final online = await s.remote.doc('id').get(const GetOptions(source: Source.server));
    await s.setting('idSync', true);
    if (local != null || online.exists) await s.put(local ?? online.data()!);
  }else {
    final copy = s.rows['id'];
    if (copy != null) await s.local(copy);
    await s.setting('idSync', false);
    await s.remote.doc('id').delete().timeout(
      const Duration(seconds: 20),
      onTimeout: () {
        throw StateError('Cloud removal is queued. Reconnect to finish.');
      }
    );
  }
}
Future<void> backup(BuildContext c, Store s) async {
  final records = s.rows.values.where((r) => kinds.contains(r['kind'])).toList();
  final data = utf8.encode(jsonEncode({'app': 'marginbell', 'version': 1, 'records': records}));
  if (data.length>50*1024*1024) throw StateError('Backup exceeds the 50 MB import limit. Export and remove large attachments first.');
  if (
    await confirm(
      c,
      'Export workspace?',
      'The readable backup includes your notes, attachments and any student card. Choose a private destination.'
    ) && c.mounted
  ) await saveBytes(c, 'marginbell-${dayLabel(DateTime.now())}.json', Uint8List.fromList(data));
}
Future<void> restore(BuildContext c, Store s) async {
  final p = await pickSmall(['json'], limit: 50*1024*1024);
  if (p == null) return;
  final records = decodeBackup(utf8.decode(p.bytes!));
  if (
    !c.mounted || !await confirm(
      c,
      'Import ${records.length} records?',
      'Matching records will be replaced. Other items stay in your workspace. Device privacy and notification settings stay under your control.'
    )
  ) return;
  final incoming = records.where((r) => r['kind'] != 'settings').toList();
  if (!s.guest && incoming.length>490) throw const FormatException('Cloud import supports up to 490 items in one batch.');
  final batch = s.guest?null: FirebaseFirestore.instance.batch();
  for (final r in incoming) {
    if (!s.guest && (r['kind'] != 'id' || s.prefs['idSync'] == true))batch!.set(s.remote.doc(r['id']), r);
  }
  await s.db.transaction(
    (txn) async {
      for (final r in incoming.where((r) => s.guest || r['kind'] == 'id')) {
        await txn.insert(
          'records',
          {'owner': s.owner, 'id': r['id'], 'body': jsonEncode(r)},
          conflictAlgorithm: ConflictAlgorithm.replace
        );
      }
      final settings = records.where((r) => r['kind'] == 'settings').firstOrNull;
      if (settings != null) {
        final prefs = {
          ...s.prefs,
          'kind': 'settings',
          'id': 'settings',
          if (settings['theme'] != null)'theme': settings['theme'],
          if (settings['accent'] != null)'accent': settings['accent']
        };
        await txn.insert(
          'records',
          {'owner': s.owner, 'id': 'settings', 'body': jsonEncode(prefs)},
          conflictAlgorithm: ConflictAlgorithm.replace
        );
      }
    }
  );
  if (batch != null)unawaited(batch.commit().catchError((Object e) {
    s.report(e);
  }));
  await s.enter(s.owner!);
  if (c.mounted)toast(c, 'Workspace imported.');
}
Future<void> eraseAccount(BuildContext c, Store s) async {
  if (
    !await confirm(
      c,
      s.guest?'Erase guest workspace?': 'Delete account?',
      s.guest?'This removes all guest records from this device.': 'This permanently removes your cloud workspace and account. Reauthentication and internet access are required.'
    )
  ) return;
  final owner = s.owner!;
  if (!s.guest) {
    final user = FirebaseAuth.instance.currentUser!;
    if (user.providerData.any((p) => p.providerId == 'password')) {
      if (!c.mounted) return;
      String password = '';
      final ok = await showDialog<bool>(
        context: c,
        builder: (c) => AlertDialog(
          title: const Text('Confirm password'),
          content: TextField(obscureText: true, onChanged: (v) => password = v),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete account'))
          ]
        )
      );
      if (ok != true) return;
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: password));
    }else {
      final acct = await GoogleSignIn().signIn();
      if (acct == null) return;
      final token = await acct.authentication;
      await user.reauthenticateWithCredential(GoogleAuthProvider.credential(accessToken: token.accessToken, idToken: token.idToken));
    }
    while (true) {
      final docs = await s.remote.limit(400).get(const GetOptions(source: Source.server));
      if (docs.docs.isEmpty)break;
      final b = FirebaseFirestore.instance.batch();
      for (final doc in docs.docs) {
        b.delete(doc.reference);
      }await b.commit();
    }
    await FirebaseFirestore.instance.collection('users').doc(owner).delete();
    await user.delete();
  }
  await s.db.delete('records', where: 'owner=?', whereArgs: [owner]);
  await s.signout();
}
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    p = s.prefs;
    return page(
      'Settings',
      [
        titleLine('Appearance'),
        select<String>(
          'Theme',
          p['theme'] ?? 'system',
          const {'system': 'Follow system', 'light': 'Light', 'dark': 'Dark'},
          (v) => run(c, () => s.setting('theme', v))
        ),
        tile(
          'Accent color',
          icon: Icons.palette_outlined,
          tap: () => go(
            c,
            Editor(
              'Accent color',
              {'accent': p['accent'] ?? palette.first},
              (c, d, f) => [colorPicker(d, 'accent', f)],
              (c, d) => s.setting('accent', d['accent'])
            )
          )
        ),
        titleLine('Workspace'),
        tile('Pin home-screen widget', sub: 'Next class and upcoming deadline',
          icon: Icons.widgets_outlined, tap: () => run(c, () => MarginbellWidget.pin(c))),
        Text(s.guest ? 'Guest · on this device' : FirebaseAuth.instance.currentUser?.email ?? 'Signed in'),
        if (!s.guest) Text(s.awaitingUpload ? 'Changes waiting to sync' :
            s.fromCache ? 'Showing cached coursework' : 'Coursework synced'),
        SwitchListTile(
          title: const Text('Task notifications'),
          value: p['notify'] != false,
          onChanged: (v) => run(
            c,
            () async {
              if (v && !await s.permission()) throw StateError('Allow notifications in Android settings.');
              await s.setting('notify', v);
            }
          )
        ),
        if (!s.guest)SwitchListTile(
          title: const Text('Sync student card'),
          subtitle: const Text('Includes the card photo and school logo'),
          value: p['idSync'] == true,
          onChanged: (v) => busyAction(c, () => idSync(c, s, v))
        ),
        tile('Student ID studio', icon: Icons.badge_outlined, tap: () => go(c, const IdStudio())),
        tile('Back up workspace', icon: Icons.file_download_outlined, tap: () => busyAction(c, () => backup(c, s))),
        tile('Restore backup', icon: Icons.restore, tap: () => busyAction(c, () => restore(c, s))),
        tile('Marginbell Plus', sub: 'Plan preview', icon: Icons.layers_outlined, tap: () => go(c, const Premium())),
        tile(s.guest?'Leave guest mode': 'Sign out', icon: Icons.logout, tap: () => run(c, s.signout)),
        tile(
          s.guest?'Erase guest workspace': 'Delete account',
          icon: Icons.delete_outline,
          tap: () => busyAction(c, () => eraseAccount(c, s))
        )
      ]
    );
  }
}
class Premium extends StatelessWidget {
  const Premium({super.key});
  @override Widget build(BuildContext c) => page(
    'Marginbell Plus',
    [
      titleLine('A little more room'),
      const Text(
        'Concept preview · no purchase or subscription. Courses and signed-in sync are available in this build.'
      ),
      tile('Unlimited courses', icon: Icons.school_outlined),
      tile('Extra themes', icon: Icons.palette_outlined),
      tile('Cloud sync', icon: Icons.cloud_outlined),
      tile('Family sharing', icon: Icons.group_outlined)
    ]
  );
}
