# Benchmarks

Each run is a benchmark of every engine and model on owl, a GMKtec EVO-X2 (Ryzen AI Max+ 395, 128 GB), at the
versions that `main` pins on that date. Each release attaches the newest run's three files.

| Run | Engines | Report | Raw output | SBOM |
|---|---|---|---|---|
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
bench/owl-bench list                      # the installed models: halogen, maya/<name>, strata/<preset>
bench/owl-bench test                      # every model: one question, PASS or FAIL (a few minutes a model)
bench/owl-bench test maya/glm strata/qwen # only these models
OWL_ADDR=owl.example.ts.net bench/owl-bench bench   # the full benchmark (some hours)
```

`OWL_HOST` is the inventory host (default `owl`), and `OWL_ADDR` is its SSH address when the name does not reach it.

## Add a run

1. Run `bench/owl-bench bench`. For each model, it runs the engine's own bench (halogen `bench`, `maya.sh --bench` or
   `strata bench run`), then [shared.py](../../bench/shared.py) while the model serves. Then it hashes every model file
   and writes `<date>.raw.txt`, one `=== <file>` section each, with the home folder as `~`.
2. Update the versions and commits in [sbom.py](sbom.py). Then run the SBOM command that owl-bench shows.
3. Write `<date>.md`, and add a row to the table above.
4. Merge to `main`. The next release attaches the three files.

shared.py sends the same requests to every engine: 3 fixed questions (greedy, thinking off, 256 tokens), and prompts
of about 2K, 8K and 16K tokens with a new first line each time, so that no prompt cache answers them. Then one long
prompt at about 85% of the context (at most 120K tokens, 200K for halogen). Each model serves at its installed context.
