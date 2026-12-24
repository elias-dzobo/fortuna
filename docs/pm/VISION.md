# edgebench vision

## Mission

Make on-device LLM performance on Arm devices **measurable, reproducible, and honest**,
so developers can pick a model, runtime, and quantization for real hardware from evidence
instead of marketing numbers. A second purpose: edgebench is how its maintainer learns
on-device inference from first principles. Every number has to be explained, not just
reported.

## Positioning

> An independent, open-source benchmark for on-device LLM/SLM inference across the Arm
> device ecosystem (Android and Apple silicon phones today, embedded later), built on a
> published methodology and sha256-pinned builds.

The maintainer's personal positioning, "AI performance, optimization and deployment across
the Arm ecosystem", is served by three pillars, kept in proportion:

- **Build (about 70% of time):** edgebench itself. Everything else draws its credibility
  from this.
- **Teach (about 20%):** tutorials, an Arm Learning Path, a workshop. Each one is built
  from real edgebench results and methods.
- **Enable (about 10%):** upstream issues and docs fixes that come from real findings
  (benchmark repros, docs gaps). Not kernel work in this horizon.

edgebench is **not** an Arm product and is not presented as Arm-sponsored or
Arm-endorsed. "Arm Mobile AI Performance Observatory" is not used as the project name; the
name stays **edgebench** (trademark and sponsorship-perception risk). Any Arm relationship
is described exactly as agreed, in writing.

## Target users

1. **Mobile and embedded ML engineers** choosing a model, quant, and runtime for a target
   phone. They need comparable TTFT, decode, memory, and thermal numbers.
2. **Runtime and kernel developers** (ExecuTorch, llama.cpp, KleidiAI, XNNPACK) who want
   reproducible, real-device repros of performance behaviour.
3. **Learners and educators**, especially in Ghana and the wider African developer
   community, where devices are mostly mid-range Android. They need a method they can run
   on the phone they own.

## What edgebench is

- A **spec** (`docs/EDGEBENCH_SPEC.md`): metric definitions, a workload matrix, a protocol.
- A **registry** of models and sha256-pinned artifacts with provenance tiers.
- **Native harnesses** per platform (iOS + ExecuTorch today; Android + llama.cpp next) that
  emit one versioned, schema-validated result record.
- A public, raw **results corpus** and a static results page.

## What edgebench is NOT

- Not a leaderboard of unverified numbers. Community submissions wait until the method
  and harness are proven across models, runtimes, and platforms.
- Not a quality or accuracy benchmark (yet). Quality proxy is an open spec question.
- Not a runtime, a kernel library, or a chat app.
- Not production telemetry or an on-device tool broker (parked projects).
- Not an NPU-vs-CPU marketing comparison. CPU, GPU, and NPU results are labelled
  separately, and an NPU result is never presented as evidence of Arm CPU optimization.

## Principles

1. **Measure first, explain from first principles.** Every headline number comes with the
   bottleneck that explains it (bandwidth ceiling, compute-bound prefill, thermal).
2. **Never fake a field.** Unknown means `null` with a reason. Debug and throttled runs
   are labelled, never mixed silently.
3. **A model is a tuple, not a name.** sha256 of the file actually run, plus runtime,
   version, backend, quant, compute unit.
4. **Prove, then scale.** Generality and methodology come before breadth and community.
5. **Physical devices only.**
6. **Narrow and deep.** Two runtimes done properly beat five done badly.
7. **Unverified claims are labelled.** Facts about KleidiAI, SME2, i8mm, or which kernels
   a runtime uses on a chip are checked against primary docs and the build itself
   before they are written as fact.

## Success metrics (90-day horizon, ending 2027-02-12)

**Leading (we control these):**

| Metric | Target by 2027-02-12 |
|---|---|
| Schema-valid result records committed in `results/` | at least 12 (3 models on iPhone, plus Android runs) |
| Model families through the unchanged iOS harness | 3 families, at least 2 sizes |
| Runtimes with a native or host-driven adapter | 2 (ExecuTorch+XNNPACK, llama.cpp) |
| Physical devices with published results | 2 (iPhone 16 Plus plus at least 1 Arm Android phone) |
| Controlled KleidiAI on/off comparison published | 1 (or a documented finding that it cannot be isolated) |
| Teaching artifacts | 1 tutorial published, 1 Learning Path draft, 1 workshop outline |
| Upstream contributions filed | at least 1 issue or docs PR with a reproducible repro |
| Weekly PM updates committed | at least 10 of 13 weeks |

**Lagging (signals, not goals to game):**

| Metric | Target |
|---|---|
| Public repo with LICENSE, CONTRIBUTING, reproducible headline number | live by 2027-01-15 |
| Arm developer-relations or ambassador contact who replies | at least 1 conversation |
| External interactions (issue, PR, model request, or reproduced number from a non-maintainer) | at least 3 |
| GitHub stars | at least 25 (vanity; only as a reach signal) |
| Upstream issue or PR acknowledged by maintainers | at least 1 |
