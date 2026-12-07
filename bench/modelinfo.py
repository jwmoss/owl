# Runs on the machine. Writes what one served model is: its files, the GGUF header data of each GGUF file
# (architecture, parameters, experts, quant types, bits per weight), the engine settings and the memory in use.
#   python3 modelinfo.py --engine maya --model glm --out bench/<label>/maya-glm.model.json [--stage loaded|after]
# --stage after adds the memory after the bench to a file that --stage loaded wrote. Standard library only.
import argparse
import glob
import json
import os
import re
import shlex
import struct
import subprocess
import urllib.error
import urllib.request

HOME = os.path.expanduser("~")
MODELS = os.path.join(HOME, "models")

# ggml_type ids (ggml.h)
GGML_TYPES = {
    0: "F32",
    1: "F16",
    2: "Q4_0",
    3: "Q4_1",
    6: "Q5_0",
    7: "Q5_1",
    8: "Q8_0",
    9: "Q8_1",
    10: "Q2_K",
    11: "Q3_K",
    12: "Q4_K",
    13: "Q5_K",
    14: "Q6_K",
    15: "Q8_K",
    16: "IQ2_XXS",
    17: "IQ2_XS",
    18: "IQ3_XXS",
    19: "IQ1_S",
    20: "IQ4_NL",
    21: "IQ3_S",
    22: "IQ2_S",
    23: "IQ4_XS",
    24: "I8",
    25: "I16",
    26: "I32",
    27: "I64",
    28: "F64",
    29: "IQ1_M",
    30: "BF16",
    34: "TQ1_0",
    35: "TQ2_0",
    39: "MXFP4",
}
# llama_ftype ids (llama.h), the value of general.file_type
FILE_TYPES = {
    0: "F32",
    1: "F16",
    2: "Q4_0",
    3: "Q4_1",
    7: "Q8_0",
    8: "Q5_0",
    9: "Q5_1",
    10: "Q2_K",
    11: "Q3_K_S",
    12: "Q3_K_M",
    13: "Q3_K_L",
    14: "Q4_K_S",
    15: "Q4_K_M",
    16: "Q5_K_S",
    17: "Q5_K_M",
    18: "Q6_K",
    19: "IQ2_XXS",
    20: "IQ2_XS",
    21: "Q2_K_S",
    22: "IQ3_XS",
    23: "IQ3_XXS",
    24: "IQ1_S",
    25: "IQ4_NL",
    26: "IQ3_S",
    27: "IQ3_M",
    28: "IQ2_S",
    29: "IQ2_M",
    30: "IQ4_XS",
    31: "IQ1_M",
    32: "BF16",
    36: "TQ1_0",
    37: "TQ2_0",
    38: "MXFP4_MOE",
}
# The header keys to keep; "{a}" is general.architecture.
KEYS = [
    "general.name",
    "general.basename",
    "general.size_label",
    "general.finetune",
    "general.version",
    "general.license",
    "general.quantized_by",
    "general.file_type",
    "{a}.context_length",
    "{a}.block_count",
    "{a}.embedding_length",
    "{a}.expert_count",
    "{a}.expert_used_count",
    "{a}.expert_shared_count",
    "{a}.attention.head_count",
    "{a}.attention.head_count_kv",
    "{a}.nextn_predict_layers",
    "split.count",
]
SECRET = re.compile(
    r"api[_-]?key|secret|password|authorization|(^|_)token$", re.IGNORECASE
)


def gguf(path):
    """Reads the header and the tensor table of a GGUF file. The tensor data is not read."""
    with open(path, "rb") as f:
        if f.read(4) != b"GGUF":
            return None
        version, n_tensors, n_kv = struct.unpack("<IQQ", f.read(20))

        def string():
            (n,) = struct.unpack("<Q", f.read(8))
            return f.read(n).decode("utf-8", "replace")

        scalars = {
            0: "<B",
            1: "<b",
            2: "<H",
            3: "<h",
            4: "<I",
            5: "<i",
            6: "<f",
            7: "<?",
            10: "<Q",
            11: "<q",
            12: "<d",
        }

        def value(t):
            if t == 8:
                return string()
            if t == 9:
                at, n = struct.unpack("<IQ", f.read(12))
                if (
                    at in scalars and n > 64
                ):  # a long array (a vocabulary): skip it, keep its length
                    f.seek(struct.calcsize(scalars[at]) * n, 1)
                    return f"<{n} items>"
                items = [value(at) for _ in range(n)]
                return items if n <= 64 else f"<{n} items>"
            fmt = scalars[t]
            return struct.unpack(fmt, f.read(struct.calcsize(fmt)))[0]

        kv = {}
        for _ in range(n_kv):
            k = string()
            (t,) = struct.unpack("<I", f.read(4))
            kv[k] = value(t)
        tensors = []
        for _ in range(n_tensors):
            name = string()
            (nd,) = struct.unpack("<I", f.read(4))
            dims = struct.unpack(f"<{nd}Q", f.read(8 * nd))
            t, off = struct.unpack("<IQ", f.read(12))
            n = 1
            for d in dims:
                n *= d
            tensors.append((name, t, off, n))
        align = kv.get("general.alignment", 32)
        start = (f.tell() + align - 1) // align * align
    size = os.path.getsize(path)
    tensors.sort(key=lambda x: x[2])
    types = {}
    elements = 0
    for i, (_, t, off, n) in enumerate(tensors):
        end = tensors[i + 1][2] if i + 1 < len(tensors) else size - start
        name = GGML_TYPES.get(t, f"type {t}")
        b, e = types.get(name, (0, 0))
        types[name] = (b + end - off, e + n)
        elements += n
    arch = kv.get("general.architecture", "")
    header = {"general.architecture": arch} if arch else {}
    for k in KEYS:
        k = k.format(a=arch)
        if k in kv:
            header[k] = kv[k]
    if "general.file_type" in header:
        header["general.file_type"] = FILE_TYPES.get(
            header["general.file_type"], header["general.file_type"]
        )
    data = sum(b for b, _ in types.values())
    return {
        "gguf_version": version,
        "header": header,
        "tensors": len(tensors),
        "elements": elements,
        "tensor_types": {
            k: {"bytes": b, "elements": e}
            for k, (b, e) in sorted(types.items(), key=lambda x: -x[1][0])
        },
        "bits_per_weight": round(data * 8 / elements, 3) if elements else None,
    }


def files_under(paths):
    """Every file of 1 MiB or more in the given files and folders, without caches and saved conversations."""
    out = set()
    for p in paths:
        if os.path.isfile(p) and os.path.getsize(p) >= 1 << 20:
            out.add(os.path.realpath(p))
        elif os.path.isdir(p):
            for root, dirs, names in os.walk(p):
                dirs[:] = [
                    d
                    for d in dirs
                    if d not in (".cache", "slots", "conversation-spill")
                ]
                for n in names:
                    f = os.path.join(root, n)
                    if (
                        os.path.isfile(f)
                        and os.path.getsize(f) >= 1 << 20
                        and not n.endswith(".aria2")
                    ):
                        out.add(os.path.realpath(f))
    # An engine names only the first shard of a split GGUF; the other shards are part of the model too.
    for f in list(out):
        m = re.search(r"-\d{5}-of-(\d{5})\.gguf$", f)
        if m:
            for i in range(1, int(m.group(1)) + 1):
                sib = f[: m.start()] + f"-{i:05d}-of-{m.group(1)}.gguf"
                if os.path.isfile(sib):
                    out.add(sib)
    return sorted(out)


def model_paths(strings):
    """The paths under ~/models in the given strings."""
    found = []
    for s in strings:
        for m in re.finditer(re.escape(MODELS) + r"[^\s:'\",]*", str(s)):
            found.append(m.group(0).rstrip("/"))
    return found


def unit(engine):
    def show(prop):
        return subprocess.run(
            ["systemctl", "show", "-p", prop, "--value", engine],
            check=False,
            capture_output=True,
            text=True,
        ).stdout.strip()

    m = re.search(r"argv\[\]=(.*?) ;", show("ExecStart"))
    argv = shlex.split(m.group(1)) if m else []
    env = dict(e.split("=", 1) for e in shlex.split(show("Environment")) if "=" in e)
    return argv, env


def podman(argv):
    """Splits a podman run command into the container environment, the mounts and the command after the image."""
    env, mounts, i = {}, {}, argv.index("run") + 1
    while i < len(argv):
        a = argv[i]
        if a == "-e":
            k, _, v = argv[i + 1].partition("=")
            env[k] = v
            i += 2
        elif a == "-v":
            host, _, rest = argv[i + 1].partition(":")
            mounts[rest.split(":")[0]] = host
            i += 2
        elif a in (
            "--name",
            "-p",
            "--userns",
            "--device",
            "--group-add",
            "--ulimit",
            "--ipc",
        ):
            i += 2
        elif a.startswith("-"):
            i += 1
        else:  # the image
            return env, mounts, argv[i], argv[i + 1 :]
    return env, mounts, "", []


def settings(engine, model):
    """The engine settings for the served model, and the model's paths on the machine."""
    argv, unit_env = unit(engine)
    s = {
        "unit_environment": {k: v for k, v in unit_env.items() if not SECRET.search(k)}
    }
    strings = list(argv) + list(unit_env.values())
    if engine in ("halogen", "gufo"):
        env, mounts, image, cmd = podman(argv)
        s.update(
            image=image,
            container_environment={
                k: v for k, v in env.items() if not SECRET.search(k)
            },
            command=cmd,
        )
        # A mounted folder is not a model path: only the paths that the engine reads count.
        strings = [x for x in strings if x.split(":")[0] not in mounts.values()]
        for inner, host in mounts.items():  # container paths to machine paths
            strings += [
                x.replace(inner, host, 1)
                for x in list(env.values()) + cmd
                if x.startswith(inner)
            ]
        if engine == "halogen":
            # The served checkpoint, and the files beside it that every checkpoint in that folder shares
            # (lookup table, drafters, vision file, tokenizer). Other checkpoints (*-v2*.hgn) are not part of it.
            root = mounts.get("/models", "")
            ckpt = env.get("HALOGEN_CHECKPOINT", "").replace("/models", root, 1)
            strings = [x for x in strings if not x.startswith(root)]
            folder = os.path.dirname(ckpt)
            if folder == root:
                strings += [ckpt] + [
                    os.path.join(root, n)
                    for n in os.listdir(root)
                    if not re.search(r"-v\d+(-[a-z]+)?\.hgn$", n)
                    # A subfolder other than tokenizer holds another model (its local_dir: 27b, qwen4, ...).
                    and (n == "tokenizer" or os.path.isfile(os.path.join(root, n)))
                ]
            elif folder:
                strings.append(folder)
    elif engine in ("maya", "strata"):
        path = (
            argv[argv.index("--config") + 1]
            if engine == "maya"
            else argv[argv.index("--profile") + 1]
        )
        with open(path) as f:
            cfg = json.load(f)
        cfg = {k: v for k, v in cfg.items() if not SECRET.search(k)}
        s["config"] = cfg
        strings += [json.dumps(cfg)]
    return s, files_under(model_paths(strings))


def summary(engine, s):
    """The KV cache type and the drafting method, from the known options of each engine."""
    args = s.get("command") or s.get("config", {}).get("args", [])
    env = {
        **s.get("unit_environment", {}),
        **s.get("container_environment", {}),
        **s.get("config", {}).get("env", {}),
    }

    def opt(name):
        return (
            args[args.index(name) + 1]
            if name in args and args.index(name) + 1 < len(args)
            else None
        )

    kv = (
        opt("--kv")
        or opt("--kv-cache")
        or opt("--cache-type-k")
        or env.get("HALOGEN_KV_DTYPE")
        or "engine default"
    )
    draft = "none"
    if opt("--speculative"):
        draft = opt("--speculative")
    elif opt("--dspark-model"):
        draft = "dspark"
    elif opt("--mtp") or opt("--mtp-model"):
        draft = "mtp" + (f", {opt('--spec')} tokens" if opt("--spec") else "")
    elif engine == "halogen":
        draft = "mtp (the checkpoint's head)"
    elif engine == "maya":
        draft = "engine default (MTP, n-gram lookup)"
    context = opt("--context") or opt("--max-context")
    return {
        "kv_cache": kv,
        "drafting": draft,
        "context": int(context) if context else None,
    }


def read(path):
    with open(path) as f:
        return f.read()


def memory():
    gtt = sum(
        int(read(p)) for p in glob.glob("/sys/class/drm/card*/device/mem_info_gtt_used")
    )
    vram = sum(
        int(read(p))
        for p in glob.glob("/sys/class/drm/card*/device/mem_info_vram_used")
    )
    mem = dict(re.findall(r"^(\w+):\s+(\d+) kB", read("/proc/meminfo"), re.MULTILINE))
    return {
        "gpu_gtt_used": gtt,
        "gpu_vram_used": vram,
        "ram_used": (int(mem["MemTotal"]) - int(mem["MemAvailable"])) * 1024,
    }


def served(url, key_file):
    req = urllib.request.Request(url + "/v1/models")
    if key_file:
        req.add_header(
            "Authorization",
            "Bearer " + json.loads(read(os.path.expanduser(key_file)))["api_key"],
        )
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)["data"][0]
    except (
        OSError,
        ValueError,
        KeyError,
        IndexError,
        urllib.error.URLError,
    ) as e:  # the report still gets the files and settings
        return {"error": str(e)}


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--engine", required=True)
    p.add_argument("--model", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--url")
    p.add_argument("--key-file")
    p.add_argument("--stage", choices=["loaded", "after"], default="loaded")
    a = p.parse_args()
    if a.stage == "after":
        info = json.loads(read(a.out))
        info["memory_after_bench"] = memory()
    else:
        s, files = settings(a.engine, a.model)
        info = {
            "engine": a.engine,
            "model": a.model,
            "served": (srv := served(a.url, a.key_file) if a.url else {}),
            **summary(a.engine, s),
            "memory_loaded": memory(),
            "files": [
                {
                    "path": f.replace(HOME, "~", 1),
                    "size": os.path.getsize(f),
                    **({"gguf": g} if f.endswith(".gguf") and (g := gguf(f)) else {}),
                }
                for f in files
            ],
            "settings": s,
        }
        # An engine without a context option: its own value.
        if not info["context"]:
            info["context"] = srv.get("context_length") or srv.get("max_model_len")
    text = json.dumps(info, indent=1).replace(HOME + "/", "~/")
    with open(a.out, "w") as f:
        f.write(text + "\n")


if __name__ == "__main__":
    main()
