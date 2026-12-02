# Revio iOS authentication test

This initial project is just for testing authentication functionality with the Django REST Framework backend. The interface is intentionally basic; visual styling and Google/Apple sign-in will be added later.

Open `Revio.xcodeproj`, select the Revio scheme and an iOS Simulator, then run.
The app uses the existing Django backend in `../Revio Backend` without changing it.

Start the backend using its README (database running, dependencies installed, migrations applied):

```sh
cd '../Revio Backend'
source .venv/bin/activate
python manage.py runserver
```

The app defaults to `http://localhost:8000`. Enter only the server origin, without `/api`.
On a physical iPhone, use your Mac's LAN address instead, run Django with
`python manage.py runserver 0.0.0.0:8000`, and include that address in the backend's
`DJANGO_ALLOWED_HOSTS`. Both devices must be on the same network. Allow local network
access when prompted. Use HTTPS for a hosted server.

## Manual checks

1. Create an account with an email and password. Django validation errors appear in the form.
2. Sign in. The app obtains JWT tokens, calls `/api/auth/me/`, and displays the account email.
3. Switch between Home, Library, Practice, and Profile; each page contains its tab name.
4. Tap **Check session** to call the protected profile API. Expired access tokens trigger a refresh and one retry.
5. Tap **Refresh token** to explicitly test rotating both JWT tokens, followed by a profile request.
6. Relaunch the app to check restoration from Keychain.
7. Tap **Sign out** to refresh the access token, blacklist the current refresh token through Django, and remove local tokens. If the server is unreachable, the error is shown and sign-out can be retried.
8. Try a wrong password and duplicate registration to check backend error messages.

Tokens are stored in Keychain per server URL; passwords are never persisted.
All session operations are serialized by disabling controls while requests run.
Google and Apple sign-in are deferred. The interface uses standard SwiftUI controls.
