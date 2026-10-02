# edgebench model registry

The registry declares every model and build edgebench benchmarks. It is two files:

- [`models.yaml`](./models.yaml) — **source models** (what a model is: HF repo + pinned
  revision). Runtime-agnostic.
- [`artifacts.yaml`](./artifacts.yaml) — **device-ready builds** (one source model →
  many artifacts, one per runtime/format/quant). Each is a benchmarkable build.

Why two files: a source model is not a device file. Splitting them keeps cross-runtime
comparisons honest (same source → fair comparison) and lets one model cover both iOS
and Android. Full rationale in [`../docs/EDGEBENCH_SPEC.md`](../docs/EDGEBENCH_SPEC.md) §4.

## Contributing

1. **Propose a model** — PR adding a `models.yaml` entry (source `hf_repo` + exact
   `revision`).
2. **Contribute an artifact** — PR adding an `artifacts.yaml` entry. Include a `recipe`
   to qualify as **gold** tier (reproducible from source); without one it is recorded as
   **community** tier (pre-converted, lower-trust, still useful).
3. **Submit device results** — through the official app (iOS and Android).

Every artifact must carry a verified `sha256`. A build whose weights can't be pinned
isn't an edgebench build.
