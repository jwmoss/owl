# owl

![owl: local LLMs on AMD Strix Halo, set up by Ansible](docs/images/owl-banner.svg)

Owl is a set of Ansible playbooks. The playbooks set up an AMD Strix Halo machine (Ryzen AI Max+ 395, 128 GB) to
run large language models (LLMs). They install Ubuntu packages, ROCm and one or more LLM engines. Each engine gives
an OpenAI-compatible API on your network.

We tested owl on a GMKtec EVO-X2 with 128 GB.

![How owl uses an AMD Strix Halo machine: Ansible sets it up over SSH, one engine runs on the Radeon 8060S GPU from 128 GB of shared memory, and serves an OpenAI-compatible API](docs/images/strix-halo.svg)

## Requirements

- **Machine:** a Ryzen AI Max+ 395 with 128 GB of memory. The setup stops if Linux finds less than 115 GB.
- **Operating system:** Ubuntu Server 26.04 LTS.
- **Disk:** 120 GB for halogen. All the engines and their models use 640 GB.
- **Your computer:** Linux or macOS with SSH access to the machine, `git`, `jq` and [uv](https://docs.astral.sh/uv/).

> [!WARNING]
> Use owl only on a network that you trust. The setup gives your user sudo without a password. Strata has an
> API key. The other engines have no API key, and all devices on your network can use them.

## Engines

Only one engine runs at a time, because each engine uses almost all of the memory. Each engine has its own port.

| Engine | Models that owl installs | Port |
|--------|--------------------------|------|
| [halogen](https://github.com/peonist-ai/halogen-flash-server) (the default; closed source, free under an EULA) | Qwen3.8-Flash-Next (stock or abliterated), Qwen3.8-27B, Qwen4-35B-A3B, Inkling 2 Mini, Flint 1.1 | 8731 |
| [Strata](https://github.com/Niko1221/Strata) | Qwen3.8-Flash-Next IQ3_S, Hy4-Flash, Inkling 2 Mini | 8081 |
| [Project Maya](https://github.com/mw00/project-maya) | GLM-5.3-Flash, DeepSeek-V4.1-Flash, Hy4-Flash, Inkling 2 Mini, Qwen4-35B-A3B | 8080 |
| [gufo](https://github.com/gufo-org/gufo) | Qwen4 35B-A3B, DeepSeek V4.1 Flash | 8082 |

[docs/03-engines.md](docs/03-engines.md) gives the models, their settings and their memory limits.

## Set up the machine

You can do the setup yourself, or an AI agent can do it.

### Set up with an AI agent

1. Clone this repository.
2. Start a coding agent in the repository, for example Claude Code, Codex or pi.
3. Send this request to the agent:

   > Use the owl-setup skill to set up my Strix Halo at `<host>` as user `<user>`.

The agent follows the [owl-setup skill](.agents/skills/owl-setup/SKILL.md). The agent stops when you must do a step:
the BIOS, the Ubuntu installation and the sudo password.

### Set up by hand

1. Install Ubuntu Server 26.04 LTS. Set the BIOS frame buffer to the minimum. Read
   [docs/01-ubuntu-install.md](docs/01-ubuntu-install.md) for the steps.
2. On your computer, get the repository, Ansible and the Ansible collections:

   ```sh
   git clone https://github.com/jwmoss/owl && cd owl/ansible
   uv tool install ansible-core
   ansible-galaxy collection install -r requirements.yml
   ```

3. Copy `inventory/hosts.example.yml` to `inventory/hosts.yml`.
4. In `inventory/hosts.yml`, write the address of the machine and your user name.
5. Copy `config.example.yml` to `config.yml`.
6. In `config.yml`, write the engines to install in `owl_engines`. The default is halogen.
7. Optional: run `hf auth login` on your computer. Ansible copies the Hugging Face token, and downloads are faster.
8. Set up the machine:

   ```sh
   ansible-playbook owl.yml
   ```

   `owl.yml` sets up Ubuntu and ROCm, then installs each engine in `config.yml`.
   It restarts the machine one time to set the GPU memory limit. The halogen download is 120 GB.

9. Test the engines:

   ```sh
   ansible-playbook test.yml
   ```

## Use owl

Run the `ansible-playbook` commands from the `ansible/` folder on your computer.

### Send a request

Each engine gives an OpenAI-compatible API at `http://<host>:<port>/v1`. These examples use halogen.

1. Get the name of the model:

   ```sh
   curl http://<host>:8731/v1/models
   ```

2. Send a request with that name:

   ```sh
   curl http://<host>:8731/v1/chat/completions -H "Content-Type: application/json" \
     -d '{"model": "<model>", "messages": [{"role": "user", "content": "What is 17 times 3?"}]}'
   ```

A model can take some minutes to load. `ansible-playbook test.yml` waits for each model, then sends a request.

### Connect a client

Set the base URL of the client to `http://<host>:<port>/v1`. Use the port of the engine that runs.
For Strata, also set the API key. To show the key, run this command on the machine:

```sh
~/.local/bin/strata launch --show-key --preset qwen
```

[Use with pi](docs/03-engines.md#use-with-pi) shows a configuration for the pi coding agent.

### Change the engine

The default engine starts when the machine starts. To change the engine that runs now and at each start:

```sh
ansible-playbook engine.yml -e default_engine=maya
```

The engine that ran before stops. To go back to the engine in your settings, run `ansible-playbook engine.yml`.

### Change the model

Each engine serves one model at a time. To serve a different model, give its name:

```sh
ansible-playbook halogen.yml -e halogen_model=abliterated
ansible-playbook maya.yml -e maya_model=glm -e maya_start=true
ansible-playbook strata.yml -e strata_preset=inkling
ansible-playbook gufo.yml -e gufo_model=deepseek41 -e gufo_start=true
```

If the engine runs, the playbook starts it again with the new model. If Maya or gufo does not run,
`maya_start=true` or `gufo_start=true` starts it.

The model must be in the install list of its engine (`halogen_install`, `maya_install`, `strata_install` or
`gufo_install`). To keep the change, write the model name in `config.yml`.

### Test and measure the models

`bench/owl-bench` tests and measures each installed model from your computer. Run it from the repository folder:

```sh
bench/owl-bench list     # show the installed models
bench/owl-bench test     # ask each model one question, then show PASS or FAIL
bench/owl-bench bench    # measure each model and write the results to docs/benchmarks/
```

To test or measure only some models, give their names, for example `bench/owl-bench test gufo/qwen4`.
To do a full benchmark and add it to the repository, follow
[Run a full benchmark](docs/benchmarks/README.md#run-a-full-benchmark).

### Update owl

1. Get the new version: `git pull`.
2. Run `ansible-playbook owl.yml` again. The playbook downloads only the files that changed.

## Speed

These are the results of the [2026-12-07 run](docs/benchmarks/2026-12-07.md) on a GMKtec EVO-X2. The shared bench
sends the same requests to each model: greedy answers of 256 tokens with no thinking, and prompts of 2K tokens.
★ shows the model that owl serves on that engine.

| Engine | Model | Answer tok/s | Prompt tok/s |
|---|---|---:|---:|
| halogen | Qwen4-35B-A3B | **137.5** | 3187 |
| gufo | Qwen4 35B-A3B ★ | **101.4** | 2738 |
| halogen | Qwen3.8-Flash-Next abliterated ★ | **97.6** | 1553 |
| Strata | Qwen3.8-Flash-Next IQ3_S ★ | **66.9** | 698 |
| Maya | Inkling 2 Mini | **65.1** | 1087 |
| Maya | Qwen4-35B-A3B | **43.8** | 703 |
| gufo | DeepSeek V4 Flash | **36.3** | 248 |
| Maya | DeepSeek-V4.1-Flash-1017 | **28.7** | 257 |
| Maya | GLM-5.3-Flash Maya-M-Derisked ★ | **17.4** | 184 |

The [report](docs/benchmarks/2026-12-07.md) has all 15 models, the long prompts, the bench of each engine and the
details of each model: the quant, the bits per weight, the settings and the memory.
[All runs](docs/benchmarks/README.md) are in `docs/benchmarks/`.

## Settings

Write your settings in `ansible/config.yml`. This file is not in git. The values in `config.yml` replace the
default values. For example:

```yaml
owl_engines: [halogen, maya]           # install halogen and Maya
default_engine: maya                   # start Maya when the machine starts
halogen_install: [stock, abliterated]  # also download the abliterated model
halogen_model: abliterated             # serve the abliterated model
```

The default values and the version pins are in `ansible/inventory/group_vars/all.yml` and
`ansible/roles/halogen/defaults/main.yml`.

### Model store

The model store is optional. It keeps a copy of the models on an NFS share, for example on a NAS.

1. Set `model_cache_nfs` to the share, for example `"nas:/mnt/user/models"`.
2. To copy the models to the share, run `ansible-playbook backup.yml`.
3. On a new machine, run `ansible-playbook restore.yml owl.yml`. The models come from the share, not from
   Hugging Face.

Read [model files and the model store](docs/03-engines.md#model-files-and-the-model-store) for more information.

### Tailscale

Tailscale is optional. With Tailscale, you can use the engines from outside your home network.

1. Run `ansible-playbook tailscale.yml`. The playbook shows a login URL.
2. Open the URL in 10 minutes or less, and add the machine to your tailnet.

To log in without a browser, put a Tailscale auth key in `~/.config/tailscale/authkey` on your computer.
Run `chmod 600` on the file, then run the playbook.

All devices on your tailnet can use the engines.
To limit the devices, use [Tailscale access controls](https://tailscale.com/kb/1018/acls).

## Documents

1. [Ubuntu installation](docs/01-ubuntu-install.md)
2. [ROCm and GPU memory](docs/02-rocm.md)
3. [Engines and models](docs/03-engines.md)
4. [Benchmarks](docs/benchmarks/README.md)

## Versions

Renovate finds new versions of the engines and the models. Then it opens a pull request for each new version.
Renovate runs every 6 hours in GitHub Actions. To start it now, open the Actions tab, select Renovate,
then select "Run workflow".

Each release has a tag (`vX.Y.Z`) and notes in [CHANGELOG.md](CHANGELOG.md).

- **Major:** you must change a setting by hand, for example a setting with a new name.
- **Minor:** a new engine, a new setting or a new engine version. The next run downloads or runs a different file.
- **Patch:** a fix. The installed files do not change.

## License

[MIT](LICENSE). The engines and the models have their own licenses. halogen is closed source under its EULA.
