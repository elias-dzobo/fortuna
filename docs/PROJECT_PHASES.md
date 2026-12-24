> **Superseded for planning by [`docs/pm/ROADMAP.md`](pm/ROADMAP.md)** (2026-11-14): phases are mapped to milestones M0 to M5 there; this file is kept as the original rationale.

# edgebench — project phases

A milestone map so we build deliberately, not into the dark. Each phase has a goal,
a reason it comes when it does, decomposed tasks, and an exit criterion (milestone).

**Guiding principle: prove, then scale.** Everything downstream (model breadth, model
types, community, a leaderboard) assumes the harness generalizes beyond the one model
we've validated. We don't know that yet. So we de-risk generality *first*, cheaply,
before investing in breadth or community.

**Status today:** native iOS + ExecuTorch engine works end-to-end on ONE model
(Qwen3-0.6B, 8da4w, fused SDPA): honest TTFT/decode/RSS/thermal, sha256-verified
build, PyTorchObserver cross-check, spec v0.1, gold export recipe. See
`EDGEBENCH_SPEC.md`, `LEARNING_ROADMAP.md`, `models/`.

---

## Phase 1 — Generalize the harness (de-risk overfit)  ← NEXT

**Goal:** prove the pipeline (export → bundle → load → measure → record) and the
schema/registry are not accidentally specific to Qwen3-0.6B.

**Why now:** the single biggest unknown. If adding a different model breaks the app,
the recipe, or the schema, we'd rather learn it with 2 models than after building a
community around a brittle core.

**Decomposed tasks:**
1. Make the app **registry-driven, not hardcoded**: pick the model at runtime from a
   bundled set (or download), instead of the single `Bundled.buildMeta`. App reads an
   `artifacts` manifest; build identity + sha256 verify flow already generalize.
2. Add a **2nd model, same runtime, different size** (e.g. Llama-3.2-1B or SmolLM2):
   generalize `scripts/export_qwen3_xnnpack_8da4w.sh` to take `model_class` + config.
3. Add a **3rd, different family** (e.g. Gemma-3-1B) — catches family-specific
   assumptions (chat template, special tokens, metadata ids).
4. Run the matrix on all three; confirm the schema, registry, and app need **zero
   structural change** per model.

**Exit (M1):** ≥3 models, ≥2 sizes, ≥2 families benchmarked through the same
unchanged harness, each a schema-valid record. Generality proven.

---

## Phase 2 — Standard model set & gold pipeline

**Goal:** a curated, reproducible standard set + the pipeline that produces it.

**Decomposed tasks:**
1. **Research existing artifact repos** so we don't rebuild: the Arm ExecuTorch model
   zoo/community groups, HF `executorch-community`, Optimum-ExecuTorch exports — many
   already quantized. Ingest suitable ones as `community`-tier registry entries.
2. Define the **seed standard set** spanning the size ladder (SLM floor → ~3B) and a
   few families; pin `source@revision` + recipe (spec §4).
3. Generalize the **gold export pipeline** to any `model_class`; publish gold artifacts
   to an `edgebench/artifacts` HF repo.
4. **Model-request intake:** a GitHub issue template / form for "benchmark model X".

**Exit (M2):** a published standard set (gold + ingested community), registry-complete,
reproducible from pinned recipes.

---

## Phase 3 — Beyond text LLMs (tests schema extensibility)

**Goal:** prove the benchmark isn't text-LLM-only; add model *types* with their own
metrics.

**Decomposed tasks:**
1. **Audio (ASR)** — e.g. Whisper-tiny via ExecuTorch. New metric module: real-time
   factor (RTF), accuracy (WER) — not TTFT/decode. Needs a typed workload/metric set.
2. **Small/other text models** rounding out the SLM range.
3. Generalize the result schema to **per-type metric sets** (text: TTFT/decode;
   audio: RTF/WER), keeping build/device/provenance shared.

**Exit (M3):** ≥1 non-text model benchmarked with type-appropriate metrics in the same
record/registry structure.

---

## Phase 4 — Cross-runtime & cross-platform

**Goal:** the comparisons that make a benchmark interesting; schema as the portable
contract (spec §3.1).

**Decomposed tasks:**
1. **llama.cpp (GGUF) adapter** behind the same schema — cross-platform, HF-fed. The
   highest-leverage 2nd runtime (unlocks Android + ExecuTorch-vs-llama.cpp at once).
2. **Android app** emitting the same schema.
3. Same-`source@revision` cross-runtime / cross-device comparisons (quant labelled).

**Exit (M4):** one model compared across ≥2 runtimes and ≥2 devices, honestly labelled.

---

## Phase 5 — Community & contribution

**Goal:** turn the repo into a project others contribute to; device diversity is the
asset we can't buy alone.

**Decomposed tasks:**
1. Public GitHub repo; README leading with one honest, reproducible number + method.
2. Three contribution surfaces (spec §4.5): PR a model, PR an artifact (gold/community),
   submit device results via the app.
3. **Results aggregation + leaderboard** (GitHub Pages or a site): verification tiers
   (unverified → clustered → maintainer-reproduced), anti-gaming sanity checks (spec §7).
4. Governance by radical transparency (raw records public).

**Exit (M5):** external contributors land a model/artifact/result; a public leaderboard
with ≥1 verified cross-device entry.

---

## Phase 6 — User journey / product

**Goal:** decide what the app *is* to a non-developer, and make it a flywheel.

**Options / tasks (to decide):**
- **Instrument** (today): dev/research tool that emits credible records.
- **Consumer "how good is your phone at local AI"**: leaderboard of your device vs
  others — a reason for everyday users to run it, which feeds the result corpus.
- **Try-it chat**: chat with the model you just benchmarked. Not just fun — it makes
  on-device AI tangible, drives engagement, and the chat itself produces real-world
  usage telemetry (connects to the parked "production on-device telemetry" project in
  [[oss-direction]]).

**Exit (M6):** a defined user journey + the one feature that turns benchmarking into a
reason to come back.

---

## Sequencing note

1 → (2 ∥ 3) → 4 → 5 → 6, but **community/product work (5–6) should not front-run
generality (1)**. A leaderboard of one brittle model is worthless; a harness proven
across models/types/runtimes is a foundation worth a community.

## Open questions
- Does the result schema cleanly extend to non-text metrics (Phase 3 answers this)?
- Instrument vs consumer app — or both, staged? (Phase 6)
- Where does the leaderboard live, and how is a submitted result trusted at scale?
