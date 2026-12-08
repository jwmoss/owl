---
name: owl-bench
description: Run a full owl benchmark after engine or model updates, write the run to docs/benchmarks, open and merge the PR, then merge the release PR. Use when the user says new version PRs were merged, asks to "run the benchmark again", or asks to benchmark a new engine version or model on owl.
---

# owl benchmark

You run `bench/owl-bench` from the user's computer against the Strix Halo machine (the host) over SSH.
[docs/benchmarks/README.md](../../../docs/benchmarks/README.md) is the full procedure. This skill gives the order,
the checks and the known problems. Read that README before you start.

## Rules

- Run the playbooks to change the host. Use SSH only to check the state and to read logs.
- Never delete files under `~/models` on the host by hand.
- Do not use `pkill -f <pattern>` over SSH.
- Do not add a model that the user's license territory excludes. Read the model license first.
- Do not commit `inventory/host_vars/`, `config.yml`, tokens, the user name or addresses. Git ignores them.
- Never push to `main`. Use a branch and a PR. Use conventional commits.
- Do not make claims that you did not check. Give the source of each number.

Run Ansible with uvx from `ansible/`:

```sh
uvx -q --from ansible-core==2.22.0 ansible-playbook <playbook>.yml
```

## 1. Find what changed

1. Run `git fetch && git switch main && git pull --ff-only`.
2. Find the last run: the first row of the table in `docs/benchmarks/README.md`.
3. List the commits since the last release: `git log --oneline <last release tag>..origin/main`.
4. List the open PRs: `gh pr list`. Merge open version PRs only if the user asks.
5. For each version change, read the release notes in the PR body. Find changes that affect the bench:
   - A new model: add it to the engine's model list and to `*_install` in the host's `host_vars`.
   - Changed defaults (sampling, context, drafting). `bench/shared.py` sends `temperature: 0`, so a new
     sampling default changes only `owl-bench test` and the engine's own bench.
   - A changed Hugging Face revision: compare the LFS SHA-256 of the files in the two revisions with
     `https://huggingface.co/api/models/<repo>/tree/<revision>?recursive=true`. A changed file downloads again.
6. Tell the user what changed, in a short list, before the long run.

## 2. Install the new versions

1. Make sure that the host is idle: `ssh <host> 'systemctl is-active halogen maya strata gufo; pgrep -a ansible'`.
2. Run the playbook of each changed engine. Run the default engine (`halogen`) last, because it starts the
   service. Send each log to the scratchpad. Each playbook must end with `failed=0`.
   `owl.yml` installs only the engines in `owl_engines`. On the user's host, that list holds only `halogen`.
3. Test every model: `bench/owl-bench test`. Every model must show PASS. A model that fails stops the run.

## 3. Run the benchmark

1. Select the label: the UTC date. If `docs/benchmarks/<date>.md` exists, add `-2`.
2. Start the run in the background. It takes about 3.5 hours for 15 models:

   ```sh
   OWL_BENCH_DATE=<label> bench/owl-bench bench > <scratchpad>/bench.log 2>&1
   ```

   For each model, owl-bench runs the engine's own bench, llama-benchy (prompt and decode speed at depths 0, 8K and
   16K, from this computer over an SSH tunnel), and `bench/shared.py` (decode on prose, code and reasoning, and the
   long prompt). "What the speed benches measure" in the README tells why the two decode numbers differ.

3. Do not poll. Wait for the notification. Then read the end of the log.
4. Find the failed models:

   ```sh
   rg -n 'failed|did not load|skipped|Status: partial' docs/benchmarks/<label>.raw.txt
   ```

5. If owl-bench stopped early, find the models that have no `<engine>-<model>.json` in `~/bench/<label>` on the
   host. Run them again with the same label: `OWL_BENCH_DATE=<label> bench/owl-bench bench <engine>/<model> ...`.
   For a Strata model, move its old folder first (see the README).

### Known problems

| Problem | Cause and fix |
|---|---|
| A playbook fails with exit 139: `A worker was found in a dead state` | The local Ansible worker crashes while it waits on an `async` download task (seen on Python 3.14.8). owl-bench prints the end of the playbook log. Run the remaining models with the same label. As a workaround, set `UV_PYTHON=3.13` for owl-bench and the playbooks. |
| The restore step at the end fails | Run `maya.yml`, `strata.yml`, `gufo.yml` and `halogen.yml` again, one at a time. |
| `llama-benchy failed` for a model | Read its `.speed.txt` section in the raw file. Run llama-benchy by hand over a tunnel: `ssh -f -N -L 18731:127.0.0.1:8731 <host>`, then `uvx llama-benchy==0.4.0 --base-url http://127.0.0.1:18731/v1 --model <id> ...` with the arguments in `speed()` of `bench/owl-bench`. |
| A model has files of another model in `model.json` | `bench/modelinfo.py` lists one model folder. A new subfolder (its `local_dir`) must not count as the parent model. Fix `modelinfo.py`, then run `OWL_BENCH_DATE=<label> bench/owl-bench info <model>`. |
| `info` mode drops the memory numbers after the bench | Remove only the wrong entries from the `model.json` instead, then run `models.py` again. |
| A model is much slower than in the last run | Read its `.log` section in the raw file. Look for drafting that is off, a smaller context or a CPU fallback. |

## 4. Write the run

Follow "Write the run" in `docs/benchmarks/README.md`:

1. Check the raw file for private data (`/home/`, `sk-strata`, the user name, addresses).
2. Update `docs/benchmarks/sbom.py`: the engine versions, commits and image digests, and the Hugging Face
   commits in `REPOS`. Get an image digest with `skopeo inspect docker://<image>` or from the host:
   `ssh <host> podman image inspect <image> --format '{{.Digest}}'`.
3. Make the SBOM. Compare its "made on the machine" count with the last run. Add the repos of new files.
4. Write `<label>.md` from the last report. Compare each model with the last run. A change of less than 20% is
   usually noise. Explain each larger change from the logs or the release notes.
5. Run `models.py <label>`. Add the row to the top of the table in `docs/benchmarks/README.md`.
6. Update the "Speed" table in `README.md`. If a new model or engine version shows, update `docs/03-engines.md`
   and the engine role's `README.md`.

## 5. Merge and release

1. Make a branch, for example `docs/benchmark-<label>`. Commit, push and open a PR.
2. Wait for the checks: `gh pr checks <number> --watch`. Squash-merge only if the user asked you to merge.
3. release-please updates its release PR (`chore(main): release <version>`) after the merge. A `docs:` commit
   alone does not make a release. A version PR (`feat:` or `fix:`) must be in the release.
4. Merge the release PR only if the user asked. Then check the release: `gh release view --json tagName,assets`.
   The release must have the three files of the run.

## 6. Check the host

The host must serve its default engine and model after the run:

```sh
ssh <host> 'systemctl is-active halogen maya strata gufo'
ssh <host> 'curl -s http://127.0.0.1:8731/v1/models | jq -r ".data[].id"'
```

If the default does not run, run the default engine's playbook again. Then report to the user: the release link,
the PR, the main results against the last run, and each problem of the run with its fix.
