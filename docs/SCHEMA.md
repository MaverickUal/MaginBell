# Schema and ownership

Schema version 1. Each academic record has a string id and kind. UUIDs are generated offline, so a record can be created without asking a server for an ID. The student card and device settings use fixed IDs. References are IDs in the same workspace.

| Model | Representation | Fields and invariants |
|---|---|---|
| User | Firebase Auth account and users/{uid} | uid from path, email, displayName (nullable). Passwords are handled by Firebase Auth. Guest is a local owner key. |
| Course | kind=course | id, name, code, instructor, room, color (opaque ARGB integer). Name is required. |
| Task | kind=task | id, course (Course ID), title, description, due (Unix epoch milliseconds), priority (Low/Normal/High), type (Task/Exam), done, subs[], reminders[] (minutes before due). |
| SubTask | embedded in Task.subs | id, title, done. Completing the final checklist item completes the task. Manual task completion can override the checklist. |
| ClassSchedule | kind=class | id, course, room, start, end (minutes after local midnight), days[] (Monday=1 through Sunday=7). Start is earlier than end and at least one weekday is required. |
| Folder | kind=folder | id, course, name. One folder level beneath each course. |
| Note / material | kind=note | id, folder, title, type (Note/Link/Image/PDF). Note uses blocks[] with id, text and style. Link uses url. Image/PDF use filename and data (base64). |
| FlashcardSet | kind=set | id, folder, title, cards[]. At least one card. |
| Flashcard | embedded in FlashcardSet.cards | id, front, back, known (false = still learning). |
| IDCard | kind=id, id=id | name, number, program, school, valid (ISO local date), template (Campus/Fieldwork/Folio), optional photo (base64). Local unless opted in. |
| Settings | kind=settings, id=settings | theme (system/light/dark, default system), accent (ARGB), notify (default true), idSync (default false). Device-local per workspace. |

## SQLite

```sql
CREATE TABLE records (
  owner TEXT, id TEXT, body TEXT,
  PRIMARY KEY (owner, id)
);
CREATE TABLE flags (key TEXT PRIMARY KEY, value TEXT);
```

Guest records use owner = 'guest'. Signed-in settings and card copies use the Firebase UID. The app never queries guest rows while displaying a signed-in workspace. The flags table carries installation-wide onboarding completion and whether guest mode was last selected. An empty workspace is valid.

## Firestore

```text
users/{uid}                         profile
users/{uid}/records/{UUID}           course, task, class, folder, note or set
users/{uid}/records/id               optional synced reference card
```

The snapshot query reads only the active user's records collection. Firebase rules compare request.auth.uid with the UID in the path. A signed-in user's ordinary academic records use Firestore's persistent Android cache and write queue. Files are embedded in their parent document. Flashcard and checklist updates replace their parent document.

Course removal visits all loaded child tasks, meetings and folders plus folder descendants. Folder removal visits its notes and sets. Account deletion reauthenticates the user, reads server records in batches, deletes the profile, deletes the Firebase Auth account, and removes this installation's local rows for that UID. Copies explicitly exported to files are independent.

## Backup envelope

```json
{
  "app": "marginbell",
  "version": 1,
  "records": [
    {"kind":"course","id":"edp","name":"Event Driven Programming","code":"EDP","instructor":"","room":"Lab 2","color":4282991506},
    {"kind":"folder","id":"labs","course":"edp","name":"Lab notes"}
  ]
}
```

Import checks reserved IDs, unique IDs, course/folder references, timestamps, supported styles and attachment sizes before writing. It merges with the current workspace, preserving IDs. Firebase credentials and passwords are never part of the envelope.
