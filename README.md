# Revio iOS — source submission and knowledge library

Open `Revio.xcodeproj`, select the Revio scheme and an iOS 26.5+ Simulator, then Run.
The deployment target is unchanged. No additional dependencies are required.

Start the existing backend according to `../Revio Backend/README.md` (PostgreSQL,
migrations and backend AI credentials must be configured):

```sh
cd '../Revio Backend'
source .venv/bin/activate
python manage.py runserver
```

The simulator defaults to `http://localhost:8000`. For physical devices or hosted
builds, set the user-defined build setting `REVIO_API_ORIGIN` on the Revio target.
Use an origin without `/api`, such as `http://192.168.1.10:8000` for local
development or an HTTPS origin for a hosted server. For local device testing, run
Django on `0.0.0.0:8000`, add your Mac's LAN address to Django's allowed hosts,
and allow local network access when prompted.

## Project structure

- `Revio/App/`: entry point, launch and sign-in state, splash, and the tab bar.
- `Revio/Core/Networking/`: authenticated transport, JSON dates, and user-facing error text.
- `Revio/DesignSystem/`: design values, `Styles/`, and `Components/` shared by several features.
- `Revio/Features/<Feature>/`: one folder per feature (Auth, Onboarding, Home, Library, Learning,
  Practice, Recall, Profile, Streak). Larger features split into `Models/`, `Services/`, and
  `Views/`, with smaller pieces in `Views/Components/`.
- `Revio/Resources/`: assets, animations, and fonts.

Xcode follows the `Revio` folder, so new files join the app target automatically.
`Package.swift` lists the non-UI folders that the macOS tests compile; add a new feature's
`Models` and `Services` folders there.

## Library typography

To use General Sans in Library headers, download it from
[Fontshare](https://www.fontshare.com/fonts/general-sans) and copy
`GeneralSans-Bold.otf` and `GeneralSans-Medium.otf` from the download's
`Fonts/OTF` folder into `Revio/Resources/Fonts`. The app uses system fonts for
those styles when the General Sans files are absent.

## Workflow

Sign in or register, then use Library → More options → Generate knowledge
to select study notes or a learning prompt.
Enter text and tap Generate knowledge. Creation automatically starts processing.
The result lists subjects, topics and concepts; tap a concept for its explanation.
Library lists saved subjects, then topics, concepts and explanations.

Lists support pull-to-refresh and Load more. A completed generation refreshes the
Library. On the Generate knowledge screen, use Previous sources to retrieve an
existing source after relaunch. Select a source, then return to the generation
screen to see its status and results. Check status only reads the backend.
Retry processing checks status first and processes only a
pending or failed source. A processing source is never automatically resubmitted.
Use Check status again when a synchronous request is interrupted. Start a new source
explicitly resets the current form.

The Profile tab provides session checking, token refresh and sign out.
Tokens remain in Keychain per server origin. Refresh requests share one in-flight
task. Learning views are discarded on logout or terminal authentication failure.

## Implementation

- `Revio/Core/Networking/AuthService.swift`: extends the existing authenticated transport with
  API paths, bounded timeouts, one refresh/retry and concurrent refresh coordination.
- `Revio/App/ContentView.swift`: preserves authentication. `Revio/App/LearningTabs.swift` installs the tabs.
- `Revio/Features/Learning/Services/KnowledgeService.swift` and `Models/KnowledgeModels.swift`:
  backend response models, source and knowledge services, complete knowledge pagination, same-origin validation for pagination URLs.
- `Revio/Features/Learning/Models/LearnModel.swift`: submission, processing, recovery and result state.
- `Revio/Features/Learning/Views/`: native forms, source history, generated hierarchy,
  paginated library lists and concept details.
- `Package.swift`, `Tests/RevioCoreTests/WorkflowTests.swift`: a macOS XCTest
  harness for shared non-UI app code. No iOS test target existed.
- `scripts/integration_check.py`: explicit live backend smoke test.

Routes used: POST `/api/sources/`, POST `/api/sources/{id}/process/`,
GET `/api/sources/`, GET `/api/sources/{id}/`,
GET `/api/sources/{id}/knowledge/`, GET `/api/subjects/`,
GET `/api/subjects/{id}/topics/`, GET `/api/topics/{id}/concepts/`,
GET `/api/concepts/{id}/`, plus existing authentication routes.
The live smoke test also checks subject and topic detail routes.

Backend serializers and views are authoritative. Knowledge is a DRF page whose
`results` contains flat subject/topic/concept arrays linked by UUIDs. Only fields
needed by this UI are decoded; unused timestamp and provenance fields are ignored.
Current backend statuses are pending, processing, completed and failed. The backend automatically generates exercises after knowledge and exposes
`knowledge_generated` and `exercise_status` independently.

## Verification

```sh
xcodebuild -project Revio.xcodeproj -scheme Revio -sdk iphonesimulator \
  -configuration Debug -derivedDataPath /tmp/revio-build CODE_SIGNING_ALLOWED=NO build
swift test --scratch-path /tmp/revio-tests
```

Mocked tests use URLProtocol and never invoke AI. They cover both source types,
empty validation, authenticated request methods/timeouts, processing, failures,
timeout recovery, duplicate guards, hierarchy decoding, pagination and invalid
authentication. Tests use temporary Keychain accounts and remove them afterward.

Live checks (creates a test account and source):
```sh
python3 scripts/integration_check.py
# Explicitly enables ONE potentially paid AI processing operation:
python3 scripts/integration_check.py --process
```

Verified on December 2, 2026:
- Simulator Debug build succeeded for arm64 and x86_64.
- App installed and launched on the booted iPhone 17 Pro Simulator.
- Existing Django authentication suite: 14 tests passed.
- One live source completed AI processing and returned three concepts. Library
  hierarchy/detail retrieval, registration, login, refresh and logout succeeded.
- No backend code was changed.

The build reports Xcode's App Intents metadata warning because this app has no
AppIntents dependency; there are no Swift compilation warnings.

## Remaining manual checks and limitations

The live API smoke test and Simulator launch do not establish a full UI walkthrough.
Manually sign in, generate one small source, inspect all results, refresh Library,
restart the app, inspect saved knowledge, then log out and confirm content disappears.
Avoid repeating paid generation unnecessarily.

Processing recovery uses explicit status checks and retry actions. Both knowledge
and exercise retries let the backend reject active processing leases with 409 and
recover expired leases. No automatic paid retries occur.

Source creation has no backend idempotency key. If creation itself is interrupted
before an ID arrives, inspect Previous sources before submitting again. Automatic
recovery uses backend source history rather than saving study text locally.
Uploads, URL imports, and final visual styling are outside this step.


## Step 3: interactive practice

Generated knowledge now includes Start Practice when `exercise_status` is completed.
Processing exercises show a status check; pending/failed generation has an explicit
retry that checks the latest status and calls only the exercise generation endpoint.
Knowledge is retained when exercises fail. Concept detail screens in both Learn
and Library offer Practice Concept. No generation request occurs when starting practice.

New files:
- `Revio/Features/Practice/Models/Exercise.swift` and `Services/ExerciseService.swift`:
  typed exercise content decoding, source/concept listing,
  detail retrieval, filters and guarded generation retry.
- `Revio/Features/Practice/Models/PracticeSessionModel.swift`: observable in-memory responses, skips,
  loading/errors, progress, completion, cancellation fencing and logout cleanup.
- `Revio/Features/Practice/Views/`: shared session and source generation recovery views.
  `Components/` contains the countdown, progress, prompt, answer inputs, actions, feedback, and completion views.
- `Tests/RevioCoreTests/PracticeTests.swift`: mocked decoding, pagination, session,
  error recovery, generation retry, auth refresh, rate limit and logout tests.
- `scripts/exercise_integration_check.py`: read-only live checks against existing
  generated content. Run through the backend's manage.py shell. It mints temporary
  local JWTs for existing accounts and does not call AI or alter sources.

Modified AuthService adds a logout notification; KnowledgeService decodes the two
backend generation fields; LearnModel loads existing knowledge even when exercise
generation failed; the Learning views supply both entry points. Package.swift leaves
SwiftUI practice views out of the existing macOS test harness. The existing Xcode
project changes were preserved.

Authenticated routes verified from Django serializers/views:
- GET `/api/sources/{id}/exercises/`
- GET `/api/concepts/{id}/exercises/`
- GET `/api/exercises/{id}/`
- POST `/api/sources/{id}/exercises/generate/` (explicit recovery only)

All pages must load before practice begins (maximum 100 pages / 5,000 exercises).
Pagination failures discard partial results. Invalid content and unknown types remain
visible with a skip option. Retrieval errors never trigger generation. Answers and
skips are temporary and are cleared on exit/logout; completion reports only answered,
skipped and presented totals. Flashcards offer skipping because no reveal endpoint
exists. No evaluation, official attempts, progress, XP or scheduling is implemented.
Status recovery remains manual to avoid unintended repeat AI requests.

Step 3 verification on December 2, 2026:
- Simulator Debug build succeeded; only the existing App Intents metadata warning.
- Final build installed and launched on the iPhone 17 Pro Simulator.
- Swift mocked tests: 15 passed, including the 9 existing workflow regressions.
- Django regression tests: 61 passed (`users`, `ai.tests.test_pipeline`, `exercises.tests`),
  using mocked AI providers.
- Live HTTP checks: 16 existing source exercises covering all four types; concept and
  detail retrieval, filtering, complete pagination, hidden answers and cross-user 404s.
- No paid generation was requested. Live checks establish API compatibility, not a
  complete manual interaction walkthrough. Keyboard, Dynamic Type and full signed-in
  navigation still require manual UI testing. No backend files were changed.

Exercise route compatibility: UUIDs in source/concept exercise, detail and generation
paths are lowercased because Django UUID path converters reject uppercase UUIDs.
A regression test covers Swift request paths against this routing constraint.


## Audit fixes

All eight audit findings have implementations across the iOS and backend repositories.
Source selection now clears unrelated knowledge immediately and fences late responses.
Sign-out clears Keychain/session state immediately and revokes on the server separately;
late login, refresh and authenticated responses cannot restore a cleared session.
The existing source and practice recovery buttons now accept processing sources, with
backend lease checks protecting active requests. Retry is always an explicit user action.
The integration script uses AccessToken directly, avoiding refresh-token DB records.

Backend deployment/configuration instructions, quota defaults and migration behavior
are in `../Revio Backend/README.md` under “Audit reliability and resource protection
updates”. Back up and migrate the backend before using the new quota feature. No
existing application database was migrated during implementation verification.

Audit-fix verification: 112 Django tests (disposable PostgreSQL/mocked AI), 22 Swift
mocked tests, iOS Simulator Debug build, Django system checks and migration drift
checks. Redis-backed DRF throttles were checked across independent processes, and
production configuration was verified to reject a missing REDIS_URL. No live AI
requests or existing application-data writes were made. Full signed-in UI, production
load and crash-recovery storage reconciliation remain manual checks.

## Step 4: persistent practice and recall scheduling

This section supersedes the temporary session behavior described in Step 3.
Django selects and orders exercises, evaluates answers, computes results, and
schedules recalls. No scoring, AI calls, retention calculations, or FSRS algorithm
runs in the app.

- `PracticeModels.swift` contains typed session assignments, attempts, reference answers
  and results; `PracticeService.swift` contains the authenticated services. `PracticeSessionModel.swift` manages the shared
  practice/recall state machine, resumption, immutable submission IDs/payloads,
  timeout reconciliation, pending/failed evaluations, reveal, skip and finalization.
- `Views/PracticeSessionView.swift` and its components handle
  Check → Feedback → Continue, real flashcard reveals/self-assessments, saved-session
  closing, explicit abandonment and backend completion results. Semantic feedback
  colors and existing brand buttons/surfaces come from `RevioDesign.swift`.
- `Features/Recall/` (`Models`, `Services` and `Views`) provides Home, Schedule, subject recall actions, concept state/history, calendar
  counts, selected-date workloads and historical completions. Existing Learn,
  Library, source recovery and concept navigation are reused.
- `AuthService.swift` supports nested JSON request bodies through the existing JWT
  refresh flow and shares per-scope session creation guards. Logout clears learning
  models, creation guards and pending request IDs. `Package.swift` lists the
  core folders and leaves SwiftUI views out of macOS tests.

Integrated routes, verified against the adjacent Django repository:

| Method | Route | Behavior |
| --- | --- | --- |
| POST / GET | `/api/practice/sessions/` | Create scoped practice / paginated history |
| GET | `/api/practice/sessions/{id}/` | Resume or reconcile saved state |
| POST | `/api/practice/sessions/{id}/answer/` | Nested answer, submission UUID, explicit `retry_failed` |
| POST | `/api/practice/sessions/{id}/reveal/`, `skip/` | Reveal flashcard / persist skip |
| POST | `/api/practice/sessions/{id}/complete/`, `abandon/` | Backend results / terminate session |
| GET | `/api/recalls/summary/`, `due/`, `upcoming/`, `schedule/` | Dashboard, paginated states and calendar counts |
| GET | `/api/concepts/{id}/recall/`, `recall/history/` | Concept state and paginated review history |
| POST | `/api/recalls/sessions/` | Idempotent due recall selection; shared practice engine |

Practice creation accepts source, subject, topic and concept scopes. Recall creation
accepts all, subject or concept scopes. Subject/topic exercise-list endpoints do not
exist; those entry points create persistent sessions instead. Concept UUIDs are
lowercased for Django path converters. Answer payloads are exactly `option_id`,
`text`, or `rating` nested inside `answer`; flashcard values are `again`, `hard`,
`good`, and `easy`. Flashcards have null objective scores/correctness. Completed
session accuracy comes only from `objective_accuracy_percentage`.

The app finds an active matching session before creating one and serializes creation
per scope across screens. Answer timeouts trigger a GET before any retry; retries
retain the original submission UUID and answer. Failed AI evaluations need an
explicit retry. Processing evaluations are polled with GET; the explicit stalled
recovery action relies on the backend's processing lease to prevent duplicate paid
work. “Save and close” preserves backend progress; no answers are stored in defaults.

Home and Schedule refresh after completion, foregrounding, timezone changes,
pull-to-refresh and every 30 seconds while active. Calendar requests include the
current `TimeZone.current.identifier` and Gregorian local date boundaries; timestamps
are decoded as UTC instants with fractional/nonfractional ISO 8601 support. Only due
recalls expose available actions; Django enforces eligibility again on creation.

### Repeatable verification

```sh
swift test --scratch-path /tmp/revio-step4-swift
xcodebuild -project Revio.xcodeproj -scheme Revio -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/revio-step4-derived \
  CODE_SIGNING_ALLOWED=NO build
PYTHONDONTWRITEBYTECODE=1 '../Revio Backend/.venv/bin/python' scripts/practice_integration_check.py
```

The integration harness uses the real Django WSGI application and PostgreSQL, creates
one disposable user with generated fixtures, seeds one **disposable** due recall,
mocks only the active-recall evaluator, and runs `LiveLearningTests` through the real
Swift HTTP client. It checks authentication, existing source retrieval, all four
exercise types, actual feedback/results, session reload, recall creation/completion,
new recall dates, summary/calendar/history, JWT refresh and logout cleanup. It removes
the disposable user's records afterward and uses no paid AI credits. Set
`REVIO_BACKEND_ROOT` if the backend is not at `../Revio Backend`. The live test is
skipped in ordinary unit runs and enabled by this harness.

### Contract limitations

- Practice creation has no idempotency key. An uncertain POST is followed by history
  lookup; the app refuses to blindly create another session for that scope during
  the current login. If no session appears, check server/history before restarting
  the login/app and trying again. Exact cross-device or crash-time creation
  deduplication requires a backend contract change, which was not made here.
- The calendar endpoint contains current scheduled counts only, with no historical
  completed entries or per-day concept list. Selected-date concepts come from
  due/upcoming states; completed rows come from actual `recall_updates` snapshots in
  completed session results. Subject filtering of completions requires a surviving
  current recall state; deleted concepts remain visible in unfiltered history only.
  Old completions without recall snapshots are not invented or backfilled.
- Pagination is bounded to 100 pages and same-origin API links. A limit or malformed
  response reports an error rather than showing an incomplete workload as complete.
- Automated state/network tests and the real-backend Swift lifecycle do not replace
  a signed-in visual walkthrough on multiple iPhone sizes with keyboard, Dynamic
  Type, VoiceOver, process termination and timezone changes. No paid live AI quality
  check was performed. No backend code, migrations, notifications or analytics were
  introduced.

Verified on December 6, 2026: iOS Simulator Debug build succeeded with no introduced
compiler warnings (Xcode still reports its App Intents metadata extraction notice).
The complete Swift suite ran 40 tests: 39 passed, zero failed, and the opt-in live
check was skipped. The separate Django/PostgreSQL lifecycle check passed with its
live test enabled and disposable records removed. Django system checks reported no
issues. The backend repository remained unchanged. No full manual signed-in visual
walkthrough or paid provider-quality run is claimed.

All-recall history compatibility fix: Django's compact session history currently
serializes a missing `scope_id` as the string `"None"`, while session detail/create
use JSON null. The iOS history decoder accepts that exact sentinel only for `all`
scopes; malformed UUIDs on other scopes still fail validation. Regression coverage
now includes an existing all-recall session on Home and resuming it without a second
creation request. Verification: 40 Swift tests passed, one opt-in live test skipped;
the expanded live Django lifecycle passed separately, and the simulator build passed.

## Background exercises

After the four basic exercise types are ready, the backend adds matching, ordering,
select-all and multi-blank exercises in a background job. While
`additional_exercises_pending` is true, the generation screen shows “Adding more
exercises…” and reads the source every five seconds; practice stays available. The
check stops when the job finishes or the screen closes, then Home and Library reload.
“Generate more exercises” appears only when `can_generate_more_exercises` is true,
which is the fallback when the job could not finish. The app never starts the job.

- An answer whose evaluation failed offers Skip as well as retry. Pending, processing
  and completed answers still cannot be skipped.
- Sessions keep their original exercises. Choosing a newer exercise from Home while its
  concept has an unfinished session continues that session.

## Progress and streaks

The backend owns XP and streaks; see `docs/practice.md` (XP) and `docs/streaks.md` there.

- GET `/api/progress/` gives the XP total on Home and Profile.
- Sessions name their bonus question in `bonus_exercise_id`. The app adds up XP itself only
  while a session is open; afterwards it shows `results.xp`.
- Completing a session sends the device timezone. `results.streak.extended` decides whether
  the streak celebration appears.
- GET `/api/streak/` and `/api/streak/calendar/` fill the Streak page, one month at a time.
