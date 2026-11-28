# Benchmarks

Each run is a benchmark of every engine and model on owl, a GMKtec EVO-X2 (Ryzen AI Max+ 395, 128 GB), at the
versions that `main` pins on that date. Each release attaches the newest run's three files.

| Run | Engines | Report | Raw output | SBOM |
|---|---|---|---|---|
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

## Add a run

1. On your computer, run `docs/benchmarks/bench.sh owl` from the repo root. Give the machine's address as a second
   argument if the inventory name does not reach it. The script takes some hours.
   - It stops the engines, and the playbooks swap each installed model into its service.
   - Each model gets its engine's own bench (halogen `bench`, `maya.sh --bench` or `strata bench run`), then
     [owl_bench.py](owl_bench.py): the same requests to every engine's API. The script restores the defaults at the end.
   - It hashes every model file and writes `<date>.raw.txt`, one `=== <file>` section each, with the home folder as `~`.
2. Update the versions and commits in [sbom.py](sbom.py). Then run the SBOM command that the script shows.
3. Write `<date>.md`, and add a row to the table above.
4. Merge to `main`. The next release attaches the three files.

owl_bench.py sends 3 fixed questions (greedy, thinking off, 256 tokens), and prompts of about 2K, 8K and 16K tokens
with a new first line each time, so that no prompt cache answers them. Each model serves at its installed context.
