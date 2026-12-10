part of '../main.dart';

class Study extends StatelessWidget {
  const Study({super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c);
    return page(
      'Study library',
      [
        if (s.of('course').isEmpty)empty('Add a course to organize your study materials.'),
        for (final course in s.of('course'))...[
          ListTile(leading: Icon(subjectIcons[course['icon']] ?? Icons.folder_outlined, color: s.courseColor(course['id'])), title: Text(course['name']), onTap: () => go(c, CourseDetail(course['id']))),
          ...s.of('folder').where((r) => r['course'] == course['id']).map((r) => folderTile(c, r)),
          TextButton.icon(
            onPressed: () => folderEditor(c, course['id']),
            icon: const Icon(Icons.create_new_folder_outlined),
            label: const Text('Add folder')
          )
        ]
      ],
      actions: [
        IconButton(
          tooltip: 'Manage courses',
          onPressed: () => go(c, const Courses()),
          icon: const Icon(Icons.school_outlined)
        )
      ]
    );
  }
}
const subjectIcons = <String, IconData>{
  'Folder': Icons.folder_outlined, 'Book': Icons.menu_book,
  'Code': Icons.code, 'Science': Icons.science_outlined,
  'Math': Icons.calculate_outlined, 'Art': Icons.palette_outlined,
  'Language': Icons.translate, 'Music': Icons.music_note_outlined,
};

Widget subjectIconPicker(RowData draft, VoidCallback refresh) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    titleLine('Icon'),
    Wrap(spacing: 8, runSpacing: 4, children: [
      for (final entry in subjectIcons.entries)
        ChoiceChip(
          avatar: Icon(entry.value, size: 18),
          label: Text(entry.key),
          selected: (draft['icon'] ?? 'Folder') == entry.key,
          onSelected: (_) { draft['icon'] = entry.key; refresh(); },
        ),
    ]),
  ],
);

Future<void> folderEditor(BuildContext c, String course, [RowData? r]) => go(
  c,
  Editor(
    'Study folder',
    r ?? {'id': newId(), 'kind': 'folder', 'course': course},
    (c, d, f) => [field(d, 'name', 'Folder name', required: true), subjectIconPicker(d, f)],
    (c, d) => Scope.of(c).put(d)
  )
);
Widget folderTile(BuildContext c, RowData f) => tile(f['name'], icon: subjectIcons[f['icon']] ?? Icons.folder_outlined, color: Scope.of(c).courseColor(f['course']), tap: () => go(c, FolderPage(f['id'])));
class FolderPage extends StatelessWidget {
  final String id;
  const FolderPage(this.id, {super.key});
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    r = s.rows[id];
    if (r == null) return page('Folder', [empty('This folder has been removed.')]);
    final items = s.rows.values.where((r) => r['folder'] == id);
    return page(
      r['name'],
      [
        if (items.isEmpty)empty('Add a note, attachment, link, or flashcard set.'),
        for (final item in items)tile(
          item['title'],
          sub: item['kind'] == 'set'?'Flashcards': item['type'],
          icon: item['kind'] == 'set'?Icons.style_outlined: Icons.description_outlined,
          tap: () => go(c, item['kind'] == 'set'?Deck(item['id']): MaterialPageView(item['id']))
        ),
        TextButton.icon(
          onPressed: () => noteEditor(c, id),
          icon: const Icon(Icons.note_add_outlined),
          label: const Text('Add material')
        ),
        TextButton.icon(
          onPressed: () => deckEditor(c, id),
          icon: const Icon(Icons.add_card_outlined),
          label: const Text('Add flashcard set')
        )
      ],
      actions: [
        IconButton(
          tooltip: 'Edit folder',
          onPressed: () => folderEditor(c, r['course'], r),
          icon: const Icon(Icons.edit_outlined)
        ),
        removeButton(c, r)
      ]
    );
  }
}
Future<PlatformFile?> pickSmall(List<String> types, {int limit = 600*1024}) async {
  final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: types, withData: false);
  if (result == null) return null;
  final file = result.files.single;
  if (file.size>limit) throw FormatException('Choose a file under ${limit~/1024} KB.');
  final bytes = await File(file.path!).readAsBytes();
  if (bytes.length>limit) throw const FormatException('File exceeds the limit.');
  return PlatformFile(name: file.name, size: bytes.length, bytes: bytes);
}
Future<void> saveBytes(BuildContext c, String name, Uint8List bytes) async {
  final path = await FilePicker.platform.saveFile(dialogTitle: 'Save a copy', fileName: name, bytes: bytes);
  if (path != null && c.mounted)toast(c, 'Saved $name');
}
Future<void> noteEditor(BuildContext c, String folder, [RowData? row]) => go(
  c,
  Editor(
    'Study material',
    row ?? {
      'kind': 'note',
      'id': newId(),
      'folder': folder,
      'type': 'Note',
      'blocks': [{'id': newId(), 'text': '', 'style': 'Body'}]
    },
    (c, d, f) => [
      field(d, 'title', 'Title', required: true),
      select<String>(
        'Material type',
        d['type'],
        {for (final n in ['Note', 'Link', 'Image', 'PDF'])n: n},
        (v) {
          d['type'] = v;
          d['blocks'] ??= [{'id': newId(), 'text': '', 'style': 'Body'}];
          d.remove('data');
          d.remove('filename');
          f();
        }
      ),
      if (d['type'] == 'Link')field(d, 'url', 'Web address', required: true),
      if (d['type'] == 'Note')...[
        for (final b in d['blocks'])Card(
          key: ValueKey(b['id']),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                select<String>(
                  'Paragraph style',
                  b['style'],
                  {for (final v in ['Body', 'Heading', 'Bold', 'Italic', 'Bullet'])v: v},
                  (v) {
                    b['style'] = v;
                    f();
                  }
                ),
                const SizedBox(height: 8),
                field(b, 'text', 'Paragraph', lines: 3, required: true),
                TextButton(
                  onPressed: () {
                    d['blocks'].remove(b);
                    f();
                  },
                  child: const Text('Remove paragraph')
                )
              ]
            )
          )
        ),
        TextButton(
          onPressed: () {
            d['blocks'].add({'id': newId(), 'text': '', 'style': 'Body'});
            f();
          },
          child: const Text('Add paragraph')
        )
      ],
      if (['Image', 'PDF'].contains(d['type']))tile(
        d['filename'] ?? 'Choose attachment',
        sub: 'Up to 600 KB per file',
        icon: Icons.attach_file,
        tap: () => run(
          c,
          () async {
            final p = await pickSmall(d['type'] == 'Image'?['png', 'jpg', 'jpeg']: ['pdf']);
            if (p != null) {
              d['data'] = base64Encode(p.bytes!);
              d['filename'] = p.name;
              f();
            }
          }
        )
      )
    ],
    (c, d) async {
      if (d['type'] == 'Link') {
        final uri = Uri.tryParse((d['url'] ?? '').trim());
        if (uri == null || !['https', 'http'].contains(uri.scheme) || uri.host.isEmpty) throw const FormatException('Enter a complete https:// or http:// address.');
      }
      if (d['type'] == 'Note' && (d['blocks'] as List).isEmpty) throw const FormatException('Add a paragraph.');
      if (['Image', 'PDF'].contains(d['type']) && d['data'] == null) throw const FormatException('Choose an attachment.');
      await Scope.of(c).put(d);
    }
  )
);
class MaterialPageView extends StatelessWidget {
  final String id;
  const MaterialPageView(this.id, {super.key});
  @override Widget build(BuildContext c) {
    final r = Scope.of(c).rows[id];
    if (r == null) return page('Material', [empty('This material has been removed.')]);
    return page(
      r['title'],
      [
        if (r['type'] == 'Note')for (final b in r['blocks'])Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SelectableText(
            '${b['style']=='Bullet'?'• ':''}${b['text']}',
            style: TextStyle(
              fontSize: b['style'] == 'Heading'?23: 17,
              fontWeight: ['Bold', 'Heading'].contains(b['style'])?FontWeight.bold: FontWeight.normal,
              fontStyle: b['style'] == 'Italic'?FontStyle.italic: FontStyle.normal
            )
          )
        ),
        if (r['type'] == 'Link')tile(
          r['url'],
          icon: Icons.open_in_browser,
          tap: () => run(
            c,
            () async {
              if (!await launchUrl(Uri.parse(r['url']), mode: LaunchMode.externalApplication)) throw StateError('No browser is available.');
            }
          )
        ),
        if (r['type'] == 'Image')Image.memory(
          base64Decode(r['data']),
          semanticLabel: r['title'],
          errorBuilder: (_, __, ___) => empty('This image could not be decoded.')
        ),
        if (r['type'] == 'PDF')tile(r['filename'], sub: 'Open PDF', icon: Icons.picture_as_pdf_outlined, tap: () => go(c, PdfReader(r))),
        if (r['data'] != null)TextButton(
          onPressed: () => run(c, () => saveBytes(c, r['filename'], base64Decode(r['data']))),
          child: const Text('Export attachment')
        )
      ],
      actions: [
        IconButton(
          tooltip: 'Edit material',
          onPressed: () => noteEditor(c, r['folder'], r),
          icon: const Icon(Icons.edit_outlined)
        ),
        removeButton(c, r)
      ]
    );
  }
}
class PdfReader extends StatefulWidget {
  final RowData data;
  const PdfReader(this.data, {super.key});
  @override State<PdfReader> createState() => _PdfReaderState();
}
class _PdfReaderState extends State<PdfReader> {
  late final controller = PdfControllerPinch(document: PdfDocument.openData(base64Decode(widget.data['data'])));
  @override void dispose() {
    controller.dispose();
    super.dispose();
  }
  @override Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(widget.data['title'])),
    body: PdfViewPinch(
      controller: controller,
      builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
        errorBuilder: (_, e) => Center(child: Text('Could not open PDF: $e'))
      )
    )
  );
}
Future<void> deckEditor(BuildContext c, String folder, [RowData? row]) => go(
  c,
  Editor(
    'Flashcard set',
    row ?? {
      'kind': 'set',
      'id': newId(),
      'folder': folder,
      'cards': [{'id': newId(), 'front': '', 'back': '', 'known': false}]
    },
    (c, d, f) => [
      field(d, 'title', 'Set name', required: true),
      for (final card in d['cards'])Card(
        key: ValueKey(card['id']),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              field(card, 'front', 'Question', required: true),
              const SizedBox(height: 12),
              field(card, 'back', 'Answer', required: true),
              TextButton(
                onPressed: () {
                  d['cards'].remove(card);
                  f();
                },
                child: const Text('Remove card')
              )
            ]
          )
        )
      ),
      TextButton(
        onPressed: () {
          d['cards'].add({'id': newId(), 'front': '', 'back': '', 'known': false});
          f();
        },
        child: const Text('Add card')
      )
    ],
    (c, d) async {
      if ((d['cards'] as List).isEmpty) throw const FormatException('Add at least one card.');
      await Scope.of(c).put(d);
    }
  )
);
class Deck extends StatefulWidget {
  final String id;
  const Deck(this.id, {super.key});
  @override State<Deck> createState() => _DeckState();
}
class _DeckState extends State<Deck> {
  int index = 0;
  bool back = false;
  @override Widget build(BuildContext c) {
    final s = Scope.of(c),
    r = s.rows[widget.id];
    if (r == null) return page('Flashcards', [empty('This set has been removed.')]);
    final cards = children(r['cards']);
    if (cards.isEmpty) return page(r['title'], [empty('No cards yet.')]);
    final pos = math.min(index, cards.length-1),
    card = cards[pos];
    void advance() {
      setState(() {
        index = (pos+1)%cards.length;
        back = false;
      });
    }
    Future<void> mark(bool known) async {
      card['known'] = known;
      await s.put({...r, 'cards': cards});
      if (mounted)advance();
    }
    return page(
      r['title'],
      [
        Text('Card ${pos+1} of ${cards.length} · ${cards.where((x)=>x['known']==true).length} known'),
        const SizedBox(height: 24),
        Semantics(
          button: true,
          label: 'Flip flashcard',
          child: InkWell(
            onTap: () => setState(() => back = !back),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: back?math.pi: 0.0),
              duration: const Duration(milliseconds: 270),
              builder: (c, angle, _) {
                final reverse = angle>math.pi/2;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..setEntry(3, 2, .001)..rotateY(reverse?angle-math.pi: angle),
                  child: Card(
                    color: Theme.of(c).colorScheme.primaryContainer,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 220),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        card[reverse?'back': 'front'],
                        textAlign: TextAlign.center,
                        style: Theme.of(c).textTheme.headlineSmall
                      )
                    )
                  )
                );
              }
            )
          )
        ),
        TextButton(onPressed: () => setState(() => back = !back), child: Text(back?'Show question': 'Show answer')),
        FilledButton(onPressed: () => run(c, () => mark(true)), child: const Text('Known')),
        TextButton(onPressed: () => run(c, () => mark(false)), child: const Text('Still learning')),
        TextButton(onPressed: advance, child: const Text('Next card'))
      ],
      actions: [
        IconButton(
          tooltip: 'Edit set',
          onPressed: () => deckEditor(c, r['folder'], r),
          icon: const Icon(Icons.edit_outlined)
        ),
        removeButton(c, r)
      ]
    );
  }
}
