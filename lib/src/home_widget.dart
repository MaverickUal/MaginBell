part of '../main.dart';

/// Only content displayed on the launcher is mirrored in Android's private prefs.
class MarginbellWidget {
  static const channel = MethodChannel('app.marginbell.organizer/home_widget');
  String? previous;

  Future<void> refresh(Store store) async {
    final active = store.owner != null;
    final payload = jsonEncode({
      'active': active,
      'owner': store.owner,
      'classes': [
        if (active) for (final row in store.of('class'))
          {'name': store.courseName(row['course']), 'room': row['room'] ?? '',
           'days': row['days'], 'start': row['start']},
      ],
      'tasks': [
        if (active) for (final row in store.of('task'))
          if (row['done'] != true && row['due'] is int)
            {'id': row['id'], 'name': row['title'], 'due': row['due']},
      ],
    });
    unawaited(reconcile(store));
    if (payload == previous) return;
    previous = payload;
    try {
      await channel.invokeMethod<void>('update', payload);
    } on PlatformException catch (error) {
      if (previous == payload) previous = null;
      debugPrint('Widget update: ${error.message}');
    } on MissingPluginException {
      if (previous == payload) previous = null;
    }
  }

  final Set<String> inFlight = {};
  bool checking = false;
  bool again = false;

  void attach(Store store) {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'resume') await reconcile(store);
    });
  }

  Future<void> reconcile(Store store) async {
    if (checking) { again = true; return; }
    final owner = store.owner;
    if (owner == null || store.loading || store.closed) return;
    checking = true;
    try {
      final ids = await channel.invokeListMethod<String>('pending', owner) ?? [];
      if (store.owner != owner || store.closed) return;
      for (final id in ids) {
        final row = store.rows[id];
        if (row == null && !store.guest && store.fromCache) continue;
        final key = '$owner/$id';
        if (inFlight.add(key)) {
          unawaited(_apply(store, owner, id, key, row));
        }
      }
    } on MissingPluginException {
      // Flutter widget tests have no Android engine.
    } on PlatformException catch (error) {
      debugPrint('Widget actions: ${error.message}');
    } finally {
      checking = false;
      if (again) { again = false; unawaited(reconcile(store)); }
    }
  }

  Future<void> _apply(Store store, String owner, String id, String key, RowData? row) async {
    try {
      if (store.owner != owner || store.closed) return;
      if (row != null && row['kind'] == 'task' && row['done'] != true) {
        if (store.guest) {
          await store.put({...row, 'done': true});
        } else {
          // Update a single field; a concurrent edit to the title or deadline survives.
          await store.remote.doc(id).update({'done': true});
        }
      }
      await channel.invokeMethod<void>('ack', {'owner': owner, 'id': id});
    } catch (error) {
      // A later snapshot or resume retries an unacknowledged action.
      debugPrint('Widget completion: $error');
    } finally {
      inFlight.remove(key);
    }
  }

  static Future<void> pin(BuildContext context) async {
    final requested = await channel.invokeMethod<bool>('pin') ?? false;
    if (!requested && context.mounted) {
      await showDialog<void>(context: context, builder: (dialog) => AlertDialog(
        title: const Text('Add the Marginbell widget'),
        content: const Text('Long-press an empty spot on your Android home screen. Choose Widgets, find Marginbell, then drag Next up onto the screen.'),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Got it'))],
      ));
    }
  }
}
