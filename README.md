# Owl

Owl runs local LLMs on a 128 GB AMD Strix Halo machine (gfx1151). Import one NixOS module.
Switch engines or models with `systemctl start`. Only one model runs at a time.

| Engine | Package | Port | Default model | Other models |
|---|---|---|---|---|
| [Halogen](https://github.com/peonist-ai/halogen-flash-server) | Rootless Podman, upstream image pinned by digest | 8731 | stock | long, abliterated, 27b, qwen4, inkling, flint |
| [Project Maya](https://github.com/mw00/project-maya) | Pinned source in a Nix FHS environment with ROCm | 8080 | deepseek | glm, glm-derisked, hy4, inkling, qwen4 |
| [gufo](https://github.com/gufo-org/gufo/blob/v0.45.0/flake.nix) | Upstream Nix `release` package | 8082 | qwen4 | qwen4-abliterated, deepseek41 |
| [Crucible](https://github.com/jaedync/crucible-strix-halo) | Rootless Podman, upstream image pinned by digest | 8790 | nemochonk | qwen4 |
| [DeepStrix](https://github.com/HawgAuto/DeepStrix) | Pinned source built with Nix, `hrx-loom` runtime | 8000 | deepseek41 | |
| [Kyojin](https://github.com/Yamz-Labs/kyojin) (`kyojin`) | Pinned upstream Nix build (ExLlamaV3 + ROCm wheels) | 8101 | glm | qwen38 |
| [Hipfire](https://github.com/warpfront/hipfire) (`hipfire`) | Pinned Rust source + precompiled gfx1151 kernels | 8102 | 27b | flash-next |
| [SuperROC](https://github.com/kingjones30/superroc) (`superroc`) | Pinned source built with Nix + ROCr CWSR patch | 8103 | qwen4 | nemochonk, flash-next |
| [hon6](https://github.com/hon6/hon6-qwen4-inference) (`hon6`) | Pinned source built with Nix (`libhon6rt.so`) | 8104 | qwen4 | |
| [GSQHalo.cpp](https://github.com/Aristo94/GSQHalo.cpp) (`gsqhalo`) | Pinned source built with Nix | 8105 | iq3xxs | iq3s |
| [CIRU](https://github.com/ciru-ai/Qwen3.8-Flash-CIRU-STRIX-IU4) (`ciru`) | Pinned upstream release binary + pinned ROCm libs | 8106 | hybrid | |
| [DwarfStar](https://github.com/antirez/ds4) (`ds4`) | Pinned source built with Nix | 8107 | nemochonk | qwen4, deepseek41 |
| [faf](https://github.com/Cheblan/faf) (`faf`) | Pinned source built with Nix (ROCm 10.1) | 8111 | thinkingcap-qwen4-35b | nemochonk-nano, thinkingcap-qwen38-flash-next |
| [Strixite](https://github.com/shawnshekari/strixite) (`strixite`) | Pinned source built with Nix (ROCm 10.1) | 8112 | qwen4-35b | qwen38-flash-next |
| [Osmos](https://github.com/mrsirg97-rgb/libosmos) (`osmos`) | Pinned source built with Nix (ROCm 10.1) | 8113 | nemochonk-nano | qwen4-35b, minicpm5 |
| [Spule](https://github.com/spule-dev/spule) (`spule`) | Pinned C++/HIP + Rust source built with Nix (ROCm 10.1) | 8114 | nemochonk-nano | |
| [Strigid](https://github.com/strigid-ai/strigid) (`strigid`) | Pinned source built with Nix (ROCm 10.1) | 8115 | nemochonk-nano | |
| [Ember](https://github.com/otheru-ai/ember) (`ember`) | Pinned source built with Nix (ROCm 10.1) | 8116 | deepseek-v4-flash-vision | deepseek-v4-flash |
| [EngineLab](https://github.com/hyukudan/strix-halo-engine-lab) (`enginelab`) | Pinned source built with Nix (ROCm 10.1) | 8117 | qwen38-flash-next | |
| [Loom](https://github.com/ROCm/hrx-system) (`loom`) | Pinned `hrx-loom` PyPI wheel | 8121 | qwen4 | nemochonk, qwen38 |
| [1bit engine](https://github.com/1bit-MONSTER/engine) (`onebit`) | Pinned release binary in Nix FHS env + HSA runtime | 8122 | qwen4 | qwen38-27b |
| [NAPKIN](https://github.com/mavizao/napkin) (`napkin`) | Pinned source + release blobs in FHS env (GPU + NPU) | 8123 | qwen4 | nemochonk, qwen38 |
| [Qwenox](https://github.com/IIIIIllllIIIIIlllll/Qwenox) (`qwenox`) | Pinned release binary in Nix FHS env | 8124 | qwen38 | qwen4 |
| [Strata](https://github.com/Niko1221/Strata) (`strata`) | Pinned release binaries in Nix FHS env | 8125 | qwen38 | qwen4 |
| [Atlas](https://github.com/Atlas-Inf/atlas) (`atlas`) | Pinned Rust + native HIP source built with Nix (ROCm 10.1) | 8126 | qwen4 | qwen38-27b |
| [Taranis](https://github.com/VincentBailly/taranis) (`taranis`) | Pinned patched `llama.cpp` + patched ROCr/HIP (ROCm 10.1) | 8127 | qwen38 | |
| [libstrix](https://github.com/asf0/libstrix) (`libstrix`) | Rootless Podman, upstream image pinned by digest | 8131 | qwen4-35b | nemochonk-nano |
| [vLLM-AMD](https://github.com/charlie12345/vLLM-AMD) (`vllmamd`) | Rootless Podman, `kyuz0` image pinned by digest | 8132 | inkling2-mini | |
| [vLLM](https://github.com/kyuz0/amd-strix-halo-vllm-toolboxes) (`vllm`) | Rootless Podman, upstream image pinned by digest | 8133 | qwen36-35b | gpt-oss-120b, qwen35-122b |
| [ExLlamaV3](https://github.com/vcruz305/exllamav3-amd) (`exllamav3`) | Pinned ExLlamaV3 + TabbyAPI source built with Nix | 8135 | qwen38-flash-next | |
| [hipEngine](https://github.com/shisa-ai/hipEngine) (`hipengine`) | Pinned PyPI sdist built with Nix + `hrx-loom` | 8136 | qwen4-35b | qwen38-flash-next, nemochonk-nano |
| [HaloFPX](https://github.com/julianmb/halofpx) (`halofpx`) | Pinned Vulkan release binary | 8137 | ornith15-35b | qwen38-27b |
| [llama.cpp (ROCm)](https://github.com/ggml-org/llama.cpp) (`llamacpp`) | Pinned source built with Nix (ROCm) | 8141 | qwen4-35b | nemochonk, qwen38-27b |
| [llama.cpp (Vulkan)](https://github.com/Nathanw1014/strix-halo-llamacpp) (`llamavulkan`) | Pinned fork built with Nix (Vulkan / Mesa RADV) | 8142 | qwen38-flash-next | qwen4-35b |
| [pwilkin](https://github.com/pwilkin/strix-halo) (`pwilkin`) | Pinned `llama.cpp` + patched ROCr/HIP (ROCm 10.1) | 8143 | qwen38-27b | qwen38-flash-next |
| [DeepRiver](https://github.com/BlackRiver-AI/DeepRiver-Flash-Server) (`deepriver`) | Pinned patched Gufo 0.43.0 built with Nix | 8144 | deepseek41 | |
| [Deepspire](https://github.com/DravenRayne/Deepspire-strix-halo) (`deepspire`) | Pinned patched Gufo 0.43.0 + EXL3 sidecar tools | 8145 | deepseek41 | deepseek41-iq2 |
| [Lemonade](https://github.com/lemonade-sdk/lemonade) (`lemonade`) | Pinned source built with Nix (`llamavulkan`/`llamacpp` backends) | 8146 | qwen38-27b | qwen36-35b |
| [Gufo extensions](https://github.com/franzmoca/hy4-gufo-extension) (`gufoext`) | Pinned Gufo 0.45.0 + `hy4flash` extension module | 8147 | hy41 | hy4 |

Every engine except Halogen is off by default (`services.owl.<name>.enable = true`). Review each engine's
definition in `nix/engines/` for model licenses, disk requirements, and security notes before enabling it:
`napkin` requires the XDNA 2 NPU; `vllmamd` uses a `kyuz0` container image because upstream's GHCR image is
private; `ember` uses abliterated checkpoints; `enginelab` permits loopback `planner_url` requests; `exllamav3`
runs TabbyAPI with `--disable-auth true` (exposing admin endpoints on the listening interface); and `kyojin`,
`superroc`, `strigid`, and `strata` can fetch remote image URLs from API requests.

Gufo’s `deepseek41` uses [DeepSeek V4.1 Flash 1214](https://github.com/gufo-org/gufo/blob/v0.44.0/docs/models/deepseek-v4.1-flash.md)
with the IQ2_XXS weights, image projector and DSpark drafter (about 306 GB on NVMe).
It streams experts through a 92 GiB cache with one session and a 131072-token context.
With the default Gufo model set to Qwen4, start it with `sudo systemctl start gufo-deepseek41`.

On a new DeepSeek revision, Owl rewrites the verified GGUF files sequentially to reduce
fragmentation on NVMe. This can add several minutes to the first start. Each file is replaced
only after its copy matches the original SHA-256. Allow about 127 GiB of temporary space for
the largest file. Owl skips symlinks and files that would leave less than 1 GiB free.
The existing per-source revision marker skips this work on later starts, including for
already installed revisions.

Crucible is off by default. To use it, set `services.owl.crucible.enable = true`. The `nemochonk` model needs about
66 GB of disk space and uses the Mistral 5 Ecosystem Open-Weight License. Read the license before you start it.
Crucible keeps conversation state in `~/.cache/crucible/states`. A stop can take up to 150 seconds while it saves this state.

DeepStrix is off by default. To use it, set `services.owl.deepstrix.enable = true`. It runs the official DeepSeek V4.1
Flash 1214 checkpoint without re-quantization and streams experts from NVMe. The checkpoint needs 476 GiB of disk space.
Owl pins v0.0.1 because [v0.0.2 can hang on tool calls](https://github.com/HawgAuto/DeepStrix/issues/2). The build targets a Zen 5 CPU.

## Choose a deployment

Set the BIOS UMA frame buffer to its minimum. Use a recent x86_64 NixOS kernel with AMD GPU firmware.
Check each model license before starting a service. Halogen requires its EULA. Allow about 120 GB
for the default model. Some models need several hundred GB.

For a dedicated machine, [build the complete UEFI image](docs/recovery.md). It includes Halogen, Maya
and gufo, starts Halogen and accepts SSH keys. Keep the commit ID and the public key with your backup.

### Add Owl to an existing NixOS host

Add Owl to the flake that defines your machine. Keep your hardware and boot configuration.

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.owl.url = "github:jwmoss/owl";
  inputs.owl.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, owl, ... }: {
    nixosConfigurations.halo = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        owl.nixosModules.default
        {
          services.owl = {
            enable = true;
            maya.enable = true;
            gufo.enable = true;
            # Halogen is enabled by default. To disable it, set halogen.enable = false.
            defaultEngine = "maya";
            maya.model = "deepseek";
          };
        }
      ];
    };
  };
}
```

From that flake directory, run `sudo nixos-rebuild boot --flake .#halo` and reboot once.
Owl sets the GPU memory limits, checks the GPU and waits for 100 GiB of free memory.
It creates the `owl` account and stores weights in `/home/owl/models` (`services.owl.modelsDir`). Set `services.owl.user`
to use an existing account. Keep Hugging Face credentials in that user's `~/.cache/huggingface/token`.

**The APIs have no authentication.** They listen on all interfaces. Keep the firewall enabled.
Set `services.owl.openFirewall = true` only on a trusted network.

## Switch models

For a 1,048,576-token context, start `halogen-long`. It reuses the stock files and applies static YaRN to all prompts.
Remove any global `HALOGEN_KV_POOL_POSITIONS` override before using this profile. It needs a pool of at least 1,048,576 positions.
Check `/health` for the active context before selecting a client profile. Both profiles use the same model ID.
Start `halogen` to restore native context when stock is the configured model.

```sh
sudo systemctl start gufo
sudo systemctl start maya-glm
sudo systemctl start halogen-qwen4
sudo systemctl start maya
journalctl -fu maya
```

The engine name selects its configured model. For another model use `<engine>-<model>`.
The first start downloads the model and Maya builds its HIP engine. Later starts reuse those files.
Use `--no-block` with systemctl to return immediately. If a guest model fails repeatedly, Owl
starts the boot engine again. To change the boot choice, edit the flake and run
`sudo nixos-rebuild switch --flake .#halo`. To update Owl, run `nix flake update owl` first.

Set an engine's `port` or `environment` in its settings. For example,
`services.owl.halogen.environment.HALOGEN_TOP_K = "20";`.
Values in Nix are public. Keep secrets out of them. Set `services.owl.vision = false` to disable
the Halogen vision tower.

| Option | Default | Use |
|---|---|---|
| `modelsDir` | `<user home>/models` | Model weights. The engines wait until its file system is mounted. |
| `npuModels` | `[ ]` | Halogen NPU models. A list loads the `amdxdna` driver and the fabric clock service. |
| `ttmPagesLimit` | `29637703` | System RAM that the GPU can map, in 4 KiB pages (about 113 GiB). |
| `minFreeMemoryGiB` | `100` | Free memory that an engine waits for before it starts. |
| `backup.target` | `null` | Model store folder. A timer copies each engine folder there. |
| `backup.startAt` | `"weekly"` | When the backup runs, in systemd calendar format. |

To back up the models, mount the store with NixOS `fileSystems` and set `backup.target`.
The `owl-backup` service copies each engine folder to `<target>/<engine>` and never deletes a file.
It writes `.done` after a complete copy. After a failed copy it mounts a stale NFS share again and tries again.
Run `systemctl start owl-backup` for a copy now.

## Test the running API

```sh
curl -fsS http://127.0.0.1:8080/v1/models
python3 bench/shared.py --url http://127.0.0.1:8080 --out /tmp/owl.json
```

Use Python 3.11 or later. The benchmark sends a warm-up and five chat requests.
[Earlier results](docs/benchmarks/README.md) come from the Ubuntu installation.

## Migrate from Ubuntu

Back up your weights before installing NixOS. Keep the original disk until you verify the copy.
With your model store mounted at `/mnt/model-cache`, run these commands as the model owner.
Use the same paths as the old backup. No command deletes weights.

```sh
# On Ubuntu
mountpoint -q /mnt/model-cache || exit 1
for engine in halogen maya gufo; do
  [ -d "$HOME/models/$engine" ] || continue
  target="/mnt/model-cache/owl/$engine"
  mkdir -p "$target" || exit 1
  if [ -f "$target/.done" ]; then mv "$target/.done" "$target/.previous" || exit 1; fi
  rsync -rlt --exclude=slots/ --exclude='.owl-*' "$HOME/models/$engine/" "$target/" || exit 1
  touch "$target/.done" || exit 1
done

# On NixOS, before the first engine start
mkdir -p "$HOME/models"
for engine in halogen maya gufo; do
  source="/mnt/model-cache/owl/$engine"
  [ -f "$source/.done" ] || continue
  rsync -rlt --exclude=.done --exclude=.previous --exclude='.owl-*' "$source/" "$HOME/models/$engine/" || exit 1
done
```

Use NixOS `fileSystems` to mount NFS and `services.tailscale.enable` for optional Tailscale access.
The module does not grant sudo access.

## Releases

Run `nix flake check` to evaluate NixOS and check the service scripts without a GPU.
Dependabot groups GitHub Actions updates weekly. Renovate checks stable engine tags every six hours
and on manual runs. It opens one PR per engine, refreshing the Nix lock or the Halogen fabric checksum
and image digest.
Review the checks and test on Strix Halo before merging. Renovate does not update Crucible: change its version and image digest
in `nix/catalog.nix` together. CI runs `.github/check-halogen-pins.sh`, which compares Halogen's
image digest and stock checkpoint checksums with ghcr and Hugging Face. Nixpkgs, ROCm, preview images and model
weights stay pinned until you change them. No action deploys to your machine.
After checks pass on main, GitHub publishes runtime changes as patch releases starting at
`v1.0.0`. Documentation changes do not trigger a release. The version series restarted with the
NixOS port. For the last Ubuntu code, use [d9700a5](https://github.com/jwmoss/owl/tree/d9700a5598475348019b9078d0fd1b8a3ac84513).

[License](LICENSE)
