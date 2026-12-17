# 3. Inference engines and models

Each engine uses almost all of the 128 GB, so only one runs at a time.
Each engine is a systemd service, and the services conflict, so starting one stops the others.

| Service | Engine | Model | Port | Access | Playbook |
|---------|--------|-------|------|--------|----------|
| `strata` | [Strata](https://github.com/Niko1221/Strata) | Qwen3.8-Flash-Next IQ3_S, 128K context, or another preset (`strata_preset`) | 8081 | LAN, API key | `strata.yml` |
| `halogen` | [halogen](https://github.com/peonist-ai/halogen-flash-server) (Podman, closed-source EULA) | Qwen3.8-Flash-Next halogen v2 (4.16 bpw) or the abliterated r2 (`halogen_model`) | 8731 | LAN, no key | `halogen.yml` |
| `maya` | [Project Maya](https://github.com/mw00/project-maya) | DeepSeek-V4.1-Flash-1214 Maya-XS or GLM-5.3-Flash Maya-S; `maya_model` picks one | 8080 | LAN, no key | `maya.yml` |
| `gufo` | [gufo](https://github.com/gufo-org/gufo) (Podman) | Qwen4 35B-A3B UD-Q4_K_XL or DeepSeek V4.1 Flash UD-IQ2_XXS; `gufo_model` picks one | 8082 | LAN, no key | `gufo.yml` |

Each engine has its own port (`engine_ports`). Only the running engine answers, so a client that asks a stopped
engine gets a connection error, not an answer from another model. Point each client model at its engine's port,
for example `http://<machine>:8080/v1` for Maya. halogen and Maya use their published ports; Strata and gufo
publish 8080 too, so they get 8081 and 8082. Over Tailscale, use the machine's tailnet name with the same port.
With `tailscale.yml`, Tailscale Serve also gives the default engine an HTTPS address: `https://<machine>.<tailnet>.ts.net/v1`.
Turn on HTTPS certificates in the Tailscale admin console (DNS page) first.

The table shows Owl's configured models. Read [group_vars/all.yml](../ansible/inventory/group_vars/all.yml) for the Maya and Strata versions, and [roles/halogen/defaults/main.yml](../ansible/roles/halogen/defaults/main.yml) for halogen's versions and model catalog.

## Switch engines

`default_engine` (`halogen`) is the engine that starts at boot. Run these from `ansible/` after the setup:

```sh
ansible-playbook engine.yml -e default_engine=maya     # maya starts now and at boot; the engine that runs stops
ansible-playbook engine.yml                            # back to default_engine from your settings
ansible-playbook maya.yml -e maya_model=deepseek       # Maya serves another of its models
```

`engine.yml` downloads and sets up nothing, so it takes only the model's load time.
To keep a choice, set `default_engine` or `maya_model` in `ansible/config.yml` (or, for one machine,
`ansible/inventory/host_vars/<host>.yml`). Without that, the next run of an engine's playbook goes
back to your settings.

If an engine fails 4 times in 15 minutes, systemd starts the engine that is enabled at boot.
Read why on the machine: `journalctl -u <engine>`. Clear the failure with `sudo systemctl reset-failed <engine>`.

Only Strata has an API key. The other engines are open to your network without a key, so run them only on a trusted network.

Maya leaves 1024 MiB of GPU memory free beside its expert pool, its own value on a Linux APU.
If a model fails to load, set a larger reserve in MiB with `maya_vram_reserve_mib`, for example `4096`.
Setup skips the optional speed calibration.

## Other models and memory limits

An engine can support more models than its Owl role configures. These are separate choices:

- The engine version controls which model formats and features the software supports.
- The model files control the base model, quantization and any abliteration.
- The Ansible role controls which files to download and which model the service starts.

These examples come from the upstream versions linked below. They do not list every supported model.

| Engine | Additional upstream choices | Owl configuration |
|--------|-----------------------------|-------------------|
| [Strata](https://github.com/Niko1221/Strata/blob/v0.2.13/README.md#models) | Qwen3.6-35B-A3B; other Qwen Flash quants; DeepSeek-V4.1-Flash | `strata_presets` is the catalog; `strata_install` lists the presets to set up. Read [Swap models](#swap-models). |
| [Maya](https://github.com/mw00/project-maya/blob/v1.1.58/docs/MODELS.md) | Other GLM-5.3-Flash and DeepSeek quants, full GLM-5.3, MiniMax-M3.1-Flash and Qwen Flash | `maya_models` is the catalog; `maya_install` lists the models to set up. Read [Swap models](#swap-models). |
| [halogen](https://github.com/peonist-ai/halogen-flash-server/blob/v0.20.1/docs/NPU.md) | Qwen3.8-27B (dense); Qwen4-35B-A3B; Inkling-2-Mini and Flint previews; small NPU classifiers, embeddings, rerankers and moderation models | `halogen_models` is the catalog (`27b`, `qwen4`, `inkling`, `flint`), `halogen_install` lists the models to download, and `halogen_model` is the one the service serves. `halogen_npu_models` selects the NPU sidecars. |

Do not treat upstream support as a successful test on this machine. Additional model families need Ansible download, launch and test support.
An engine update does not change Owl's selected model family. An environment override does not replace the role's download and launch configuration.

## Swap models

`maya_models` and `strata_presets` in `ansible/inventory/group_vars/all.yml` are the catalog: every model Owl knows,
with its settings. A machine lists the names to set up in `maya_install` and `strata_install`, and serves one of them:

| Engine | Catalog | Models to set up | Model it serves | Model files |
|--------|---------|------------------|-----------------|-------------|
| Maya | `maya_models` | `maya_install` | `maya_model` | `~/models/maya`, passed as `--models-dir` |
| gufo | `gufo_models` | `gufo_install` | `gufo_model` | `~/models/gufo`, read-only in the container as `/models` |
| Strata | `strata_presets` | `strata_install` | `strata_preset` | `~/models/strata`, passed as `--data-dir` |

Set the lists in your host_vars, for example `maya_install: [deepseek, glm, inkling]`. Add a model that is not in the
catalog to the catalog in `all.yml`, so every machine gets the same settings for it.

Swap the served model with one command. If the engine runs, the playbook restarts it with the new model. A swap copies and downloads nothing.

```sh
ansible-playbook maya.yml -e maya_model=glm
ansible-playbook maya.yml -e maya_model=glm-derisked -e maya_start=true   # serve it now; the other engine stops
ansible-playbook strata.yml -e strata_preset=<name>
ansible-playbook gufo.yml -e gufo_model=deepseek41 -e gufo_start=true
```

Each model can have an `env` map. The service gets `maya_env` or `strata_env`, then the served model's `env`:

```yaml
maya_models:
  glm: { model: glm-maya-s, env: { NAME: "value" } }
```

To keep a swap, set `maya_model`, `strata_preset` or `gufo_model` in `ansible/config.yml` (or a host_vars file).
The Strata API key is per preset: `~/.local/bin/strata launch --show-key --preset <preset>`.

### Model files and the model store

Every engine keeps its files in `models_dir/<engine>` (`~/models/halogen`, `~/models/maya` ...), set with the engine's
own option: `--local-dir`, `--models-dir` or `--data-dir`. Hugging Face's own cache
(`~/.cache/huggingface/hub`) is not used: each engine downloads into its own layout and builds index files beside it.

The model store is optional. Set `model_cache_nfs` to an NFS share in your host_vars, for example
`<nas-ip>:/mnt/user/huggingface`, or a Tailscale name such as `tower:/mnt/user/huggingface` after `tailscale.yml`.
Two playbooks use it. They mount it at `/mnt/model-cache` and keep the files in `owl/<engine>` on the share.
The engine setups do not use the share, so a share that is down does not stop a setup.

```sh
ansible-playbook backup.yml               # save models_dir to the share, after a new model
ansible-playbook restore.yml site.yml     # a fresh machine: copy the share back, then set up
```

- Every model in your lists stays on the SSD, and the share is its backup. To use less SSD space, list fewer models.
- The copy skips files the share has, and it deletes nothing on the share.
- `owl/<engine>/.done` marks a complete copy of that engine's folder.
- The share unmounts after 10 idle minutes, and the next access mounts it again. An Unraid user share can change
  its file IDs, and a mount that stays up then gives "Stale file handle". A new mount gets new file handles.
- A swap only restarts the engine on another model. It copies nothing.
- The engines always run from the SSD: over 1 Gbps a model loads too slowly to run from the share.
  A copy of 100 GB takes about 15 minutes on the LAN and about 30 minutes over Tailscale.

### Maya models

"On owl" is the [VRAM Calculator](https://vramcalculator.com/project-maya-calculator/?fam=glm&unified=strix-halo-395-128&ram=128&ctx=262144&os=linux)'s
estimate at 256K context, not a measurement. Owl tests `deepseek-1214-maya-xs`, `glm-maya-s` and `glm-maya-m-derisked`.
Every model reads pictures: the setup gets the model's vision encoder (about 1.1 GB).
Qwen4 is the exception: it reads text only, because Maya's setup does not get its picture reader yet.
Set a model's context in tokens with `context`, for example
`glm: { model: glm-maya-s, context: 524288 }`. Without it, Maya uses 32K.

| Model | `model` | On owl |
|-------|---------|--------|
| DeepSeek-V4.1-Flash-1214 | `deepseek-1214-maya-xs` (`deepseek`, the default). Its refusal ablation is off until a request or the Models page turns it on | Runs from memory |
| DeepSeek-V4.1-Flash-1214 | unsloth's GGUFs, `deepseek-1214-ud-iq1_s` to `deepseek-1214-ud-q8_k_xl` | Not tested on owl |
| GLM-5.3-Flash | `glm-maya-xs`, `glm-maya-s` (`glm`), `glm-maya-s24` | Runs from memory |
| GLM-5.3-Flash | `glm-maya-m`, `glm-maya-m-derisked`, `glm-maya-l`, `EXL3-3.05bpw`, `EXL3-4.05bpw`, `EXL3-sc_4.10bpw` | Reads experts from SSD |
| GLM-5.3 (744B) | `GLM-5.3-Maya-XS`, `GLM-5.3-UD-IQ2_M` | Reads experts from SSD |
| MiniMax-M3.1-Flash (non-commercial license) | `minimax-maya-xs` | Runs from memory |
| MiniMax-M3.1-Flash (non-commercial license) | `minimax-maya-s` | Reads experts from SSD |
| Qwen-3.8-Flash-Next | `cyber-frost`, `qwen-ud-iq2_xs` | Runs from memory |
| Qwen4-35B-A3B, on Maya's own engine `maya-qwen4moe` (Project Maya Attribution License) | `qwen4-ud-q4_k_xl` (`qwen4`) and the other unsloth quants (`qwen4-ud-iq1_s` to `qwen4-bf16`) | Runs from memory |

A model's `model` holds all the `--model` options of `maya.sh`. For DeepSeek's unsloth files, set `model` to a value such as
`deepseek-1214-ud-iq1_m`. `./maya.sh --help` lists the `--ds4-quant`, `--mm3-quant` and `--qwen-quant` values.

### Strata presets

Each `strata_presets` item names a `--family` and a `--model` of `strata launch`, and optionally a `context` and an `env`.
Run `~/.local/bin/strata launch --model x --plan` on the machine to list the model names.
Every preset reads pictures: the setup passes `--vision gpu`, so Strata gets each model's picture reader.

| Preset | Model | Download |
|--------|-------|----------|
| `qwen` (default) | Qwen3.8-Flash-Next IQ3_S | 84 GB |

### gufo models

Gufo's extensions pin the same files as Owl: Gufo's [model pages](https://github.com/gufo-org/gufo/tree/main/docs/models)
name them. Owl pins each Hugging Face revision in `all.yml`, so Renovate opens a PR for a new revision.
aria2c puts the files in `~/models/gufo/<repo name>` and checks the SHA-256 of each file.
Each `gufo_models` item has its `sources` (for each Hugging Face repo: the repo, the revision and the files), the
`gufo serve` options (`args`), the `context` and the `gufo bench` options for `owl-bench` (`bench`).

| Name | Model | Download | Draft |
|------|-------|----------|-------|
| `qwen4` (default) | Qwen4 35B-A3B UD-Q4_K_XL (Apache-2.0), reads pictures | 37 GB | gufo's DFlash2 drafter (`gufo-org/Qwen4-35B-A3B-DFlash2-GGUF`) |
| `deepseek41` | DeepSeek V4.1 Flash, unsloth's UD-IQ2_XXS (MIT), reads pictures. The weights do not fit in memory: gufo reads the routed experts from the SSD. | 306 GB | Lucebox's DSpark drafter |

gufo 0.41.0 removed DeepSeek V4 Flash (`deepseek4`). DeepSeek V4.1 Flash replaces it.

Maya's [memory guide](https://github.com/mw00/project-maya/blob/v1.1.58/docs/MEMORY.md) lists these options.
The memory figures are upstream recommendations at the documented context, not results from Owl tests.

| Model and quant | Download | Recommended memory | On a 128 GB Strix Halo |
|-----------------|----------|--------------------|-----------------------|
| GLM-5.3-Flash Maya-XS | 73 GB | 88 GB | Fits by the upstream guide; not tested by Owl |
| GLM-5.3-Flash Maya-S | 97 GB | 128 GB | Upstream lists 128 GB; not tested by Owl |
| MiniMax-M3.1-Flash Maya-XS | 93 GB | 128 GB | Upstream lists 128 GB; not tested by Owl |
| Full GLM-5.3 Maya-XS | 170 GB | 192 GB | Some experts must come from SSD; not tested by Owl |

Strix Halo shares memory between the CPU and GPU. Count that memory once.
Download size is not the memory requirement. DeepSeek's download includes n-gram tables that stay on SSD.
Longer contexts need more memory. Run only one large engine at a time.

## Switch engines

```sh
ssh <user>@<host> sudo systemctl start maya      # stops the running engine, starts the Maya model
ssh <user>@<host> sudo systemctl start halogen   # back to Qwen
```

A large model takes some minutes to load. `GET /health` answers when it is ready.
Each service waits until about 100 GiB is free, because the GPU driver frees the last engine's memory some seconds after it stops.

Follow an engine's log: `ssh <user>@<host> journalctl -u halogen -f`.

## Use the APIs

All engines have an OpenAI-compatible `/v1/chat/completions`. Strata also has an Anthropic-compatible API.

Show the Strata API key on the server:

```sh
~/.local/bin/strata launch --show-key --preset qwen  # or another preset
```

## Model sources

All files come from Hugging Face. The engines pin the revisions, and Strata and Maya check each file's SHA-256.

| Engine | Files | Repository |
|--------|-------|------------|
| Strata | Qwen3.8-Flash-Next IQ3_S (84 GB) | [ISTA-DASLab/Qwen3.8-Flash-Next-GSQ-RCO-GGUF](https://huggingface.co/ISTA-DASLab/Qwen3.8-Flash-Next-GSQ-RCO-GGUF) |
| halogen | v2 checkpoint and lookup table (about 120 GB) | [peonist-ai/halogen-qwen3.8-flash-next](https://huggingface.co/peonist-ai/halogen-qwen3.8-flash-next) |
| halogen (`abliterated` in `halogen_install`) | Abliterated r2 checkpoint (about 89 GB) | [Quat3rnion/halogen-qwen3.8-flash-next-v2-abliterated](https://huggingface.co/Quat3rnion/halogen-qwen3.8-flash-next-v2-abliterated) |
| halogen (`27b` in `halogen_install`) | Qwen3.8-27B ht4 and vision tower (about 14 GB) | [peonist-ai/halogen-qwen3.8-27b-ht4](https://huggingface.co/peonist-ai/halogen-qwen3.8-27b-ht4) |
| halogen (`qwen4` in `halogen_install`) | Qwen4-35B-A3B ht4, lookup table, draft head and vision tower (about 40 GB) | [peonist-ai/halogen-qwen4-35b-a3b-ht4](https://huggingface.co/peonist-ai/halogen-qwen4-35b-a3b-ht4) |
| halogen (`inkling` in `halogen_install`) | Inkling-2-Mini preview (about 19 GB) | [peonist-ai/halogen-inkling-2-mini](https://huggingface.co/peonist-ai/halogen-inkling-2-mini) |
| halogen (`flint` in `halogen_install`) | Flint 1.1 int4 (about 25 GB) | [RecursiveSI/flint-v1.1-int4](https://huggingface.co/RecursiveSI/flint-v1.1-int4) |
| Maya | DeepSeek-V4.1-Flash-1214 Maya-XS, DSpark drafter and vision tower (about 283 GB) | [peasantsmith/DeepSeek-V4.1-Flash-1214-Maya-GGUF](https://huggingface.co/peasantsmith/DeepSeek-V4.1-Flash-1214-Maya-GGUF) |
| Maya | GLM-5.3-Flash Maya-S (about 97 GB) | [peasantsmith/GLM-5.3-Flash-Maya-GGUF](https://huggingface.co/peasantsmith/GLM-5.3-Flash-Maya-GGUF) |
| Maya (`qwen4` in `maya_install`) | Qwen4-35B-A3B UD-Q4_K_XL (about 25 GB) and its engram table (about 12 GB) | [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF), [peasantsmith/Qwen4-35B-A3B-Maya-GGUF](https://huggingface.co/peasantsmith/Qwen4-35B-A3B-Maya-GGUF) |

halogen has a catalog like Maya and Strata: `halogen_models` in
[roles/halogen/defaults/main.yml](../ansible/roles/halogen/defaults/main.yml) lists the checkpoints,
`halogen_install` the ones to download, and `halogen_model` the one the service serves. Each entry can set its
`repo`, `revision`, `include`/`exclude` files, `checkpoint`, `vision` file, `image` tag, `env` and `podman_args`.
Stock is downloaded whenever an installed model sets `needs_stock: true`, because its lookup table, drafter and
tokenizer serve the other Flash-Next checkpoints. Swap with `ansible-playbook halogen.yml -e halogen_model=<name>`;
the name must already be in `halogen_install`.

| Name | Model | Needs |
|---|---|---|
| `stock` | peonist-ai's Qwen3.8-Flash-Next v2 | — |
| `abliterated` | The uncensored build: the stock v2 checkpoint with the refusal direction from orcarouter's uncensored fine-tune transplanted into 149 tensors. Speed and memory stay the same. The playbook pins the r2 revision, the one validated against the stock lookup table and tokenizer, and checks the file's SHA-256. | stock companions |
| `27b` | Qwen3.8-27B, the dense model that the 0.21.0 image and later serve. It carries its own tokenizer in `models_dir/halogen/27b`. | 0.21.0 image or later |
| `qwen4` | Qwen4-35B-A3B (Apache-2.0) in halogen's 4-bit format, with its lookup table, draft head, vision tower and tokenizer in `models_dir/halogen/qwen4` (about 40 GB). | 0.22.2 image or later |
| `inkling` | Thinking Machines' Inkling-2-Mini preview (about 19 GB), with images and its full context. Its files live in `models_dir/halogen/inkling`. | `0.20.7-inkling-preview` image |
| `flint` | RecursiveSI's Flint 1.1 preview (about 25 GB). The engine loads its int4 safetensors. | `0.21.0-flint-preview` image |

To add a community Flash-Next checkpoint that reuses the stock companions, add one entry under
`halogen_models` in the role defaults. Do not redefine `halogen_models` in `config.yml`: a variable
replaces the whole catalog instead of adding to it.

```yaml
swift:
  repo: Quat3rnion/halogen-swift1.5-qwen3.8-flash-next-v2
  revision: "<commit or tag>"
  include: [qwen38-flash-next-v2-swift15.hgn]
  checkpoint: qwen38-flash-next-v2-swift15.hgn
  vision: qwen38-flash-next-vision.hgn
  needs_stock: true
```

Then set `halogen_install: [stock, swift]` and `halogen_model: swift` in `config.yml`.

halogen reads pictures with `halogen_vision: true`, the default. The playbook downloads the vision file
(about 0.9 GB) with the checkpoint and passes it as `HALOGEN_VISION_TOWER`. It works with the abliterated build too.
The vision file uses about 2 GiB of memory. Send a picture as a `data:` URL or as base64: halogen refuses `http(s)` URLs.
Set `halogen_vision: false` for text only.

### halogen on the NPU

halogen can serve small models on the NPU beside the Flash model on the GPU, on the same port.
Name them in `halogen_npu_models`, for example `decider-0.8b,qwen3-embedding-0.6b,qwen3-reranker-0.6b,qwen3guard-gen-0.6b,qwen3.5-2b`.
The request's `model` picks the NPU model, on `/v1/embeddings`, `/v1/rerank`, `/v1/systemone` and the others.
[halogen's NPU page](https://peonist.ai/halogen/docs/NPU/) lists the models and the request shapes.

The playbook then does three things:

- It passes `/dev/accel/accel0` to the container.
- It installs halogen's `halogen-fabric-clock` unit. GPU and NPU work at once can hang Strix Halo unless the GPU
  fabric clock is held ([ROCm/TheRock#8709](https://github.com/ROCm/TheRock/issues/8709)).
  The hold costs about 1 W. Install your vendor's newest BIOS too.
- It lets halogen fetch the NPU models (a few GB) into `~/models/halogen/npu` on its first start.

The NPU models use about 8 GiB of memory more, and the Flash model is a little slower while the NPU works.

### Engine settings

Each engine has an `<engine>_env` setting, for example `halogen_env` or `maya_env`. Its entries go to the engine
as environment variables, with `-e` for a container and `Environment=` for a host service. For halogen, use the names in
[halogen's flags](https://peonist.ai/halogen/docs/FLAGS/):

```yaml
# ansible/inventory/host_vars/<host>.yml
halogen_env:
  HALOGEN_WEIGHTS_LOCK: "1" # keep the Flash model in memory while NPU models work
```

The Qwen3.8-Flash-Next models (`stock` and `abliterated`) get the model card's thinking-mode sampling by default:
`HALOGEN_TEMPERATURE=1.0`, `HALOGEN_TOP_P=0.95` and `HALOGEN_TOP_K=20`. The image itself decodes greedy. These values
fill only the fields that a request does not send, so a request with `temperature: 0` stays greedy. To get greedy
decoding for all requests, set `halogen_flash_next_sampling: {}`.

## Measured on a GMKtec EVO-X2 (128 GB)

The latest run, with each engine's bench, versions and model hashes: [benchmarks/2026-11-29.md](benchmarks/2026-11-29.md).

## Test

`ansible/test.yml` starts each installed engine, waits for its model, sends one chat request and checks the answer.
It fails if no requested engine is installed. It starts the default engine again after a test failure.
For halogen, it also checks that each configured NPU model appears with the NPU backend.
It sends requests to configured `decider-0.8b`, `qwen3-embedding-0.6b`, `qwen3-reranker-0.6b`, `qwen3guard-gen-0.6b` and `qwen3.5-2b` models.
Other NPU models get the backend check only.

```sh
cd ansible
ansible-playbook test.yml                                # all engines that you installed
ansible-playbook test.yml -e '{"engines": ["halogen"]}'
```

## Use with pi

[pi](https://github.com/earendil-works/pi) can use all engines through one `owl` provider in `~/.pi/agent/models.json`.
All engines share one address, so a model answers only while its engine runs. Strata needs its API key; the other engines ignore it.
Maya serves one model at a time and ignores the request's `id`, so the ids only tell its models apart in pi.

```json
{
  "providers": {
    "owl": {
      "baseUrl": "https://<machine>.<tailnet>.ts.net/v1",
      "api": "openai-completions",
      "apiKey": "<Strata API key>",
      "models": [
        { "id": "halogen-qwen3.8-flash-next", "name": "halogen-qwen3.8-flash-next",
          "reasoning": true, "input": ["text", "image"], "contextWindow": 262144, "maxTokens": 32768,
          "thinkingLevelMap": { "off": "none", "xhigh": "xhigh" } },
        { "id": "qwen3.8-flash-next-iq3_s", "name": "strata-qwen3.8-flash-next",
          "reasoning": true, "contextWindow": 131072, "maxTokens": 32768 },
        { "id": "glm-5.3-flash", "name": "owl-maya-glm-5.3-flash",
          "reasoning": true, "contextWindow": 32768, "maxTokens": 16384 }
      ]
    }
  }
}
```

Start pi with a model's name. Add `:low` for less thinking (halogen defaults to `xhigh`):

```sh
pi --model halogen-qwen3.8-flash-next
pi --model owl-maya-glm-5.3-flash -p "What is 17 times 3?"   # one answer, then exit
```

A shorter system prompt makes the first answer faster. These flags remove parts of it:

| Flag | Removes |
|------|---------|
| `-ns` | skills |
| `-nc` | AGENTS.md and CLAUDE.md |
| `-ne` | extensions |
| `--no-mcp` | MCP servers and their tools |
| `-np` | prompt templates |
| `-nt` | all tools (plain chat) |

```sh
pi --model halogen-qwen3.8-flash-next -ns -nc -ne --no-mcp -np
```
