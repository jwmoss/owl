# Writes a CycloneDX 1.6 SBOM for one benchmark run: the machine, the engines and every model file.
# Each file's SHA-256 (sha256sum on the machine) is matched to a Hugging Face LFS oid at a pinned commit.
# A file with no match was made on the machine (a tokenizer extract, a Maya pack): the SBOM says so.
# Usage: uv run --no-project python -I sbom.py <sha256sums.txt> <date>.cdx.json
import json
import os
import sys
import urllib.request
import uuid
from datetime import UTC, datetime
from pathlib import Path

SUMS, OUT = sys.argv[1], sys.argv[2]
MACHINE = {
    "vendor": "GMKtec",
    "name": "EVO-X2",
    "bios": "EVO-X2S 1.13 (2026-06-26)",
    "cpu": "AMD Ryzen AI Max+ 395 w/ Radeon 8060S (gfx1151)",
    "ram": "128 GB LPDDR5X",
    "os": "Ubuntu 26.04.1 LTS",
    "kernel": "7.0.0-48-generic",
    "kernel cmdline (added)": "kho=off",
    "rocm": "7.14.1",
    "linux-firmware": "20260319.git217ca6e4",
    "ttm.pages_limit": "29637703",
}
ENGINES = [
    {
        "name": "project-maya",
        "version": "1.2.9",
        "purl": "pkg:github/mw00/project-maya@5353726f4643b87acd9d38975fd102b79e949d05",
        "url": "https://github.com/mw00/project-maya/tree/5353726f4643b87acd9d38975fd102b79e949d05",
    },
    {
        "name": "strata",
        "version": "0.2.29",
        "purl": "pkg:github/Niko1221/Strata@v0.2.29",
        "url": "https://github.com/Niko1221/Strata/releases/tag/v0.2.29",
    },
    {
        "name": "halogen-flash-server",
        "version": "0.22.4",
        "type": "container",
        "purl": "pkg:oci/halogen-flash-server@sha256%3Ac91a93e828ea74f319bb2cab0906e50f9dc757508bb3fb88c2efaf67fc766090"
        "?repository_url=ghcr.io/peonist-ai/halogen-flash-server&tag=0.22.4",
        "url": "https://github.com/peonist-ai/halogen-flash-server",
    },
    {
        "name": "gufo-runtime",
        "version": "0.41.0",
        "type": "container",
        "purl": "pkg:oci/gufo-runtime@sha256%3Ad7dd91fb093320dd655deaf8bf8a6c58ae38e383aaf5272c774ccf6a6a0a15c3"
        "?repository_url=ghcr.io/gufo-org/toolboxes/gufo-runtime&tag=0.41.0",
        "url": "https://github.com/gufo-org/gufo/releases/tag/v0.41.0",
    },
]
# The commits that Maya v1.2.9 pins (tools/*/download*.json, maya.py) and Owl pins; "main" is resolved at run time.
REPOS = [
    (
        "peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF",
        "c33d87b8c7a3b7d55e71324dc82395587a870b0b",
    ),
    (
        "peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF",
        "758b04c62d2572f4381d067b32d4686a1c4275b3",
    ),
    (
        "orcarouter/DeepSeek-V4.1-Flash-1017-abliterated-GGUF",
        "349470a09c1fca35862b0796e726b9fe00a947df",
    ),
    ("peasantsmith/GLM-5.3-Flash-Maya-GGUF", "main"),
    ("peasantsmith/GLM-5.3-Flash-Maya-M-Derisked-IQ2_S-GGUF", "main"),
    ("peasantsmith/Hy4-Flash-Maya-GGUF", "9d73294d20e1119d03d00ea81d1d352bfbe61ff4"),
    ("unsloth/Inkling-2-Mini-GGUF", "ae9327c5fbc7333116ba32eee78bb5d2bbefae4f"),
    (
        "peonist-ai/halogen-qwen3.8-flash-next",
        "3cd2e5fd0d894bcbaa1986a1d7068e7b9064ef29",
    ),
    (
        "Quat3rnion/halogen-qwen3.8-flash-next-v2-abliterated",
        "e7783c5822dfda2785a0f5b435abf54df89fe8ee",
    ),
    ("unsloth/Qwen4-35B-A3B-GGUF", "85a51187d937d87d799be9a10fa30732ee31432c"),
    ("unsloth/Qwen4-35B-A3B-GGUF", "252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c"),
    ("gufo-org/Qwen4-35B-A3B-DFlash2-GGUF", "66d7eb473e4a26ce6331e7cf78a2551b439e341a"),
    ("peasantsmith/Qwen4-35B-A3B-Maya-GGUF", "0297d65f17075c2cffae431aecc988bc05bd722c"),
    ("peasantsmith/Qwen4-35B-A3B-Maya-GGUF", "19701451adf39f4bdb364b020d4141dd9adc4d33"),
    ("peonist-ai/halogen-qwen4-35b-a3b-ht4", "b49f2a553122bd316b53a805952126355a44ea9e"),
    ("unsloth/DeepSeek-V4.1-Flash-1017-GGUF", "dfcee0ec8d6b874c6663eca0fc55d90ab32534c8"),
    ("Lucebox/DeepSeek-V4.1-Flash-1017-ROCMFP-GGUF", "ba58445f0818edfc69e680390bc9b4873af8a621"),
]

# Files that an engine pins by SHA-256 in its own code, not by a Hugging Face file.
PINNED = {
    "685d935986a030ba1965af5c1e06b55614c7778c821daae1917dde5d2152ff68": "Maya's DeepSeek vision tower (vision.bin), packed on"
    " the machine by tools/ds4/vision_pack.py from deepseek-ai/DeepSeek-V4.1-Flash-1017@1bae0e1088993b9b82de08f59de5be5a34e42170"
    " (model-00001-of-00048.safetensors)",
    "4df2e5ab2b47c064afbe662e16e4f06569877125c2d0e2123a4ac755266c664c": "Strata's tuned DFlash2 pack (TUNED_SHA256),"
    " made from incoai/Qwen3.8-Flash-Next-DFlash2@a22a1744e85c17364dcc54a6a420af7135d4c7f6",
}

token_file = os.path.expanduser("~/.cache/huggingface/token")
token = (
    Path(token_file).read_text().strip() if os.path.exists(token_file) else None
)  # orcarouter's repo is gated


def get(url):
    headers = {"User-Agent": "owl-sbom"} | (
        {"Authorization": "Bearer " + token} if token else {}
    )
    return json.load(
        urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=60)
    )


oids = {}
# Each repo at its pin and at main: a file from a newer commit than the pin still matches.
# Keep the order of REPOS (not a set): a file at two commits then gets the first pin on every run.
for repo, rev in dict.fromkeys((r, v) for r, pin in REPOS for v in (pin, "main")):
    sha = get(f"https://huggingface.co/api/models/{repo}/revision/{rev}")["sha"]
    for f in get(f"https://huggingface.co/api/models/{repo}/tree/{sha}?recursive=true"):
        if (f.get("lfs") or {}).get("oid"):
            oids.setdefault(f["lfs"]["oid"], []).append((repo, sha, f["path"]))

components = [
    {
        "type": e.get("type", "application"),
        "name": e["name"],
        "version": e["version"],
        "purl": e["purl"],
        "externalReferences": [
            {"type": "vcs" if "github" in e["url"] else "website", "url": e["url"]}
        ],
    }
    for e in ENGINES
]
unmatched = 0
for line in Path(SUMS).read_text().splitlines():
    digest, path = line.split(None, 1)
    path = path.strip()
    c = {
        "type": "data",
        "name": path,
        "hashes": [{"alg": "SHA-256", "content": digest}],
    }
    if digest in oids:
        # Identical files can sit in several folders (a shared shard): take the one with the same name.
        same = [
            m
            for m in oids[digest]
            if m[2].rsplit("/", 1)[-1] == path.rsplit("/", 1)[-1]
        ]
        repo, sha, hf_path = (same or oids[digest])[0]
        c |= {
            "type": "machine-learning-model"
            if path.endswith((".gguf", ".hgn", ".dfly2", ".bin"))
            else "data",
            "purl": f"pkg:huggingface/{repo}@{sha}",
            "version": sha,
            "externalReferences": [
                {
                    "type": "distribution",
                    "url": f"https://huggingface.co/{repo}/blob/{sha}/{hf_path}",
                }
            ],
        }
    elif digest in PINNED:
        c["properties"] = [{"name": "owl:origin", "value": PINNED[digest]}]
    elif path.startswith("halogen/npu/"):
        c["properties"] = [
            {
                "name": "owl:origin",
                "value": "fetched by halogen 0.21.0 at start (HALOGEN_NPU_MODELS)",
            }
        ]
    else:
        unmatched += 1
        c["properties"] = [
            {
                "name": "owl:origin",
                "value": "made on the machine by the engine's setup (no upstream file)",
            }
        ]
    components.append(c)

sbom = {
    "$schema": "http://cyclonedx.org/schema/bom-1.6.schema.json",
    "bomFormat": "CycloneDX",
    "specVersion": "1.6",
    "serialNumber": f"urn:uuid:{uuid.uuid4()}",
    "version": 1,
    "metadata": {
        "timestamp": datetime.now(UTC).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "component": {
            "type": "device",
            "name": "owl",
            "manufacturer": {"name": MACHINE["vendor"]},
            "properties": [
                {"name": f"owl:{k}", "value": v} for k, v in MACHINE.items()
            ],
        },
    },
    "components": components,
}
Path(OUT).write_text(json.dumps(sbom, indent=1))
print(
    f"{len(components)} components, {sum('purl' in c and 'huggingface' in c['purl'] for c in components)} matched "
    f"to Hugging Face, {unmatched} made on the machine"
)
