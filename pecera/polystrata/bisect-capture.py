# Replays the captured Hermes request against PolyStrata (port 9312) in reduced forms to find what crashes the engine.
import json, re, time, urllib.request
UP = 'http://127.0.0.1:9312'
full = json.load(open(r'C:\Llama\tbench\captured\001.json', encoding='utf-8'))


def ascii_only(x):
    return json.loads(re.sub(r'[^\x00-\x7f]', '?', json.dumps(x, ensure_ascii=False)))


def variant(name):
    d = json.loads(json.dumps(full))
    d.update(stream=False, max_tokens=16)
    d.pop('stream_options', None)
    if name == 'no tools': d.pop('tools')
    if name == 'ascii only': d = ascii_only(d)
    if name == 'no system': d['messages'] = d['messages'][1:]
    if name == 'user only, tools': d['messages'] = [d['messages'][1]]
    if name == 'short user': d['messages'][1]['content'] = 'Say hi.'
    return d


def wait_ready():
    for _ in range(120):
        try:
            if urllib.request.urlopen(UP + '/health', timeout=5).status == 200:
                return
        except Exception:
            pass
        time.sleep(3)


for name in ('full', 'no tools', 'ascii only', 'no system', 'short user'):
    wait_ready()
    t = time.time()
    try:
        r = json.loads(urllib.request.urlopen(urllib.request.Request(UP + '/v1/chat/completions', json.dumps(variant(name)).encode(),
                                                                     {'Content-Type': 'application/json'}), timeout=600).read())
        print(f'{name}: OK, {r["usage"]["prompt_tokens"]} prompt tokens, {round(time.time() - t, 1)} s', flush=True)
    except Exception as e:
        body = e.read().decode()[:200] if hasattr(e, 'read') else str(e)[:200]
        print(f'{name}: FAILED after {round(time.time() - t, 1)} s: {body}', flush=True)
