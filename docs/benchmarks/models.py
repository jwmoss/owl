# Writes the "Models in detail" section of a benchmark report from the run's raw file and SBOM.
#   uv run --no-project python -I docs/benchmarks/models.py <label> [--previous <label>]
# For each model: the results, the weights, the quant, the bits per weight, the architecture, the settings, the
# memory, the files, and the changes since the previous run (the next row of the table in README.md).
# It replaces the text between the two markers in <label>.md, or adds the section before "## Software".
import argparse
import json
import re
from pathlib import Path

DIR = Path(__file__).resolve().parent
START, END = "<!-- models:start -->", "<!-- models:end -->"
SECTION = re.compile(r"^=== (\S+\.(?:txt|json|log|md))$", re.MULTILINE)
# GGUF files that are not the main weights: vision, drafts, vocabularies, refusal directions and n-gram (Engram) tables.
SIDE = re.compile(
    r"mmproj|vision|mtp|dspark|dflash|drafter|vocab|refusal|ablat|engram", re.IGNORECASE
)
# The quant in a file name. A Maya name (Maya-S-v2) wins over the GGUF quant after it.
QUANT = re.compile(
    r"Maya-(?:XS|S|M|L|XL)(?:-v\d)?(?:-Derisked)?|(?:UD-)?(?:IQ\d_?(?:XXS|XS|S|M|NL)|Q\d_K(?:_(?:XL|S|M|L))?|Q\d_\d)"
    r"|BF16|MXFP4\w*|SQ-\d+",
    re.IGNORECASE,
)
# Settings that are only a time stamp (when the installer wrote the file): not a change of the model.
STAMP = re.compile(r"(^|\.)(written|date)$")
GIB = 1 << 30


def sections(path):
    """The sections of a raw file, by file name."""
    if not path.exists():
        return {}
    text = path.read_text()
    marks = list(SECTION.finditer(text))
    return {
        m.group(1): text[
            m.end() : (marks[i + 1].start() if i + 1 < len(marks) else len(text))
        ].strip()
        for i, m in enumerate(marks)
    }


def load(label):
    raw = sections(DIR / f"{label}.raw.txt")
    models, shared, speeds = {}, {}, {}
    for name, body in raw.items():
        try:
            if name.endswith(".model.json"):
                models[name.removesuffix(".model.json")] = json.loads(body)
            elif name.endswith(".speed.json"):  # llama-benchy, from the runs of 2026-12-08 on
                speeds[name.removesuffix(".speed.json")] = json.loads(body)
            elif name.endswith(".json") and "/" not in name:
                shared[name.removesuffix(".json")] = json.loads(body)
        except ValueError:
            continue
    for name, speed in speeds.items():
        shared.setdefault(name, {})["speed"] = speed
    sums = {}
    for line in raw.get("sha256sums.txt", "").splitlines():
        sha, _, path = line.partition("  ")
        sums[path] = sha
    sbom = {}
    cdx = DIR / f"{label}.cdx.json"
    if cdx.exists():
        for c in json.loads(cdx.read_text()).get("components", []):
            sbom[c.get("name")] = c
    return {"models": models, "shared": shared, "sums": sums, "sbom": sbom}


def previous(label):
    rows = re.findall(r"^\| (\S+) \|", (DIR / "README.md").read_text(), re.MULTILINE)
    rows = [r for r in rows if re.match(r"\d{4}-\d\d-\d\d", r)]
    return (
        rows[rows.index(label) + 1]
        if label in rows and rows.index(label) + 1 < len(rows)
        else None
    )


def rel(path):
    return path.removeprefix("~/models/")


def gib(n):
    return f"{n / GIB:.1f} GiB" if n else ""


def tokens(n):
    if not n:
        return ""
    return f"{n // 1048576}M" if n % 1048576 == 0 else f"{round(n / 1024)}K"


def weights(info):
    return [
        f for f in info.get("files", []) if "gguf" in f and not SIDE.search(f["path"])
    ]


def facts(info, shared, run):
    """One value per row of the comparison table."""
    out = {}
    if shared:
        p = shared.get("prompt_tok_s", {})
        lp = shared.get("long_prompt") or {}
        out["Decode tok/s (shared bench)"] = shared.get("decode_tok_s_median")
        kinds = shared.get("decode_tok_s_by_kind") or {}
        if kinds:
            out["Decode tok/s (prose / code / reasoning)"] = " / ".join(
                str(kinds.get(k, "–")) for k in ("prose", "code", "reasoning")
            )
        if p:  # the runs before 2026-12-08
            out["Prompt tok/s (2K / 8K / 16K)"] = " / ".join(
                str(round(p[k])) for k in ("2048", "8192", "16384") if k in p
            )
        bench = {
            b["context_size"]: b
            for b in (shared.get("speed") or {}).get("benchmarks", [])
            if not b.get("is_context_prefill_phase")
        }
        if bench:

            def rate(key):
                return " / ".join(
                    f"{round(bench[d][key]['mean'])} ± {round(bench[d][key]['std'])}"
                    if bench.get(d, {}).get(key)
                    else "–"
                    for d in (0, 8192, 16384)
                )

            # not pp_throughput: it times the first stream chunk, and gufo sends an empty one before it reads the prompt
            out["Prompt tok/s, 2K at depth 0 / 8K / 16K (llama-benchy)"] = " / ".join(
                str(round((b["prompt_size"] + d) * 1000 / b["e2e_ttft"]["mean"]))
                if (b := bench.get(d, {})).get("e2e_ttft")
                else "–"
                for d in (0, 8192, 16384)
            )
            out["Decode tok/s, 128 at depth 0 / 8K / 16K (llama-benchy)"] = rate("tg_throughput")
        if lp:
            out["Long prompt"] = (
                f"{round(lp.get('prompt_tokens', 0) / 1000)}K tokens, {round(lp.get('prompt_tok_s', 0))} tok/s"
            )
        out["Context"] = tokens(shared.get("context"))
    if not info:
        return out
    srv = info.get("served") or {}
    out["Served model ID"] = srv.get("id")
    out["Context"] = tokens(info.get("context")) or out.get("Context")
    w = weights(info)
    main = (
        max(w, key=lambda f: f["size"])
        if w
        else max(info.get("files", []), key=lambda f: f["size"], default=None)
    )
    if main:
        c = run["sbom"].get(rel(main["path"]), {})
        purl = c.get("purl", "")
        m = re.match(r"pkg:huggingface/(.+)@([0-9a-f]{7})", purl)
        out["Weights"] = (
            f"{m.group(1)} @ {m.group(2)}"
            if m
            else "made on the machine, or not in the SBOM"
        )
        q = QUANT.findall(Path(main["path"]).name) or QUANT.findall(main["path"])
        out["Quant (file name)"] = ", ".join(dict.fromkeys(q))
    if w:
        h = w[0]["gguf"]["header"]
        for f in w:
            if f["gguf"]["header"].get("general.architecture"):
                h = f["gguf"]["header"]
                break
        a = h.get("general.architecture", "")
        elements = sum(f["gguf"]["elements"] for f in w)
        data = sum(t["bytes"] for f in w for t in f["gguf"]["tensor_types"].values())
        out["Quant (GGUF file type)"] = h.get("general.file_type")
        out["Bits per weight"] = round(data * 8 / elements, 2) if elements else None
        out["Parameters (main weights)"] = f"{elements / 1e9:.1f}B" + (
            f" ({h['general.size_label']})" if "general.size_label" in h else ""
        )
        experts = h.get(f"{a}.expert_count")
        arch = [
            a,
            f"{h.get(f'{a}.block_count')} layers" if h.get(f"{a}.block_count") else "",
        ]
        if experts:
            arch.append(f"{experts} experts, {h.get(f'{a}.expert_used_count')} used")
            if h.get(f"{a}.expert_shared_count"):
                arch.append(f"{h[f'{a}.expert_shared_count']} shared")
        out["Architecture"] = ", ".join(x for x in arch if x)
        out["Native context"] = tokens(h.get(f"{a}.context_length"))
        out["Quantized by"] = h.get("general.quantized_by")
        out["License (GGUF)"] = h.get("general.license")
        mix = {}
        for f in w:
            for k, t in f["gguf"]["tensor_types"].items():
                mix[k] = mix.get(k, 0) + t["bytes"]
        out["Tensor types (share of bytes)"] = " · ".join(
            f"{k} {v * 100 / data:.0f}%"
            for k, v in sorted(mix.items(), key=lambda x: -x[1])
            if v * 100 / data >= 1
        )
    out["KV cache"] = info.get("kv_cache")
    out["Drafting"] = info.get("drafting")
    mods = (srv.get("architecture") or {}).get("input_modalities") or []
    vision = "image" in mods or any(
        re.search(r"mmproj|vision", f["path"], re.IGNORECASE)
        for f in info.get("files", [])
    )
    out["Reads pictures"] = "yes" if vision else "no"
    out["Engine version"] = (
        info.get("settings", {}).get("image", "").rpartition(":")[2] or None
    )
    files = info.get("files", [])
    out["Model files"] = f"{len(files)} files, {gib(sum(f['size'] for f in files))}"
    for key, label in (
        ("memory_loaded", "loaded"),
        ("memory_after_bench", "after the bench"),
    ):
        m = info.get(key)
        if m:
            out[f"GPU memory, {label}"] = gib(m["gpu_gtt_used"] + m["gpu_vram_used"])
            out[f"RAM in use, {label}"] = gib(m["ram_used"])
    return out


def summary(f, engine):
    """One line in the format of the community threads; the speeds are llama-benchy at depth 0."""
    pp, tg = (
        f.get(f"{k} tok/s, {n} at depth 0 / 8K / 16K (llama-benchy)", "?").split(" ")[0]
        for k, n in (("Prompt", "2K"), ("Decode", "128"))
    )
    return (
        f"VRAM/RAM({(f.get('GPU memory, loaded') or '?')}/{(f.get('RAM in use, loaded') or '?')} of 128 GB)"
        f" - Engine({engine} {(f.get('Engine version') or '?')}) - Quant({(f.get('Quant (file name)') or '?')})"
        f" - Context({(f.get('Context') or '?')}) - KVCache({(f.get('KV cache') or '?')}) - Draft({(f.get('Drafting') or '?')})"
        f" - pp2048({pp}) - tg128({tg})"
    )


def flat(d, prefix=""):
    out = {}
    if isinstance(d, dict):
        for k, v in d.items():
            out.update(flat(v, f"{prefix}{k}."))
    elif isinstance(d, list):
        out[prefix[:-1]] = " ".join(map(str, d))
    else:
        out[prefix[:-1]] = d
    return out


def changes(info, old, run, prev):
    """The differences in files and settings since the previous run."""
    if not info or not old:
        return ["The previous run has no model details, so only the results compare."]
    out = []
    new_files = {
        rel(f["path"]): run["sums"].get(rel(f["path"])) for f in info.get("files", [])
    }
    old_files = {
        rel(f["path"]): prev["sums"].get(rel(f["path"])) for f in old.get("files", [])
    }
    for p in sorted(new_files.keys() - old_files.keys()):
        out.append(f"New file: `{p}`")
    for p in sorted(old_files.keys() - new_files.keys()):
        out.append(f"File not used now: `{p}`")
    for p in sorted(new_files.keys() & old_files.keys()):
        if new_files[p] and old_files[p] and new_files[p] != old_files[p]:
            out.append(
                f"Changed file: `{p}` ({old_files[p][:12]} → {new_files[p][:12]})"
            )
    a, b = flat(old.get("settings", {})), flat(info.get("settings", {}))
    for k in sorted(a.keys() | b.keys()):
        if a.get(k) != b.get(k) and not STAMP.search(k):
            out.append(f"Changed setting `{k}`: `{a.get(k)}` → `{b.get(k)}`")
    return out or ["No change in the files or the settings."]


def section(label, prev_label):
    run, prev = load(label), load(prev_label) if prev_label else None
    names = sorted(
        run["models"].keys() | run["shared"].keys(), key=lambda n: (n.split("-")[0], n)
    )
    if not names:
        return f"No model details in {label}.raw.txt. Run `bench/owl-bench info` with `OWL_BENCH_DATE={label}`.\n"
    out = [
        "## Models in detail",
        "",
        f"Made by [models.py](models.py) from [{label}.raw.txt]({label}.raw.txt) and the SBOM."
        + (
            f" The last column is the run [{prev_label}]({prev_label}.md)."
            if prev_label
            else ""
        ),
        "Bits per weight, parameters and tensor types come from the GGUF headers of the main weight files.",
        "The parameters count every tensor element in those files, embedding tables too, so the count can be larger",
        "than the size in the model name. halogen checkpoints (.hgn) and Strata packs are not GGUF files, so those",
        "rows are empty for them. GPU memory is the GTT and VRAM in use that the GPU driver shows.",
        "",
    ]
    for n in names:
        info = run["models"].get(n, {})
        engine, _, model = n.partition("-")
        title = (
            (weights(info) or [{}])[0]
            .get("gguf", {})
            .get("header", {})
            .get("general.name")
            or (info.get("served") or {}).get("id")
            or model
        )
        old = prev["models"].get(n, {}) if prev else {}
        new_f = facts(info, run["shared"].get(n), run)
        old_f = facts(old, prev["shared"].get(n), prev) if prev else {}
        out += [f"### {engine}/{model}: {title}", "", f"`{summary(new_f, engine)}`", ""]
        out += [
            "| | This run |" + (f" {prev_label} |" if prev else ""),
            "|---|---|" + ("---|" if prev else ""),
        ]
        for k in dict.fromkeys(list(new_f) + list(old_f)):
            v, o = new_f.get(k), old_f.get(k)
            if v in (None, "") and o in (None, ""):
                continue
            mark = (
                " ✱"
                if prev
                and old
                and o not in (None, "")
                and v != o
                and "memory" not in k
                and "RAM" not in k
                and "tok/s" not in k
                and k != "Long prompt"
                else ""
            )
            out.append(
                f"| {k} | {v if v not in (None, '') else '—'}{mark} |"
                + (f" {o if o not in (None, '') else '—'} |" if prev else "")
            )
        out.append("")
        if prev:
            out += (
                ["Changes since the last run:", ""]
                + [f"- {c}" for c in changes(info, old, run, prev)]
                + [""]
            )
        if info.get("files"):
            out += [
                "<details><summary>Files</summary>",
                "",
                "| File | Size | SHA-256 | Source |",
                "|---|---:|---|---|",
            ]
            for f in info["files"]:
                p = rel(f["path"])
                c = run["sbom"].get(p, {})
                src = c.get("purl", "").removeprefix("pkg:huggingface/") or next(
                    (
                        x["value"]
                        for x in c.get("properties", [])
                        if x["name"] == "owl:origin"
                    ),
                    "",
                )
                out.append(
                    f"| `{p}` | {gib(f['size'])} | `{run['sums'].get(p, '')[:12]}` | {src} |"
                )
            out += ["", "</details>", ""]
            out += [
                "<details><summary>Engine settings</summary>",
                "",
                "```json",
                json.dumps(info.get("settings", {}), indent=1),
                "```",
                "",
                "</details>",
                "",
            ]
    out.append("✱ The value differs from the last run.")
    return "\n".join(out) + "\n"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("label")
    p.add_argument("--previous")
    p.add_argument("--summary", action="store_true", help="only print one summary line for each model")
    a = p.parse_args()
    if a.summary:
        run = load(a.label)
        for n in sorted(run["models"].keys() | run["shared"].keys()):
            print(f"{n}: {summary(facts(run['models'].get(n, {}), run['shared'].get(n), run), n.partition('-')[0])}")
        return
    prev = a.previous or previous(a.label)
    text = f"{START}\n{section(a.label, prev)}{END}"
    report = DIR / f"{a.label}.md"
    doc = report.read_text()
    if START in doc and END in doc:
        doc = doc[: doc.index(START)] + text + doc[doc.index(END) + len(END) :]
    elif "\n## Software" in doc:
        i = doc.index("\n## Software")
        doc = doc[:i] + "\n" + text + "\n" + doc[i:]
    else:
        doc += "\n" + text + "\n"
    report.write_text(doc)
    print(
        f"Wrote the model details of {len(load(a.label)['models'])} models to {report.name}"
        + (f", compared with {prev}." if prev else ".")
    )


if __name__ == "__main__":
    main()
