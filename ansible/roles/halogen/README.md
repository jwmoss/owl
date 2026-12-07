# Ansible Role: halogen

Installs [halogen-flash-server](https://github.com/peonist-ai/halogen-flash-server) on an AMD
Strix Halo machine, downloads the checkpoints it should serve, and runs one as a systemd
service on port 8731.

The role is data-driven: every checkpoint is an entry in `halogen_models`. Adding a model is
usually a catalog entry, not a task edit.

## Requirements

- A Ryzen AI Max+ 395 with about 128 GB of memory, and Ubuntu Server 26.04 LTS after
  `ubuntu.yml`.
- `models_dir` set (default `~/models`).
- `engine_ports.halogen` set (default `8731`).

## Role Variables

| Variable | Default | What it does |
|---|---|---|
| `halogen_image` | `ghcr.io/peonist-ai/halogen-flash-server:0.22.2` | Image the service runs |
| `halogen_models` | `stock`, `abliterated`, `27b`, `qwen4`, `inkling`, `flint` | Catalog of checkpoints |
| `halogen_install` | `[stock]` | Names to download |
| `halogen_model` | `stock` | Name the service serves |
| `halogen_vision` | `true` | Pass the selected model's vision file |
| `halogen_npu_models` | `""` | Comma-separated NPU sidecars |
| `halogen_npu_repo` | `peonist-ai/halogen-qwen3.8-flash-next` | Repo the NPU files come from |
| `halogen_env` | `{}` | Extra `HALOGEN_*` environment variables |
| `halogen_weights_revision` | pinned commit | Stock checkpoint revision |
| `halogen_abliterated_revision` | pinned commit | Abliterated checkpoint revision |
| `halogen_abliterated_sha256` | pinned hash | Abliterated checkpoint checksum |

A catalog entry can set:

| Key | What it does |
|---|---|
| `repo` | Hugging Face repository |
| `revision` | Commit or tag to pin |
| `include` / `exclude` | Files to download or skip |
| `checkpoint` | File the engine serves (`""` for a non-`.hgn` model) |
| `local_dir` | Subfolder under `models_dir/halogen` (the folder the service sees) |
| `vision` | Vision file for `HALOGEN_VISION_TOWER` |
| `image` | Image tag for this model (defaults to `halogen_image`) |
| `env` | Extra environment variables for this model |
| `podman_args` | Extra arguments to `podman run` |
| `sha256` | Verify a single-file download with aria2 |
| `needs_stock` | Download stock's lookup table, drafter and tokenizer too |

Stock is downloaded whenever an installed model sets `needs_stock: true`, because its lookup
table, drafter and tokenizer serve every Flash-Next checkpoint. Models with their own tokenizer
(`27b`, `qwen4`, `inkling`) use a `local_dir` so they do not overwrite stock's tokenizer.

## Example Playbook

```yaml
- hosts: strix
  become: true
  roles:
    - role: halogen
      vars:
        halogen_install: [stock, abliterated]
        halogen_model: abliterated
```

Swap the served model. The download tasks still run, but they check the files and skip what is present:

```sh
# The model must already be in halogen_install.
ansible-playbook halogen.yml -e halogen_model=27b
```

Use a community Flash-Next checkpoint that reuses the stock companions. Add one entry under
`halogen_models` in `defaults/main.yml`; do not redefine the whole dict in a playbook, because a
variable replaces the catalog instead of adding to it.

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

## Models

| Name | What it is | Needs |
|---|---|---|
| `stock` | peonist-ai's Qwen3.8-Flash-Next v2 | — |
| `abliterated` | Quat3rnion's uncensored r2 | stock companions |
| `27b` | Qwen3.8-27B dense, 4-bit | 0.21.0 image or later |
| `qwen4` | Qwen4-35B-A3B, 4-bit, with images | 0.22.2 image or later |
| `inkling` | Inkling-2-Mini preview | `0.20.7-inkling-preview` image |
| `flint` | Flint 1.1 preview | `0.21.0-flint-preview` image |

`27b` and `qwen4` are different architectures; the image picks the engine from the checkpoint.
`inkling` and `flint` are previews on their own image tags, so they are not part of the
regular release and their numbers may move.

## License

MIT. halogen is closed source under the Peonist EULA. The models have their own licenses.
