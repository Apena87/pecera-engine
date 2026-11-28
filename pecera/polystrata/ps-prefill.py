# A Hermes-sized request (about 19k tokens, a fixed system prompt) sent twice, streaming: time to first chunk,
# which fields carry thinking, and whether the second request reuses the first one's prompt.
import json, time, urllib.request, collections
base = 'http://127.0.0.1:9310/v1/chat/completions'
sys_prompt = open(r'C:\Llama\tbench\expert-corpus.txt', encoding='utf-8').read()[:60000]
for q in ('List three facts about rivers.', 'List three facts about mountains.'):
    b = json.dumps({'model': 'inkling-2-mini', 'stream': True, 'max_tokens': 600, 'reasoning_effort': 'medium',
                    'messages': [{'role': 'system', 'content': sys_prompt}, {'role': 'user', 'content': q}]}).encode()
    t0 = time.time(); first = None; keys = collections.Counter()
    with urllib.request.urlopen(urllib.request.Request(base, b, {'Content-Type': 'application/json'}), timeout=900) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith('data: {'):
                continue
            for c in json.loads(line[6:]).get('choices') or []:
                for k, v in (c.get('delta') or {}).items():
                    if v:
                        keys[k] += 1
                        if first is None and k != 'role':
                            first = time.time()
    print(q, '| first chunk after', round((first or time.time()) - t0, 1), 's | total', round(time.time() - t0, 1), 's |', dict(keys), flush=True)
