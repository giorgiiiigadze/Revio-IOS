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

## Workflow

Sign in or register, then use Learn to select study notes or a learning prompt.
Enter text and tap Generate knowledge. Creation automatically starts processing.
The result lists subjects, topics and concepts; tap a concept for its explanation.
Library lists saved subjects, then topics, concepts and explanations.

Lists support pull-to-refresh and Load more. A completed generation refreshes the
Library. Learn → Previous sources allows retrieval of an existing source after
relaunch; select a source, then go back to Learn for its status/results. Check status
only reads the backend. Retry processing checks status first and processes only a
pending or failed source. A processing source is never automatically resubmitted.
Use Check status again when a synchronous request is interrupted. Start a new source
explicitly resets the current form.

The existing account header retains session checking, token refresh and sign out.
Tokens remain in Keychain per server origin. Refresh requests share one in-flight
task. Learning views are discarded on logout or terminal authentication failure.

## Implementation

- `Revio/Core/Networking/AuthService.swift`: extends the existing authenticated transport with
  API paths, bounded timeouts, one refresh/retry and concurrent refresh coordination.
- `Revio/App/ContentView.swift`: preserves authentication and installs Learn/Library tabs.
- `Revio/Features/Learning/KnowledgeService.swift`: backend response models, source and knowledge
  services, complete knowledge pagination, same-origin validation for pagination URLs.
- `Revio/Features/Learning/LearnModel.swift`: submission, processing, recovery and result state.
- `Revio/Features/Learning/LearningViews.swift`: native forms, source history, generated hierarchy,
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
- `Revio/Features/Practice/Exercise.swift`: typed exercise content decoding, source/concept listing,
  detail retrieval, filters and guarded generation retry.
- `Revio/Features/Practice/PracticeSessionModel.swift`: observable in-memory responses, skips,
  loading/errors, progress, completion, cancellation fencing and logout cleanup.
- `Revio/Features/Practice/PracticeViews.swift`: shared session, multiple choice, flashcard,
  fill-in-blank, active recall, source generation recovery and completion views.
- `Tests/RevioCoreTests/PracticeTests.swift`: mocked decoding, pagination, session,
  error recovery, generation retry, auth refresh, rate limit and logout tests.
- `scripts/exercise_integration_check.py`: read-only live checks against existing
  generated content. Run through the backend's manage.py shell. It mints temporary
  local JWTs for existing accounts and does not call AI or alter sources.

Modified AuthService adds a logout notification; KnowledgeService decodes the two
backend generation fields; LearnModel loads existing knowledge even when exercise
generation failed; LearningViews supplies both entry points. Package.swift excludes
SwiftUI practice views from the existing macOS test harness. The existing Xcode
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
