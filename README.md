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

The app defaults to `http://localhost:8000`. Enter only the origin, without `/api`.
For an iPhone, use your Mac's LAN address, run Django on `0.0.0.0:8000`, and add
that address to Django's allowed hosts. Allow local network access when prompted.
Use HTTPS for a hosted server.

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

- `Revio/AuthService.swift`: extends the existing authenticated transport with
  API paths, bounded timeouts, one refresh/retry and concurrent refresh coordination.
- `Revio/ContentView.swift`: preserves authentication and installs Learn/Library tabs.
- `Revio/KnowledgeService.swift`: backend response models, source and knowledge
  services, complete knowledge pagination, same-origin validation for pagination URLs.
- `Revio/LearnModel.swift`: submission, processing, recovery and result state.
- `Revio/LearningViews.swift`: native forms, source history, generated hierarchy,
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
Current backend statuses are pending, processing, completed and failed. The backend
does not currently generate exercises or expose a separate exercise status.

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

Processing recovery is manual status checking, not background polling. A backend
processing lease abandoned by a crashed worker cannot safely be distinguished from
an active operation through the current serializer; the UI keeps offering status
checks instead of automatically incurring another AI request. Backend request
failures and throttling show a retry message; no automatic paid retry occurs.

Source creation has no backend idempotency key. If creation itself is interrupted
before an ID arrives, inspect Previous sources before submitting again. Automatic
recovery uses backend source history rather than saving study text locally.
No interactive exercises, uploads, URL imports, or final visual styling are included.
