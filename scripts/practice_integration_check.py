"""Run with the backend venv Python from its root. No paid AI calls.
Example: cd '../Revio Backend' && .venv/bin/python '../Revio IOS/scripts/practice_integration_check.py'
Runs the real Swift client against Django/ PostgreSQL on a private local WSGI server.
Only the disposable user's records are created, time-controlled, and removed.
"""
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import sys
from threading import Thread
from datetime import timedelta
from unittest.mock import patch
from wsgiref.simple_server import make_server, WSGIRequestHandler

repo = Path(__file__).resolve().parents[1]
backend = Path(os.environ.get('REVIO_BACKEND_ROOT', str(repo.parent / 'Revio Backend')))
sys.path.insert(0, str(backend))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
import django
django.setup()
from django.conf import settings
from django.core.wsgi import get_wsgi_application
from django.db import connections
from django.utils import timezone
from exercises.tests.test_practice import fixtures, ai_result
from knowledge.models import Concept
from exercises.models import Exercise
from recalls.models import RecallState
from recalls.services.scheduler import schedule
from users.models import User

repo = Path(__file__).resolve().parents[1]
class QuietHandler(WSGIRequestHandler):
    def log_message(self, *args):
        pass

user = None
try:
    email = f'ios-step4-{secrets.token_hex(8)}@example.invalid'
    password = secrets.token_urlsafe(32)
    user = User.objects.create_user(email, password=password)
    source, subject, topic, concept, exercises = fixtures(user)
    source.status = 'completed'
    source.knowledge_generated = True
    source.exercise_status = 'completed'
    source.save()
    due = Concept.objects.create(topic=topic, title='Disposable due concept', explanation='A test concept')
    template = exercises['multiple_choice']
    Exercise.objects.create(concept=due, exercise_type=template.exercise_type, question=template.question,
        content=template.content, correct_answer=template.correct_answer, explanation=template.explanation, difficulty=template.difficulty)
    values, _ = schedule(None, 'again', timezone.now() - timedelta(days=1))
    RecallState.objects.create(concept=due, **values, review_count=1, last_rating='again')
    with patch.object(settings, 'ALLOWED_HOSTS', ['127.0.0.1', 'localhost']), patch('exercises.services.evaluation.evaluate_recall', return_value=ai_result()):
        server = make_server('127.0.0.1', 0, get_wsgi_application(), handler_class=QuietHandler)
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with tempfile.TemporaryDirectory(prefix='revio-live-') as folder:
                fixture = Path(folder) / 'fixture.json'
                fixture.write_text(json.dumps(dict(origin=f'http://127.0.0.1:{server.server_port}', email=email, password=password,
                    source=str(source.pk), subject=str(subject.pk), topic=str(topic.pk), concept=str(concept.pk), dueConcept=str(due.pk))))
                fixture.chmod(0o600)
                env = dict(os.environ, REVIO_LIVE_FIXTURE=str(fixture))
                result = subprocess.run(['swift', 'test', '--scratch-path', '/tmp/revio-step4-swift', '--filter', 'LiveLearningTests'], cwd=repo, env=env)
                if result.returncode:
                    raise SystemExit(result.returncode)
        finally:
            server.shutdown()
            thread.join(timeout=10)
            server.server_close()
    print('PASS: Swift client + actual Django/PostgreSQL lifecycle; active recall evaluator mocked; zero paid AI calls.')
finally:
    if user is not None:
        user.delete()
        print('Disposable integration user and learning records removed.')
    connections.close_all()
