# AGENTS.md

Ansible playbooks that set up an AMD Strix Halo machine (Ryzen AI Max+ 395, 128 GB, Ubuntu Server 26.04)
with ROCm and local LLM engines. Read [README.md](README.md) first.

**To set up a machine for the user, follow the `owl-setup` skill:**
[.agents/skills/owl-setup/SKILL.md](.agents/skills/owl-setup/SKILL.md).

**To benchmark the models after engine or model updates, and to release the run, follow the `owl-bench` skill:**
[.agents/skills/owl-bench/SKILL.md](.agents/skills/owl-bench/SKILL.md).

## Layout

| Path | Holds |
|------|-------|
| `ansible/owl.yml` | The normal entry point: `ubuntu.yml`, then the engines in `config.yml` |
| `ansible/config.example.yml` | The machine's choices; copy to `config.yml` (gitignored) |
| `ansible/inventory/group_vars/all.yml` | Maya, Strata and gufo settings, halogen's selected model and NPU/env choices, ports, shared paths |
| `ansible/inventory/hosts.yml` | The user's machine (gitignored; copy `hosts.example.yml`) |
| `ansible/inventory/host_vars/<host>.yml` | Per-machine overrides (gitignored) |
| `ansible/roles/halogen/defaults/main.yml` | halogen version pins and its model catalog |
| `ansible/roles/<engine>/README.md` | The role's interface: variables, examples, models |
| `ansible/ubuntu.yml` | Base packages, sudo, groups, ROCm, GPU memory limit (reboots once) |
| `ansible/<engine>.yml`, `ansible/roles/<engine>/` | One engine: download, systemd unit, start |
| `ansible/test.yml` | Starts each installed engine and checks one chat answer |
| `bench/owl-bench` | A CLI on your computer: test or benchmark each installed model (`docs/benchmarks/README.md`) |
| `ansible/backup.yml`, `ansible/restore.yml` | Save the models to the NFS model store, and copy them back to a fresh machine |
| `docs/` | Install, ROCm and engine details |

Run all Ansible commands from `ansible/`.

## Rules

- Run the playbooks. Do not SSH to the host to change anything: SSH is only for the precondition checks
  and for reading logs. The skill has the full rules and the command table.
- Start with `owl.yml` unless the user asks for one engine or one operation. Do not guess a playbook.
- `group_vars/all.yml` and a role's `defaults/main.yml` are repository defaults. Put a machine's choices
  in `ansible/config.yml` or `ansible/inventory/host_vars/<host>.yml` (both gitignored).
- Never delete anything under `~/models` on the machine by hand. The models are hundreds of GB.
  A download that stops resumes when you run the playbook again.
- With a model store, run `backup.yml` and check `owl/<engine>/.done` on the store before you remove a model from
  a list, the SSD or the repo. The user keeps every model they used on the store.
- Only one engine runs at a time. Switch with `sudo systemctl start <service>`; the units conflict.
- Do not use `pkill -f <pattern>` over SSH. The pattern matches your own SSH command and kills it.
  Use `systemctl stop`, or a bracket pattern such as `pkill -f "[a]ria2c"`.
- Do not commit the user's address, user name, tokens or host_vars. Those files are gitignored.
- Do not install or host a model that the user's license territory excludes. Read the model's license first.

## Change the code

- Keep each role in the same shape: a pinned download and the `base` role's `engine_unit` tasks for the unit.
  That template holds the lines that every engine shares (`Conflicts=`, the fallback, `owl-wait-memory`,
  restarts); a role gives only its own `[Service]` lines. Only `backup.yml` and `restore.yml` use the model store.
- Pin every version: a commit, a release tag, an image tag or a Hugging Face revision. Check a SHA-256 when the source gives one.
- Put Jinja at the end of a task name (ansible-lint `name[template]`).
- Write docs in ASD-STE100 Simplified Technical English: active voice, present tense, short sentences.
- Use conventional commits. release-please makes the version from them: `fix:` is a patch, `feat:` is a minor
  release, and `feat!:` or a `BREAKING CHANGE:` footer is a major release. An engine version bump is `feat:`.
- Lint before you commit: `cd ansible && uvx ansible-lint --exclude .collections`.
- Test on a machine: `ansible-playbook test.yml` (each engine's served model) or `-e '{"engines": ["halogen"]}'`.
  Test every model: `bench/owl-bench test`.
