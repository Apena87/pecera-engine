# Speed probes against an OpenAI endpoint: greedy coding (like carteakey's), temp-1.0 chat, and a 6.4k-token-ish prompt.
# Measures wall-clock tokens/s from the usage counts, so it works for any server. usage: python ps-bench.py BASE_URL
import json, sys, time, urllib.request

base = sys.argv[1]
corpus = open(r'C:\Llama\tbench\expert-corpus.txt', encoding='utf-8').read()


def run(name, msgs, temp, max_tokens):
    body = {"model": "inkling-2-mini", "messages": msgs, "temperature": temp, "max_tokens": max_tokens, "stream": True,
            "stream_options": {"include_usage": True}}
    req = urllib.request.Request(base + "/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    t0 = time.time(); first = None; usage = None; text = []
    with urllib.request.urlopen(req, timeout=1800) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith("data: ") or line == "data: [DONE]":
                continue
            d = json.loads(line[6:])
            if d.get("usage"):
                usage = d["usage"]
            for c in d.get("choices") or []:
                delta = c.get("delta") or {}
                piece = (delta.get("content") or "") + (delta.get("reasoning_content") or "")
                if piece and first is None:
                    first = time.time()
                text.append(delta.get("content") or "")
    t1 = time.time()
    n = (usage or {}).get("completion_tokens") or 0
    p = (usage or {}).get("prompt_tokens") or 0
    gen = t1 - (first or t1)
    print(f"{name}: prompt {p} tok, first token after {round((first or t1) - t0, 2)} s, {n} tok in {round(gen, 1)} s = "
          f"{round(n / gen, 1) if gen > 0 else 0} t/s | {''.join(text)[:80]!r}", flush=True)


code = [{"role": "user", "content": "Write a Python function that parses an ISO 8601 duration like P3DT4H5M into seconds, with tests."}]
chat = [{"role": "user", "content": "Explain how a river delta forms, in about 300 words."}]
longp = [{"role": "user", "content": corpus[:26000] + "\n\nSummarize what the agent in this log was trying to do, in 150 words."}]
run("warmup", [{"role": "user", "content": "Say hi."}], 0, 20)
for i in range(2):
    run(f"greedy code {i+1}", code, 0, 1500)
run("chat temp 1.0", chat, 1.0, 1500)
run("6.4k prompt temp 1.0", longp, 1.0, 1000)
