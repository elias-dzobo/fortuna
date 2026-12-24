# edgebench roadmap (2026-11-14 to 2027-02-12)

Horizon: 90 days. Day 30 = 2026-12-14, day 60 = 2027-01-13, day 90 = 2027-02-12.
Capacity assumption: **about 10 to 12 h/week**, one person, with a low-capacity holiday
window (2026-12-20 to 2027-01-04). If real capacity differs, re-plan M3 onward first.

## Decisions that shape this roadmap

### D1. iOS vs Android: keep iOS as the reference harness, make Android + llama.cpp the second platform, and pull it ahead of breadth

- **Decision:** finish the generality proof (old Phase 1) on the existing iOS +
  ExecuTorch + XNNPACK harness. Do **not** start a second iOS runtime or iOS breadth work.
  The next platform investment is **Android + llama.cpp**, and it moves ahead of the old
  Phase 2 (standard model set at scale) and Phase 3 (non-text models).
- **Why keep iOS:** it works today, end to end, with sha256 verification, per-workload
  thermal capture, and a PyTorchObserver cross-check. Most of Phase 1 is already done
  (catalog-driven app, Llama export script). Dropping it would discard the only proven
  methodology. Apple A-series CPUs implement the Arm architecture, and XNNPACK on iOS is a
  CPU path, so iPhone CPU results are legitimate Arm-device results **when labelled as
  such**. They are not evidence about Arm's own IP or KleidiAI.
- **Why Android next:** (a) Arm's developer-ecosystem activity centres on Android and
  llama.cpp/KleidiAI (positioning judgment; specific integration claims are unverified
  and checked in EB-018); (b) device contributions in Ghana and Africa will be
  overwhelmingly Android; (c) llama.cpp is already the spec's Tier-2 runtime (spec §3.1),
  so this follows the existing plan.
- **How, honestly sized:** start with a **spike** (EB-018). Then a **host-driven adb
  harness** (a Python script on the laptop that pushes a llama.cpp binary and GGUF to the
  phone, runs it, and parses its output into schema-v1 records). Not an Android app. An
  app is only needed for community submissions, which are Later (D2). This gets Arm-relevant
  numbers inside 90 days without building and maintaining a second native app.
- **Runtimes for the 90 days: exactly two.** ExecuTorch+XNNPACK (iOS, existing) and
  llama.cpp (Android), with a KleidiAI on/off comparison inside llama.cpp *only if*
  EB-018 shows it can be toggled while holding everything else constant. LiteRT, ONNX
  Runtime, ExecuTorch-on-Android, and llama.cpp-on-iOS are Later.

### D2. Prove, then scale: no community submissions or leaderboard in this horizon

The dashboard built in M5 shows **maintainer-run** results only. Community device
contribution is designed (EB-026) but not opened until the gate in "Later" is met: 2
platforms, 2 runtimes, schema v1 stable for a month, a methodology doc, and a submission
path that cannot hand-write numbers (spec §7).

### D3. Outreach after evidence, not before

The advisor's plan contacts Arm in days 1 to 30. This roadmap sends the outreach package
when the repo is public with a reproducible headline number (M3, about day 55 to 60).
Before that, joining Arm's public developer channels is fine; pitching is not. A pitch
backed by a public, reproducible result is stronger, and it is the only kind consistent
with "never fake a field".

### D4. Name and framing

The name stays **edgebench**, described as "independent open-source". No "Arm" in the
project name, no implied sponsorship (see VISION).

### D5. Scope cuts for 90 days

Cut or parked: non-text models (old Phase 3), the large standard model set (old Phase 2
beyond 3 models), Android app, consumer UX (old Phase 6), energy measurement (recorded as
`null` unless a reliable source is verified), African-language quality eval, Raspberry
Pi/embedded, production telemetry, on-device tool broker, kernel-level upstream work.

## Mapping from docs/PROJECT_PHASES.md

| Old phase | Where it goes now |
|---|---|
| 1. Generalize harness | **M1 + M2** (schema v1 and methodology first, then the 3-model proof) |
| 2. Standard model set & gold pipeline | Artifact publishing and licence check in **M3** (EB-015); the full standard set is **Later** |
| 3. Beyond text LLMs | **Later** (deprioritized; does not serve the Arm story in 90 days) |
| 4. Cross-runtime & cross-platform | **M4**, pulled ahead of 2 and 3; reduced to Android + llama.cpp via adb |
| 5. Community & contribution | Split: public repo **M3**; maintainer-run dashboard **M5**; community submissions **Later** (gated) |
| 6. User journey / product | **Later** |

## Milestones

### M0: PM system and repo hygiene (due 2026-11-21)
- **Goal:** a working PM loop; existing results are not lost; the project builds from a
  clean checkout.
- **Tickets:** EB-001, EB-002, EB-004
- **Exit:** PM docs reviewed by owner; Run 3 raw record committed under `results/` (or the
  loss documented and a rerun scheduled); Xcode project references no file outside the
  repo's documented local model directory.
- **Depends on:** nothing.

### M1: Result schema v1 and methodology (due 2026-12-04)
- **Goal:** a defensible definition of "an edgebench result" before more results exist.
- **Tickets:** EB-007, EB-008, EB-009, EB-010
- **Exit:** `schema/result.v1.json` exists, including hardware/Arm-feature metadata,
  compute unit, and run labels; `tools/validate.py` validates every file in `results/`
  and the registry; `docs/METHODOLOGY.md` is merged; the forced-output-length defect is
  understood and either fixed or flagged in records.
- **Depends on:** M0 (EB-002 provides the records to validate).

### M2: Generality proven on iOS (old Phase 1 exit) (due 2026-12-18)
- **Goal:** 3 models, at least 2 sizes, at least 2 families, through one unchanged harness.
- **Tickets:** EB-003, EB-005, EB-006, EB-011, EB-012
- **Exit:** at least 3 schema-v1 records (one per model) measured on the iPhone 16 Plus at
  `thermal_state_start: nominal` for every workload, sha256 verified. A written audit lists
  every per-model change; anything structural is either fixed or recorded as a known
  limitation.
- **Depends on:** M1.

### M3: Public v0.1 (due 2027-01-15)
- **Goal:** a stranger can clone the repo, understand it in 2 minutes, and reproduce the
  headline number.
- **Tickets:** EB-013, EB-014, EB-015, EB-016, EB-017
- **Exit:** LICENSE, README leading with one reproducible number and its method,
  CONTRIBUTING, model-request issue template; Fortuna leftovers retired; artifact
  reproduction path documented (with licence check); first tutorial published; outreach
  package ready, and sent after owner approval.
- **Depends on:** M2.

### M4: Arm Android path: llama.cpp, with and without KleidiAI (due 2027-02-05)
- **Goal:** the same schema on a second platform and runtime, on an Arm Android phone.
- **Tickets:** EB-018, EB-019, EB-020, EB-021
- **Exit:** schema-v1 records from at least one physical Arm Android device via
  llama.cpp, with hardware metadata (SoC, cores, CPU feature flags as reported by the
  device). A KleidiAI on/off comparison is published with its control conditions, or a
  written finding explains why it cannot be isolated.
- **Depends on:** M1 (schema), owner decision OD1 (device). EB-018 can start any time
  after M1 if a device is available. It does not need M3.

### M5: Teach and enable (due 2027-02-12)
- **Goal:** turn results into teaching and upstream value; close the quarter.
- **Tickets:** EB-022, EB-023, EB-024, EB-025, EB-027 (EB-026 is a design-only Later item)
- **Exit:** static results page live (maintainer-run data, filterable by device, SoC,
  model, quant, runtime, compute unit); Learning Path draft ready for owner submission; a
  workshop outline; at least 1 upstream issue or docs PR filed with a repro; day-90 retro
  and next-quarter roadmap written.
- **Depends on:** M3, M4 (EB-023 needs M4 results).

## Now / Next / Later

**Now (sprint 1, 2026-11-16 to 2026-12-04):** EB-002, EB-004, EB-003, EB-005, EB-006,
EB-007, EB-008, EB-009, EB-010. Plus EB-001 owner review. Honest load: about 40 to 50 h
against about 30 to 36 h of capacity, so the two P1 tickets (EB-004, EB-010) slip into
the week of 2026-12-07 first if needed; M1 then closes with EB-010 by 2026-12-11.

**Next (2026-12-05 to 2027-01-15):** EB-011, EB-012 (M2 exit); EB-013 to EB-017 (public
v0.1, tutorial, outreach); EB-018 spike if a device is in hand.

**Later in this horizon (2027-01-05 to 2027-02-12):** EB-019 to EB-025, EB-027.

**Beyond 90 days (parked, ordered):**
1. Community device contributions (EB-026 design, then build) behind the D2 gate. Needs an
   Android app or signed host harness, a consent flow, and the spec §7 trust model.
2. Android app (native, emits the same schema). Required for (1).
3. ExecuTorch+XNNPACK on Android (same runtime across platforms); llama.cpp on iOS.
4. Standard model set and published gold artifacts at scale (old Phase 2).
5. Arm-specific depth: SME2-capable device runs, GPU/NPU paths, each labelled by compute unit.
6. Raspberry Pi 5 / embedded Arm boards.
7. African-language quality eval (Twi, Ewe, Ga, Hausa). Depends on the quality-proxy spec question (§10.3).
8. Non-text models (old Phase 3); consumer UX (old Phase 6).
9. Production telemetry; on-device tool broker (parked projects).

## Risk register

| # | Risk | Likelihood | Impact | Mitigation | Owner trigger |
|---|---|---|---|---|---|
| R1 | No Arm Android device available | Medium | High (M4 fails) | Decide OD1 by 2026-12-04; borrow a mid-range phone locally; ask Arm for a device only after M3 | No device by 2026-12-18 means M4 slips to next quarter and M5 drops EB-023 |
| R2 | KleidiAI cannot be toggled in isolation in llama.cpp, or is not used on the target CPU | Medium | Medium | EB-018 verifies against llama.cpp/KleidiAI docs and the build; EB-021 accepts "cannot isolate" as a valid, publishable finding | EB-018 outcome |
| R3 | llama.cpp tools do not expose spec metrics (TTFT, per-token timing, peak RSS) the way the spec defines them | Medium | Medium | EB-018 maps each metric to source or `null`; spec labels any definitional difference; no silent mixing with iOS numbers | EB-018 outcome |
| R4 | Gated models (Llama, Gemma) block export or artifact redistribution | Medium | Medium | EB-006 prefers an ungated 3rd family if Gemma is blocked; EB-015 checks licences before publishing any artifact; recipes are always publishable | EB-005/006 |
| R5 | Exports need Colab (ExecuTorch has no macOS-x86_64 wheel; the dev Mac is Intel) | High | Low | Accept; recipes stay pinned and idempotent; record the Colab environment in each artifact entry | none |
| R6 | Thermal confounds make numbers non-comparable | High | Medium | Methodology doc: cooldown gate, `nominal` start required for headline numbers, throttled label otherwise | Any headline row not at nominal |
| R7 | Holiday and part-time capacity slip | High | Medium | M3 has a buffer to 2027-01-15; cut P2 tickets first; weekly re-plan | Two weeks with no ticket closed |
| R8 | Positioning reads as Arm-sponsored | Low | High | D4; owner reviews all outreach text; no Arm logos | Any draft with "Arm" in the project name |
| R9 | Scope creep from the ambassador goal (talks, AMAs, more runtimes) crowds out Build | Medium | High | Pillar ratio in VISION; anything not in a ticket waits for the weekly review | Teach/Enable time over 30% for two weeks |
| R10 | Single iPhone unit and single Android unit: per-unit variance is unknown | High | Low | Label as single-unit; clustering is a community-phase concern | none |

## Open decisions (owner's call)

| ID | Decision | Recommendation | Needed by |
|---|---|---|---|
| OD1 | Which physical Arm Android phone(s) can you use? (SoC, RAM) | One mid-range phone common in Ghana, plus a flagship if borrowable | 2026-12-04 |
| OD2 | 3rd model family: Gemma-3-1B (gated, distinct template) or SmolLM2 (ungated, smaller size point) | Gemma-3-1B *if* EB-006 confirms ExecuTorch 1.5.0 export support and licence access; else SmolLM2-360M | 2026-11-28 (EB-006) |
| OD3 | Base or instruct variants for benchmarking | Instruct variants with each model's own chat template; perf is unaffected, and prompts look like real use | 2026-11-21 (EB-003) |
| OD4 | Repo: rename `fortuna` to `edgebench`, or start a fresh repo | Rename, and move Fortuna leftovers to an `archive/fortuna` tag/branch; keep history | 2026-12-18 (EB-013) |
| OD5 | Licence | Apache-2.0 (patent grant; same as ExecuTorch; compatible with MIT llama.cpp) | 2026-12-18 (EB-014) |
| OD6 | Publish model artifacts (`.pte`/GGUF) to HF, or recipes only | Recipes always; artifacts only where the licence permits (EB-015) | 2027-01-08 |
| OD7 | Real weekly hours available | Confirm 10 to 12 h; if under 8 h, drop M5 to EB-022 + EB-027 only | 2026-11-21 |
| OD8 | Workshop venue (for example a GDG or university group in Accra) and whether delivery is in this quarter | Outline only this quarter; deliver next quarter with M4 material | 2027-01-31 |
