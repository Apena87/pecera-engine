# Replays the captured Hermes request unchanged (non-streaming, 16 tokens) against PolyStrata on 9312.
import json, time, urllib.request
d = json.load(open(r'C:\Llama\tbench\captured\001.json', encoding='utf-8'))
d.update(stream=False, max_tokens=16); d.pop('stream_options', None)
t = time.time()
try:
    r = json.loads(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:9312/v1/chat/completions', json.dumps(d).encode(),
                                                                 {'Content-Type': 'application/json'}), timeout=600).read())
    print('OK', r['usage'], round(time.time() - t, 1), 's')
except Exception as e:
    print('FAILED', round(time.time() - t, 1), 's', (e.read().decode() if hasattr(e, 'read') else str(e))[:160])
