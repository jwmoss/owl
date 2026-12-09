# Benchmarks

Each run is a benchmark of every engine and model on owl, a GMKtec EVO-X2 (Ryzen AI Max+ 395, 128 GB), at the
versions that `main` pins on that date. Each release attaches the three files of the run in the first row.

| Run | Engines | Report | Raw output | SBOM |
|---|---|---|---|---|
| 2026-12-09-2 | halogen 0.22.4, Maya v1.2.9, gufo 0.41.0; only the 5 models that #173 tunes, and DeepSeek V4.1 on gufo | [2026-12-09-2.md](2026-12-09-2.md) | [2026-12-09-2.raw.txt](2026-12-09-2.raw.txt) | [2026-12-09-2.cdx.json](2026-12-09-2.cdx.json) |
| 2026-12-07 | halogen 0.22.2, Maya v1.2.4, Strata 0.2.28, gufo 0.40.0, with Qwen4-35B-A3B on halogen and Maya | [2026-12-07.md](2026-12-07.md) | [2026-12-07.raw.txt](2026-12-07.raw.txt) | [2026-12-07.cdx.json](2026-12-07.cdx.json) |
| 2026-12-06 | halogen 0.21.0, Maya v1.2.1, Strata 0.2.28, gufo 0.40.0, with model details | [2026-12-06.md](2026-12-06.md) | [2026-12-06.raw.txt](2026-12-06.raw.txt) | [2026-12-06.cdx.json](2026-12-06.cdx.json) |
| 2026-12-05-2 | halogen 0.21.0, Maya v1.2.0, Strata 0.2.28, gufo 0.40.0 | [2026-12-05-2.md](2026-12-05-2.md) | [2026-12-05-2.raw.txt](2026-12-05-2.raw.txt) | [2026-12-05-2.cdx.json](2026-12-05-2.cdx.json) |
| 2026-12-05 | halogen 0.21.0, Maya v1.1.94, Strata 0.2.27 | [2026-12-05.md](2026-12-05.md) | [2026-12-05.raw.txt](2026-12-05.raw.txt) | [2026-12-05.cdx.json](2026-12-05.cdx.json) |
| 2026-11-29 | halogen 0.21.0, Maya v1.1.84, Strata 0.2.23, with long prompts | [2026-11-29.md](2026-11-29.md) | [2026-11-29.raw.txt](2026-11-29.raw.txt) | [2026-11-29.cdx.json](2026-11-29.cdx.json) |
| 2026-11-28 | halogen 0.21.0, Maya v1.1.84, Strata 0.2.23 | [2026-11-28.md](2026-11-28.md) | [2026-11-28.raw.txt](2026-11-28.raw.txt) | [2026-11-28.cdx.json](2026-11-28.cdx.json) |
| 2026-11-26 | halogen 0.20.7, Maya v1.1.81, Strata 0.2.22 | [2026-11-26.md](2026-11-26.md) | [2026-11-26.raw.txt](2026-11-26.raw.txt) | [2026-11-26.cdx.json](2026-11-26.cdx.json) |

## The three files of a run

| File | Holds |
|---|---|
| `<date>.md` | The results, how each bench measures, the models with their Hugging Face repo, commit and SHA-256, and the software versions |
| `<date>.raw.txt` | The raw output of every bench and long-prompt test, and the SHA-256 of every model file, one section each |
| `<date>.cdx.json` | A CycloneDX 1.6 SBOM: the machine, the engines and every model file, made by [sbom.py](sbom.py) |

## Search the results

```sh
rg -i deepseek docs/benchmarks/*.md                       # every DeepSeek result
rg -n '^=== ' docs/benchmarks/2026-11-26.raw.txt          # the sections of one raw file
jq -r '.components[] | select(.purl? // "" | test("GLM")) | .name' docs/benchmarks/2026-11-26.cdx.json
```

## Test and benchmark the models

[`bench/owl-bench`](../../bench/owl-bench) runs from your computer, over SSH. The playbooks swap each model into its
engine's service. It stops the engines first, and starts the defaults again at the end.

```sh
bench/owl-bench list                      # the installed models: <engine>/<name>
bench/owl-bench test                      # every model: one question, PASS or FAIL (a few minutes a model)
bench/owl-bench test maya/glm strata/qwen # only these models
OWL_ADDR=owl.example.ts.net bench/owl-bench bench   # the full benchmark (some hours)
OWL_BENCH_DATE=<label> bench/owl-bench info        # only the model details, added to a run
```

`OWL_HOST` is the inventory host (default `owl`), and `OWL_ADDR` is its SSH address when the name does not reach it.

## Run a full benchmark

A full benchmark measures every installed model and adds a run to this folder. Do a full benchmark when an engine
or a model gets a new version. The full benchmark takes about 3 hours for 13 models.

### Before you start

1. Merge the version PRs. If Renovate did not open them yet, start it: open the Actions tab, select Renovate, then
   select "Run workflow".
2. Update your clone: `git switch main && git pull`.
3. Make sure that nothing else uses the machine. Do not run a playbook or an engine at the same time as the benchmark.
   A second Ansible run can lock apt, and a second engine takes the memory.
4. Install the new versions on the machine. Run `ansible-playbook owl.yml` from `ansible/`.
   Make sure that `owl_engines` in `config.yml` lists every engine on the machine.
5. Test every model:

   ```sh
   bench/owl-bench test
   ```

   Every model must show PASS. If a model shows FAIL, repair it before you start the benchmark.

### Run the benchmark

1. Select the label of the run. The label is the UTC date, for example `2026-12-05`. If a run with that label
   exists in this folder, add a number, for example `2026-12-05-2`.
2. Start the benchmark from the repository folder. Use `tmux` or `screen`, because the benchmark runs for hours:

   ```sh
   OWL_BENCH_DATE=<label> bench/owl-bench bench
   ```

   For each model, owl-bench runs the engine's own bench (halogen `bench`, `maya.sh --bench`, `strata bench run` or
   `gufo bench`). Then, while the model serves, it runs [llama-benchy](https://github.com/eugr/llama-benchy) from
   your computer over an SSH tunnel, and [shared.py](../../bench/shared.py) on the machine.
   [modelinfo.py](../../bench/modelinfo.py) writes the model details: the files, the GGUF header data, the
   settings and the memory in use. At the end, it hashes every
   model file and writes `<label>.raw.txt`. It also shows the SBOM command for step 3 of "Write the run".
3. Make sure that each model has results. Find the failed models in the raw file:

   ```sh
   rg -n 'failed|did not load|skipped|Status: partial' docs/benchmarks/<label>.raw.txt
   ```

> [!CAUTION]
> Do not stop owl-bench with Ctrl+C. If you stop it, it does not start the default engine again.
> To start the default engine, run `ansible-playbook engine.yml` from `ansible/`.

### Measure one model again

If one model failed, measure only that model again with the same label. owl-bench then writes the raw file again
with all the models.

1. For a Strata model, move its old output folder on the machine first. Strata does not write into a folder that
   exists:

   ```sh
   ssh <host> mv '~/bench/<label>/strata-<preset>' '~/bench/<label>-strata-<preset>-failed'
   ```

2. Measure the model:

   ```sh
   OWL_BENCH_DATE=<label> bench/owl-bench bench strata/qwen
   ```

3. In the report, tell which model you measured again, and why.

### Write the run

1. Make sure that the raw file has no private data. These commands must find nothing:

   ```sh
   rg -n '/home/|sk-strata' docs/benchmarks/<label>.raw.txt
   rg -n -i '<your user name>' docs/benchmarks/<label>.raw.txt
   ```

2. Update [sbom.py](sbom.py) for the new versions:
   - In `ENGINES`, write each engine version, commit or image digest.
   - In `REPOS`, write the Hugging Face commits that the engines pin. Add the repo of each new model.
3. Make the SBOM. owl-bench showed this command at the end of the run:

   ```sh
   uv run --no-project python -I docs/benchmarks/sbom.py <folder>/sha256sums.txt docs/benchmarks/<label>.cdx.json
   ```

   The command shows how many files it matched to Hugging Face. If the number of files "made on the machine" is
   larger than in the last run, find the new files in the SBOM. Then add their repos to `REPOS`.
4. Write `<label>.md`. Copy the report of the last run, then write the new numbers. Get the numbers from the raw file:
   - `pp_throughput` and `tg_throughput` at each `context_size` in each `.speed.json` section (llama-benchy).
   - `decode_tok_s_median`, `decode_tok_s_by_kind` and `long_prompt` in each `.json` section (the shared bench).
   - The summary lines in each `.txt` section (the engine's own bench).
5. In the report, compare each model with the last run. A change of less than 20% is usually noise.
6. Add the run as the first row of the table at the top of this file. The release uses the first row.
7. Write the "Models in detail" section of the report:

   ```sh
   uv run --no-project python -I docs/benchmarks/models.py <label>
   ```

   For each model, the section shows the quant, the bits per weight, the parameters, the architecture, the
   tensor types, the settings, the memory, the files and the changes since the last run. ✱ marks a different value.
   Run the command again after a change to the raw file or the SBOM.
8. Update the "Speed" table in the main [README](../../README.md#speed).
9. Make a branch, commit the files and open a PR:

   ```sh
   git switch -c docs/benchmark-<label>
   git add docs/benchmarks README.md
   git commit -m "docs(benchmarks): add the <label> run"
   ```

### Attach the run to a release

A `docs:` commit does not make a release. release-please makes the next release from the next `feat:` or `fix:`
commit, for example a Renovate version PR. When you merge the release PR, the workflow attaches the three files of
the run in the first row of the table above.

## What the speed benches measure

Each model serves at its installed context. Every request is greedy (`temperature: 0`), with thinking off.

[llama-benchy](https://github.com/eugr/llama-benchy) 0.4.0 measures the prompt speed and the decode speed at a
context depth, the same way as llama.cpp's `llama-bench`:

- A prompt of 2K tokens, then an answer of 128 tokens, at a depth of 0, 8K and 16K tokens of earlier text.
  The smallest context that a model serves is 32K, so every model can do each depth.
- 3 runs of each test after a warm-up run. The report gives the mean ± the standard deviation.
- `--no-cache`: each request is new, so a prompt cache cannot answer it.
- The text is a book. The `Qwen/Qwen3-8B` tokenizer sizes the prompts, and llama-benchy adapts them to the token
  counts that the server gives.
- The prompt speed is the prompt and depth tokens divided by the time to the first token (`e2e_ttft`).
  The report does not use llama-benchy's `pp_throughput`. It times the first stream chunk, and gufo sends an
  empty chunk before it reads the prompt. A fixed delay before the first token makes the speed at depth 0 lower.
- Each model in the report starts with one summary line:
  `VRAM/RAM - Engine - Quant - Context - KVCache - Draft - pp2048 - tg128`, with the speeds at depth 0.
  `models.py <label> --summary` prints only these lines. owl-bench prints them at the end of a run.
  `KVCache(engine default)` means that the engine settings do not set the KV cache type.
  The memory is the GPU memory and the RAM in use after the model loads.

shared.py sends the same requests to every engine:

- 5 fixed questions of 3 kinds: prose, code and reasoning. The answers have 256 tokens.
  `decode_tok_s_by_kind` gives the median decode speed of each kind.
  `decode_tok_s_median` is the median of the first 3 questions, the same as in the runs before 2026-12-08.
- One long prompt of about 85% of the context. The limit is 120K tokens, or 200K tokens for halogen.
  It has a new first line, so a prompt cache cannot answer it.

The engines draft tokens: halogen with n-grams and a small drafter, gufo with MTP, and Maya with its own drafter.
A draft is fast only when the model writes what the draft predicts, so the decode speed changes with the text.
For example, halogen Flash-Next decodes at about 60 tok/s when it continues a book (llama-benchy), but at about
98 tok/s on the questions of shared.py. Compare a decode speed only with the same bench and the same kind of text.

The runs before 2026-12-08 measured the prompt speed with shared.py: one prompt of 2K, 8K and 16K tokens. Those
numbers compare with the llama-benchy prompt speed at depth 0 only roughly.
