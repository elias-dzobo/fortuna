# edgebench status

**As of 2026-11-14 (day 0).** Assessed from the repo, `git log`, the registry, and the
local disk. Not from memory.

## Verdict

The methodology core is real and unusually honest for a solo project. It has been
validated on **one model, on one device**. Phase 1 (generality) is about **40% done**:
the app is catalog-driven, but the 2nd model was never exported, the 3rd family does not
exist, and the harness still hardcodes the Qwen3 chat template. Results live in a doc
table, not as committed, schema-validated records. The repo is not public-ready: no
licence, and a README that describes the old Fortuna finance app. **Roadmap position:
M0.**

## Built and verified

| What | Evidence |
|---|---|
| Native iOS harness on ExecuTorch 1.5.0 + XNNPACK: TTFT, decode tok/s (prefill excluded), total, peak RSS, p50/p90 over 5 runs with 1 warm-up | `edgebench-ios/edgebench/edgebench/EdgebenchEngine.swift`, `Benchmark.swift`; SPM pin `swiftpm-1.5.0` @ `56cc93a` in `Package.resolved` |
| sha256 of the bundled `.pte` verified at load, recorded in the result | commit `effdd99`; `EdgebenchEngine.swift` `sha256OfFile` |
| Per-workload thermal state (start and end), power source, low-power mode, `hw_machine`, RAM | commits `523b314`, `142b21d`; `DeviceInfo` struct |
| PyTorchObserver cross-validation fields (`et_*`) | commit `914d376` |
| Gold Qwen3-0.6B artifact with pinned recipe, sha256 `07786b55…` (468,633,472 B), file present locally | `models/artifacts.yaml`, `scripts/export_qwen3_xnnpack_8da4w.sh`, `fortuna-ios/model_server/qwen3_0_6b_8da4w_et150_sdpa.pte` |
| Run 3 headline: Qwen3-0.6B on iPhone 16 Plus (A18, `iPhone17,4`), decode 126/59/64/43 tok/s (sp-sr/sp-lr/lp-sr/lp-lr), TTFT 95 ms short prompt, peak RSS about 1074 MB, explained against the bandwidth ceiling | commit `852a534`; `docs/LEARNING_ROADMAP.md` results log. **Caveat:** thermal drifted from nominal to serious mid-suite, so only sp-sr is a clean-thermal number |
| Catalog-driven app with a model picker; selecting unloads the old model | commits `8b0075b`, `42cf2e9`; `ModelCatalog` in `EdgebenchApp.swift` |
| Spec v0.1 with metric definitions, protocol, registry split, provenance tiers, trust model | `docs/EDGEBENCH_SPEC.md` |

## Exists but unverified or incomplete

| What | Problem |
|---|---|
| Llama-3.2-1B gold artifact | Script exists (`scripts/export_llama3_2_1b_8da4w.sh`), but **never run**: sha256/size `TODO` in `artifacts.yaml` and `EdgebenchApp.swift`; no `.pte` on disk; not in the Xcode project |
| Chat template | `EdgebenchEngine.chatWrap` hardcodes Qwen3 `<|im_start|>` and `/no_think` for **every** model. A Llama run would get a wrong prompt. This is exactly the overfit Phase 1 exists to catch |
| Run 3 raw record | *Corrected 2026-11-14 (EB-002):* the Run 3 JSON was on disk in `~/Downloads` Xcode container dumps and is now in `results/` (uncommitted until the owner commits). It has no build type or per-workload thermal state, and sp-sr decoded 16 of 32 tokens, so no Run 3 row is headline-eligible (`docs/METHODOLOGY.md` §6) |
| Forced output length | A Run 2 record shows sp-sr `generated_tokens_median: 16` against a target of 32. Early EOS may cut the decode window; whether Run 3 is affected is unknown |
| Source revisions | `models.yaml` has `revision: TODO` for both models. Spec §3 requires `source_model@revision` |
| Xcode project portability | Uncommitted `project.pbxproj` change points the model at `../../../../../Downloads/qwen3_0_6b_8da4w_et150_sdpa.pte`. A clean clone cannot build |
| Spec §9 gap table | Describes the dead React Native `BenchmarkScreen.tsx`, not the native engine. Stale |
| Exact token counts | Prompts are text, not token-pinned; actual `prompt_tokens` are only available via observer scrape |

## Missing

- Committed `results/` directory; JSON Schema for results; validator.
- Hardware/Arm metadata: SoC name, core layout, CPU feature flags, `compute_unit`, build config (Debug/Release), run labels.
- 3rd model family.
- Methodology doc (cooldown gating, labels, comparability rules).
- LICENSE, CONTRIBUTING, issue templates, an edgebench README.
- Any Android or llama.cpp path. No GGUF artifacts.
- Results page, tutorials, outreach material, upstream contributions.

**Stale, blocking clarity:** root `README.md` (Fortuna finance app), `docs/PRD.md`,
`docs/DESIGN_SYSTEM.md`, `docs/AI_DESIGN_PROMPT.md`, `docs/INIT.md`, the `fortuna-ios/`
tree (102 tracked files, React Native smoke test the spec says to drop), and
`Qwen3_(0_6B)_Phone_Deployment.ipynb` (fine-tune notebook; produced the community-tier
artifact). `docs/LEARNING_ROADMAP.md` Phase 0 still says "WE ARE HERE".

## Where we need to be

| Checkpoint | Date | State needed |
|---|---|---|
| Day 30 | 2026-12-14 | M1 done; M2 nearly done: schema v1 and validator live, methodology merged, Llama plus 3rd family exported and running on iPhone |
| Day 60 | 2027-01-13 | M2 done; M3 nearly done: 3-model iOS results committed, repo public-ready, tutorial drafted, outreach package ready; Android spike done if a device is in hand |
| Day 90 | 2027-02-12 | M4 and M5 done: Android llama.cpp records, KleidiAI comparison (or "cannot isolate" finding), static results page, Learning Path draft, workshop outline, 1 upstream contribution |

## Gap analysis

| Capability | Today | Needed (day 90) | Gap | Tickets |
|---|---|---|---|---|
| Model coverage (iOS) | 1 model measured (Qwen3-0.6B) | 3 families, at least 2 sizes, same harness | Llama not exported; 3rd family missing | EB-005, EB-006, EB-012 |
| Harness generality | Catalog-driven, but Qwen template hardcoded | Per-model template; zero structural change per model | Template, special tokens | EB-003, EB-012 |
| Result persistence | Doc table; raw JSON lost or gitignored | Every number backed by a committed raw record | No `results/` | EB-002, EB-012 |
| Result schema | `0.1.0-draft`, implicit in Swift structs | v1 JSON Schema with hardware/Arm metadata, compute unit, labels | No schema file, no hardware block | EB-007, EB-011 |
| Validation | None | Validator over `results/` and registry | Everything | EB-008 |
| Methodology | Spec v0.1, thermal advice in UI | METHODOLOGY.md: gating, labels, comparability | Doc missing; forced-length defect | EB-009, EB-010 |
| Reproducible build | pbxproj points to `~/Downloads` | Clean clone + fetch script builds | Resource convention | EB-004 |
| Provenance | 1 gold sha256; revisions TODO | All gold entries pinned (revision + sha256) | Revisions, Llama sha | EB-005, EB-006, EB-008 |
| Artifact distribution | Local files only | Documented reproduction; published where licence allows | Licence check, HF repo | EB-015 |
| Public readiness | No licence; Fortuna README | LICENSE, README with headline number, CONTRIBUTING, templates | All | EB-013, EB-014 |
| Second platform/runtime | None | Android + llama.cpp records on an Arm phone | Everything; device undecided | EB-018, EB-019, EB-020 |
| Arm-specific evidence | None | Hardware feature flags; KleidiAI on/off controlled comparison | Everything; controllability unverified | EB-019, EB-021 |
| Results presentation | None | Static filterable page (maintainer-run only) | Everything | EB-022 |
| Teach | None | 1 tutorial, 1 Learning Path draft, 1 workshop outline | Everything | EB-016, EB-023, EB-024 |
| Enable | None | 1 upstream issue or docs PR with repro | Everything | EB-025 |
| Outreach | None | One-pager + pitch, sent after M3 | Everything | EB-017 |
| Community contributions | Spec §7 design only | Designed, not opened (gate D2) | Protocol doc | EB-026 |

## Log

- 2026-11-14: PM system created (EB-001). Sprint 1 defined: EB-002 to EB-010.
