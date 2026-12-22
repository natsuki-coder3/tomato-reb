"""Inspeciona apenas a resposta pública das categorias, sem autenticação."""
import collections
import json
import urllib.request

request = urllib.request.Request('https://prod-api.tomatoanimes.com/v2/content/categories',
                                 headers={'User-Agent': 'Tomato-iOS-research'})
with urllib.request.urlopen(request, timeout=20) as response:
    body = json.load(response)
categories = body.get('categories')
print('Envelope:', type(body).__name__, sorted(body.keys()))
print('Status:', repr(body.get('status')), 'Message:', repr(body.get('message')))
print('Categories:', type(categories).__name__, len(categories) if isinstance(categories, list) else '?')
if isinstance(categories, list):
    for item in categories[:5]:
        print('Sample:', json.dumps(item, ensure_ascii=True))
    shapes = collections.Counter(tuple(sorted(item)) if isinstance(item, dict) else type(item).__name__
                                 for item in categories)
    print('Shapes:', shapes)
    for key in ('name', 'cape', 'color'):
        print(key, 'value types:', collections.Counter(type(item.get(key)).__name__ for item in categories if isinstance(item, dict)))
