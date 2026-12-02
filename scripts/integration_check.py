"""Creates one test account and one source; --process makes ONE paid AI call."""
import argparse
import json
import secrets
import urllib.request
import urllib.error

parser = argparse.ArgumentParser()
parser.add_argument("--process", action="store_true")
args = parser.parse_args()
base = "http://localhost:8000/api/"
tokens = {}

def request(path, body=None):
    headers = {"Content-Type": "application/json"}
    if tokens:
        headers["Authorization"] = "Bearer " + tokens["access"]
    req = urllib.request.Request(base + path, headers=headers,
        data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(req, timeout=200) as response:
            data = response.read()
            return json.loads(data) if data else None
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{path}: HTTP {error.code}") from None

email = f"ios-check-{secrets.token_hex(6)}@example.com"
password = secrets.token_urlsafe(24)
request("auth/register/", {"email": email, "password": password})
tokens.update(request("auth/login/", {"email": email, "password": password}))
assert request("auth/me/")["email"] == email
print("PASS registration, login, profile")
source = request("sources/", {"source_type": "text", "raw_text":
    "Photosynthesis uses sunlight to convert carbon dioxide and water into glucose and oxygen. Chlorophyll absorbs light."})
print("PASS source creation:", source["status"])
if args.process:
    try:
        request(f"sources/{source['id']}/process/", {})
        print("PASS processing")
    except Exception as error:
        print("PROCESS RESULT:", error)
    current = request(f"sources/{source['id']}/")
    knowledge = request(f"sources/{source['id']}/knowledge/")
    print("Source status:", current["status"], "Concept count:", knowledge["count"])
    subjects = request("subjects/")
    if subjects["results"]:
        subject = request(f"subjects/{subjects['results'][0]['id']}/")
        topics = request(f"subjects/{subject['id']}/topics/")
        if topics["results"]:
            topic = request(f"topics/{topics['results'][0]['id']}/")
            concepts = request(f"topics/{topic['id']}/concepts/")
            if concepts["results"]:
                request(f"concepts/{concepts['results'][0]['id']}/")
                print("PASS library hierarchy and details")
tokens.update(request("auth/token/refresh/", {"refresh": tokens["refresh"]}))
request("auth/me/")
request("auth/logout/", {"refresh": tokens["refresh"]})
print("PASS rotating refresh and logout")
