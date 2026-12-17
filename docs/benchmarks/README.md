# Benchmarks

Each run is a benchmark of every engine and model on owl, a GMKtec EVO-X2 (Ryzen AI Max+ 395, 128 GB), at the
versions that `main` pins on that date. Runs before 2026-12-17 use the former Ubuntu deployment.

| Run | Engines | Report | Raw output | SBOM |
|---|---|---|---|---|
| 2026-12-17 | Maya v1.2.21 on NixOS; only DeepSeek V4.1 Flash 1214 | [2026-12-17.md](2026-12-17.md) | [2026-12-17.raw.txt](2026-12-17.raw.txt) | — |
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
| `<date>.cdx.json` | A CycloneDX 1.6 SBOM: the machine, the engines and every model file

## Search the results

```sh
rg -i deepseek docs/benchmarks/*.md                       # every DeepSeek result
rg -n '^=== ' docs/benchmarks/2026-11-26.raw.txt          # the sections of one raw file
jq -r '.components[] | select(.purl? // "" | test("GLM")) | .name' docs/benchmarks/2026-11-26.cdx.json
```
