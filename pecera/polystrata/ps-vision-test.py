# Vision tests on PolyStrata: (1) a plain image question; (2) the captured 19k-token Hermes request with the same image
# added to its user turn, sent twice (long prompt + picture, the case that could split reads unevenly).
import base64, json, time, urllib.request
URL = 'http://127.0.0.1:9310/v1/chat/completions'
img = 'data:image/png;base64,' + base64.b64encode(open(r'C:\Llama\inkling-fast\test_image.png', 'rb').read()).decode()


def ask(body, name):
    t = time.time()
    try:
        r = json.loads(urllib.request.urlopen(urllib.request.Request(URL, json.dumps(body).encode(), {'Content-Type': 'application/json'}), timeout=900).read())
        m = r['choices'][0]['message']
        print(f"{name}: OK {round(time.time() - t, 1)} s, prompt {r['usage']['prompt_tokens']}, cached {r['usage'].get('prompt_tokens_details', {}).get('cached_tokens')} | {(m.get('content') or '')[:220]!r}", flush=True)
    except Exception as e:
        print(f"{name}: FAILED {round(time.time() - t, 1)} s {(e.read().decode() if hasattr(e, 'read') else str(e))[:200]}", flush=True)


ask({'model': 'inkling-2-mini', 'max_tokens': 800, 'reasoning_effort': 'low',
     'messages': [{'role': 'user', 'content': [{'type': 'text', 'text': 'Describe this image in two sentences.'},
                                               {'type': 'image_url', 'image_url': {'url': img}}]}]}, 'plain image')
d = json.load(open(r'C:\Llama\tbench\captured\001.json', encoding='utf-8'))
d.update(stream=False, max_tokens=300); d.pop('stream_options', None)
user = d['messages'][-1]['content']
d['messages'][-1]['content'] = [{'type': 'text', 'text': user + '\n\nAlso: in one sentence, what is in the attached picture?'},
                                {'type': 'image_url', 'image_url': {'url': img}}]
ask(d, 'Hermes request + image')
ask(d, 'same again')
