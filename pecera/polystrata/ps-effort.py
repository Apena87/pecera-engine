# Same greedy coding request at two reasoning efforts, to see what effort does to PolyStrata's speed.
import json, time, urllib.request
q = 'Write a Python function that parses an ISO 8601 duration like P3DT4H5M into seconds, with tests.'
for eff in ('medium', 'high'):
    b = json.dumps({'model': 'x', 'messages': [{'role': 'user', 'content': q}], 'temperature': 0, 'max_tokens': 1500,
                    'reasoning_effort': eff}).encode()
    t = time.time()
    r = json.loads(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:9310/v1/chat/completions', b,
                                                                 {'Content-Type': 'application/json'}), timeout=600).read())
    dt = time.time() - t
    n = r['usage']['completion_tokens']
    print(eff, n, 'tokens', round(dt, 1), 's', round(n / dt, 1), 't/s', flush=True)
