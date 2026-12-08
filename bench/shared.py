#!/usr/bin/env python3
# Owl's shared bench: the same requests to any engine's OpenAI-compatible API, so the engines compare.
# Decode on real tasks: fixed questions of 3 kinds (prose, code, reasoning), greedy, thinking off, 256 tokens,
# after one warm-up answer. The engines draft tokens, so the decode speed changes with the kind of text.
# decode_tok_s_median is the median of the first 3 questions, the same as in the runs before 2026-12-08.
# Long prompt (--long N): one request of about N tokens, with a new first line so that no prompt cache can answer it;
# it shows that the model reads it without a memory failure.
# The prompt speed and the decode speed at a context depth come from llama-benchy (owl-bench).
# Standard library only: it runs with the machine's own python3.
import argparse
import json
import statistics
import time
import urllib.error
import urllib.request
import uuid
from datetime import UTC, datetime

QUESTIONS = [  # (kind, question); keep the first 3 as they are, so that decode_tok_s_median compares with old runs
    ("code", "Write a Python function that parses a CSV file into a list of dictionaries, with type hints and a docstring."),
    ("prose", "Explain how photosynthesis works, step by step, for a high-school student."),
    ("code", "Write a complete HTML page with a canvas that draws a bouncing ball animation in JavaScript."),
    (
        "reasoning",
        (
            "A train leaves at 09:40 and travels 210 km at 84 km/h, then waits 12 minutes, then travels 96 km at "
            "72 km/h. When does it arrive? Show each step of the calculation."
        ),
    ),
    ("prose", "Write a short story of about 200 words about a lighthouse keeper who finds a message in a bottle."),
]
WORDS = (
    "the model reads each token of the prompt before it writes an answer and the time it takes grows with the "
    "length of the text so a long document a log file or a code base costs more than a short question memory "
    "bandwidth sets the speed of each new token while compute sets the speed of reading the prompt"
).split()

ap = argparse.ArgumentParser()
ap.add_argument("--url", default="http://127.0.0.1:8731")
ap.add_argument("--key-file", help="a JSON file with an api_key field (Strata's saved preset)")
ap.add_argument("--out", required=True)
ap.add_argument("--long", type=int, default=0, help="the tokens of one long prompt; 0: none")
ap.add_argument("--meta", default="{}", help="a JSON object to keep in the result (engine, version, model files)")
args = ap.parse_args()
headers = {"Content-Type": "application/json"}
if args.key_file:
    with open(args.key_file) as f:
        headers["Authorization"] = "Bearer " + json.load(f)["api_key"]


def text(tokens):
    """The same words for every engine: a fixed sequence, about 5 characters a token."""
    out, i, n = [], 0, 0
    while n < tokens * 5:
        w = WORDS[(i * 7 + i // len(WORDS)) % len(WORDS)]
        out.append(w)
        n += len(w) + 1
        i += 1
    return " ".join(out)


def ready(timeout=1800):
    end = time.time() + timeout
    while time.time() < end:
        try:
            r = urllib.request.urlopen(urllib.request.Request(args.url + "/v1/models", headers=headers), timeout=10)
            return json.load(r)["data"][0]["id"]
        except (urllib.error.URLError, OSError, KeyError, IndexError, ValueError):
            time.sleep(5)
    raise SystemExit(f"no model at {args.url} after {timeout} s")


def chat(model, content, max_tokens):
    body = {
        "model": model,
        "messages": [{"role": "user", "content": content}],
        "max_tokens": max_tokens,
        "temperature": 0,
        "stream": True,
        "stream_options": {"include_usage": True},
        "reasoning_effort": "none",
        "chat_template_kwargs": {"enable_thinking": False},
    }
    req = urllib.request.Request(args.url + "/v1/chat/completions", json.dumps(body).encode(), headers)
    t0 = time.time()
    first = last = None
    pieces = reasoning = 0
    usage = {}
    with urllib.request.urlopen(req, timeout=1800) as r:
        for line in r:
            line = line.strip()
            if not line.startswith(b"data:") or line.endswith(b"[DONE]"):
                continue
            d = json.loads(line[5:])
            usage = d.get("usage") or usage
            for c in d.get("choices") or []:
                delta = c.get("delta") or {}
                r_text = delta.get("reasoning_content") or delta.get("reasoning") or ""
                if delta.get("content") or r_text:
                    first = first or time.time()
                    last = time.time()
                    pieces += 1
                    reasoning += len(r_text)
    out = usage.get("completion_tokens") or pieces
    return {
        "ttft_s": round(first - t0, 3) if first else None,
        "completion_tokens": out,
        "prompt_tokens": usage.get("prompt_tokens"),
        "decode_tok_s": round((out - 1) / (last - first), 1) if out > 1 and last > first else None,
        "reasoning_chars": reasoning,
    }


model = ready()
chat(model, "Say hello in one short sentence.", 32)  # warm-up
decode = [chat(model, q, 256) | {"kind": k, "question": q} for k, q in QUESTIONS]
long = None
if args.long:
    try:
        long = chat(model, f"Request {uuid.uuid4()}.\n{text(args.long)}\nSay OK.", 8) | {"target_tokens": args.long}
        if long["prompt_tokens"] and long["ttft_s"]:
            long["prompt_tok_s"] = round(long["prompt_tokens"] / long["ttft_s"])
    except (urllib.error.URLError, OSError, ValueError) as e:  # a failed long prompt is a result too
        long = {"target_tokens": args.long, "error": str(e)}
rates = [d["decode_tok_s"] for d in decode[:3] if d["decode_tok_s"]]
kinds = {}
for d in decode:
    if d["decode_tok_s"]:
        kinds.setdefault(d["kind"], []).append(d["decode_tok_s"])
result = json.loads(args.meta) | {
    "served_model": model,
    "date": datetime.now(UTC).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "settings": {"temperature": 0, "thinking": "off", "max_tokens": 256, "questions": [q for _, q in QUESTIONS]},
    "decode_tok_s_median": statistics.median(rates) if rates else None,
    "decode_tok_s_by_kind": {k: round(statistics.median(v), 1) for k, v in kinds.items()},
    "thinking_seen": any(d["reasoning_chars"] for d in decode),
    "decode": decode,
    "long_prompt": long,
}
with open(args.out, "w") as f:
    json.dump(result, f, indent=1)
print(json.dumps({k: result[k] for k in ("served_model", "decode_tok_s_median", "decode_tok_s_by_kind", "thinking_seen", "long_prompt")}))
