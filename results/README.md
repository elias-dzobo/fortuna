# results/

Raw run records emitted by edgebench harnesses. Every published number must trace to a
file here. Files are copied byte-for-byte from the device (never edited); a record's
sha256 is listed below so a copy can be checked.

## Layout

```
results/<platform>/<hw_machine>/<artifact_id>/<generatedAt>.json
results/<platform>/<hw_machine>/<artifact_id>/superseded/<generatedAt>.json
```

- `<platform>`: `ios` (later `android`). `<hw_machine>`: the id the OS reports (`iPhone17,4`).
- `<generatedAt>`: the record's `generatedAt` (UTC), with `:` replaced by `-` for filenames.
- `superseded/`: honest history from builds known to be broken. Never cite these as results.

## Records

All four records are schema `0.1.0-draft` (pre-v1; the validator reports them as `legacy`).
Device for all: iPhone 16 Plus (A18, `iPhone17,4`), iOS 18.4.1, on battery.
They predate per-workload thermal capture (commit `523b314`), so **only the record-level
`device.thermal_state` (sampled when the record was written, `serious` in both Run 3
files) exists; per-workload start/end thermal state is not in these records.** Build type
(Debug/Release) is not recorded in any of them either.

| File | Run | Artifact sha256 | sha verified | sha256 of this file |
|---|---|---|---|---|
| `2026-10-15T23-11-27Z.json` | **Run 3** (the LEARNING_ROADMAP row: 126 / 59 / 64 / 43 tok/s) | `07786b55…` | true | `9d92116d…` |
| `2026-10-15T23-06-19Z.json` | Run 3, earlier suite (same day; lp-sr 84 tok/s, the cooler "Run A" the roadmap cites) | `07786b55…` | true | `50cf2647…` |
| `superseded/2026-10-04T14-52-30Z.json` | Run 2: no-SDPA build, decode flat ~1.9 tok/s (broken KV cache) | `f9c4c451…` | field absent | `de2f814d…` |
| `superseded/2026-10-04T01-31-49Z.json` | Run 1: same broken build, Debug, TTFT mis-measured | `f9c4c451…` | field absent | `e46255cd…` |

Provenance: extracted from Xcode "Download Container" dumps (`Documents/edgebench_runs/`);
the containers themselves are gitignored (`*.xcappdata/`) and not committed. The Run 3
files were found in `~/Downloads/io.github.elias-dzobo.edgebench 2026-10-15 23.11…xcappdata`;
Run 1/2 are byte-identical to the copies under `fortuna-ios/model_server/`.

## Known caveats of these records

- **Early stop:** Run 3 `sp-sr` has `generated_tokens_median: 16` against a forced target of
  32, so the model hit EOS at half the intended window (EB-010). The headline 126 tok/s is
  measured over a 16-token decode window.
- Run 1/2 sha256 `f9c4c451…` is not in `artifacts.yaml` (superseded build, never registered).
