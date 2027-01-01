"""Run with the backend's `manage.py shell < this_file`.
Uses existing content and ephemeral JWTs; no AI calls, source writes or passwords.
"""
import json
import urllib.request
import urllib.error
from rest_framework_simplejwt.tokens import AccessToken
from sources.models import SourceMaterial
from django.contrib.auth import get_user_model

base = 'http://127.0.0.1:8000/api/'
source = SourceMaterial.objects.filter(exercise_status='completed', concepts__exercises__isnull=False).first()
assert source, 'No existing generated exercises available'
token = str(AccessToken.for_user(source.user))

def get(path, access=token):
    request = urllib.request.Request(base + path, headers={'Authorization': 'Bearer ' + access})
    with urllib.request.urlopen(request, timeout=10) as response:
        return json.load(response)

def all_pages(path):
    rows = []
    while path:
        page = get(path)
        rows.extend(page['results'])
        next_url = page['next']
        assert not next_url or next_url.startswith(base)
        path = next_url[len(base):] if next_url else None
    return rows

assert get(f'sources/{source.pk}/')['exercise_status'] == 'completed'
rows = all_pages(f'sources/{source.pk}/exercises/')
assert rows
basic_types = {'multiple_choice', 'flashcard', 'fill_in_blank', 'active_recall'}
structured_types = {'matching', 'ordering', 'select_all', 'multi_blank'}
types = {r['exercise_type'] for r in rows}
# Structured exercises are generated later, so a source may not have them yet.
assert basic_types <= types <= basic_types | structured_types
for row in rows:
    assert set(row) == {'id', 'concept_id', 'exercise_type', 'question', 'content', 'difficulty'}
    assert get(f'exercises/{row["id"]}/') == row
    kind, content = row['exercise_type'], row['content']
    if kind in ('multiple_choice', 'select_all'):
        assert set(content) == {'options'} and len(content['options']) == 4
    elif kind == 'fill_in_blank':
        assert set(content) in ({'sentence'}, {'sentence', 'pieces', 'piece_separator'})
        assert content['sentence'].count('{{blank}}') == 1
    elif kind == 'matching':
        assert set(content) == {'left', 'right'} and len(content['left']) == len(content['right']) >= 3
    elif kind == 'ordering':
        assert set(content) == {'items'} and len(content['items']) >= 3
    elif kind == 'multi_blank':
        assert set(content) == {'segments'} and len(content['segments']) >= 3
    else: assert content == {}
concept_id = rows[0]['concept_id']
assert all(r['concept_id'] == concept_id for r in all_pages(f'concepts/{concept_id}/exercises/'))
other = get_user_model().objects.exclude(pk=source.user_id).first()
assert other, 'Need another existing user for isolation check'
other_token = str(AccessToken.for_user(other))
for path in [f'sources/{source.pk}/exercises/', f'concepts/{concept_id}/exercises/', f'exercises/{rows[0]["id"]}/']:
    try:
        get(path, other_token)
        raise AssertionError('Cross-user access allowed')
    except urllib.error.HTTPError as error:
        assert error.code == 404
print(f'PASS live retrieval: {len(rows)} source exercises; {len(types)} exercise types; concept, detail, pagination, hidden answers and cross-user 404 isolation. No generation requested.')
