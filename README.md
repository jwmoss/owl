# Owl

Owl runs local LLMs on a 128 GB AMD Strix Halo machine (gfx1151). Import one NixOS module.
Switch engines or models with `systemctl start`. Only one model runs at a time.

| Engine | Package | Port | Default model | Other models |
|---|---|---|---|---|
| [Halogen](https://github.com/peonist-ai/halogen-flash-server) | Rootless Podman, upstream image | 8731 | stock | abliterated, 27b, qwen4, inkling, flint |
| [Project Maya](https://github.com/mw00/project-maya) | Pinned source in a Nix FHS environment with ROCm | 8080 | deepseek | glm, glm-derisked, hy4, inkling, qwen4 |
| [gufo](https://github.com/gufo-org/gufo/blob/v0.42.0/flake.nix) | Upstream Nix `release` package | 8082 | qwen4 | deepseek41 |

## Configure NixOS

Set the BIOS UMA frame buffer to its minimum. Use a recent x86_64 NixOS kernel with AMD GPU firmware.
Check each model license before starting a service. Halogen requires its EULA. Allow about 120 GB
for the default model. Some models need several hundred GB.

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
It creates the `owl` account and stores weights in `/home/owl/models`. Set `services.owl.user`
to use an existing account. Keep Hugging Face credentials in that user's `~/.cache/huggingface/token`.

**The APIs have no authentication.** They listen on all interfaces. Keep the firewall enabled.
Set `services.owl.openFirewall = true` only on a trusted network.

## Switch models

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
the Halogen vision tower. Set `services.owl.npuModels` to the Halogen NPU model list to enable
the NPU and the fabric clock service.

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
for engine in halogen maya gufo; do
  [ -d "$HOME/models/$engine" ] || continue
  target="/mnt/model-cache/owl/$engine"
  mkdir -p "$target" && rsync -rlt --exclude=slots/ "$HOME/models/$engine/" "$target/" && touch "$target/.done"
done

# On NixOS, before the first engine start
mkdir -p "$HOME/models"
for engine in halogen maya gufo; do
  source="/mnt/model-cache/owl/$engine"
  [ -f "$source/.done" ] && rsync -rlt --exclude=.done "$source/" "$HOME/models/$engine/"
done
```

Use NixOS `fileSystems` to mount NFS and `services.tailscale.enable` for optional Tailscale access.
Owl does not change sudo access or install an operating system.

## Releases

Run `nix flake check` to evaluate NixOS and check the service scripts without a GPU.
Dependabot groups GitHub Actions updates weekly. On Mondays and manual runs, the
[Owl workflow](https://github.com/jwmoss/owl/actions/workflows/ci.yml) also compares the three engine pins
with upstream tags. Review the run summary before changing a pin and its checksum.
After checks pass on main, GitHub publishes runtime changes as patch releases starting at
`v1.0.0`. Documentation changes do not trigger a release. The version series restarted with the
NixOS port. For the last Ubuntu code, use [d9700a5](https://github.com/jwmoss/owl/tree/d9700a5598475348019b9078d0fd1b8a3ac84513).

[License](LICENSE)
