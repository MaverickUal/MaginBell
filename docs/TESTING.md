# Verification and acceptance

## Delivery checks

The preparation environment has Python and SQLite, but no Flutter SDK, Android SDK, emulator, or configured Firebase project. The following checks ran locally: Android XML parsing and resource references, package and Gradle configuration consistency, SQLite schema creation and owner isolation, Dart library-part presence and balanced source delimiters, test source presence, setup script syntax and archive integrity. These checks do not compile Dart.

Flutter analysis, the included Flutter tests, dependency resolution, an Android APK build, and live account/device tests remain unverified. Run the README commands on your development machine. The included GitHub Actions workflow runs the analyzer, test suite and debug build on push or manual dispatch and retains the APK as an artifact. No workflow run or APK is included with this source delivery.

## Automated tests in test/planner_test.dart

- Today, Upcoming, Overdue and Completed boundary behavior.
- Empty, partial and completed checklist progress.
- Recurring classes across weekends and at an exact start time.
- Backup round trip at the schema boundary, orphan references, reserved IDs, duplicate IDs and invalid time fields.
- Opening the course editor from an empty list and displaying a required-name error.

## Device acceptance checklist

Use a test account and fictional student-card details. Record device, Android version, Flutter version and result for each row.

| Feature | Exercise | Expected result |
|---|---|---|
| First launch | Install fresh, enable airplane mode, advance through all three onboarding pages, continue as guest | Empty Home appears. Restart opens the same guest workspace. |
| Course | Create EDP with code, instructor, room and a custom hex color. Edit it, then reopen it | All fields persist. Schedule blocks use the chosen color. |
| Tasks | Create a task due today, one tomorrow, and an overdue exam. Try all filters and sorts | Lists reflect local time, priority and course. Completed tasks leave actionable views. |
| Checklist | Add two steps, complete one and then both. Reopen and edit | Progress moves through 50% and 100%. Completion and checklist survive restart. |
| Reminder | Allow notifications. Set a task for 61 minutes ahead and select 1 hour before. Repeat for the day offset | Android posts a local reminder near the intended time. Test reboot, notification denial, editing the due time, task completion and signing out. Inexact alarm delivery can be delayed. |
| Timetable | Create a Mon/Wed/Fri meeting. Try end before start and no weekdays | Invalid meetings show an error. Valid meeting appears on exactly those days. Home selects the next occurrence, including across weekends. |
| Calendar | Navigate across a month and year boundary. Add a task and exam to the same date | Marked date lists both records and recurring classes for that weekday. |
| Notes | Create a course folder and a note with heading, bold, italic and bullet paragraphs | Formatting and order survive edit, restart and offline reading. |
| Attachments | Pick PNG, JPEG and PDF files below 600 KiB. Try an oversize file and cancel a picker | Valid files display and export. Oversize input gives an error. Cancellation preserves the draft. |
| Links | Enter an invalid address and then an HTTPS link | Invalid address is rejected. Saved link opens the browser. |
| Cards | Create a two-card set, flip both ways, mark known and still learning | Face changes with a flip, status persists and Next wraps through the deck. |
| Student ID | Enter a fictional photo and ID, try all three templates, export PNG | Saved image contains the card area. Before opt-in, no ID document appears in Firestore. |
| ID privacy | Sign in on two devices. Opt in on the first, opt in on the second, then disable on the first | Card sync requires opt-in. Disabling removes the shared copy and keeps the disabling device's local card. |
| Offline account | Sign in online, let data load, switch to airplane mode and edit. Force-stop and reopen, then reconnect | Cached content survives restart. Pending writes reach the account when online. |
| Account isolation | Alternate between guest, account A and account B. Test a direct cross-user read/write in Firebase Rules Playground | Each view shows its owner's workspace. Rules deny cross-owner and unauthenticated access. |
| Backup | Export, erase a test guest workspace, restore, and import the same file again | Course references, attachments and checklists return, matching IDs avoid duplicates. Invalid files leave existing data intact. |
| Delete | Delete a folder, then a course. On a disposable account, reauthenticate and delete account | Descendants disappear. After account deletion the Auth user, Firestore profile and records are gone. |
| Appearance | Follow system, toggle light/dark and change accent. Test narrow phone, landscape, large text and TalkBack | Settings survive restart. Check contrast, scrolling, touch targets, icon labels and date navigation on device. |
| Plus | Open the plan preview | Four proposed benefits are visible. No transaction starts. |

## Future features

1. Spaced repetition with review intervals derived from known/still-learning history.
2. Semester boundaries, holidays, cancelled occurrences and ICS import/export.
3. Stream larger attachments through Firebase Storage with offline download controls.
4. Per-card or per-field conflict handling across simultaneous edits.
5. Home-screen Android widgets and optional family sharing with explicit invitations.
6. Encrypted backup exports and an account deletion backend that can finish cleanup after device interruption.
