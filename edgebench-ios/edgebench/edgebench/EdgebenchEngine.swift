//
//  EdgebenchEngine.swift
//  edgebench — Tier-1 native measurement engine (ExecuTorch / iOS)
//
//  Drives ExecuTorch's TextRunner, runs the 2x2 workload matrix with a FORCED
//  decode length (the thing react-native-executorch could not do), records
//  TTFT / decode tok/s / peak RSS per run via BenchmarkRecorder, captures the
//  device environment, and emits a spec-compliant run record (docs/EDGEBENCH_SPEC.md).
//
//  API reference: ExecuTorch v1.5.0 (ExecuTorchLLMTextRunner, NS_SWIFT_NAME TextRunner).
//    TextRunner(modelPath:tokenizerPath:)                   // HF json tokenizer (Qwen3/Phi)
//    TextRunner(modelPath:tokenizerPath:specialTokens:)     // tokenizers needing explicit specials
//    try runner.load()
//    try runner.generate(prompt, Config { $0.sequenceLength = N; $0.maximumNewTokens = M; $0.temperature = 0 }) { token in ... }
//    runner.reset()   // clears KV cache + start position between runs
//  This API is marked experimental upstream — if a symbol moved, it moved here.
//

import Foundation
import ExecuTorchLLM
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Workloads (the 2x2 matrix, mirrors eval/benchmarkWorkloads.ts)

struct Workload {
    let id: String
    let promptClass: String       // "short" | "long"
    let responseClass: String     // "short" | "long"
    let label: String
    let prompt: String
    /// Max total sequence length (context ceiling). NOTE: the current baseline
    /// .pte was exported with max_context_length 1024, so long workloads are
    /// capped here; a gold artifact with a larger context is future work.
    let sequenceLength: Int
    /// Forced number of NEW tokens to generate (Config.maximumNewTokens). This is
    /// how we pin the decode window exactly — the thing the RN path could not do.
    let maxGenTokens: Int
}

enum Workloads {
    // Domain-free long context (~600 tokens) to stress prefill.
    static let longContext = """
    A modern smartphone system-on-chip integrates CPU performance and efficiency \
    cores, a GPU, an image signal processor, and a neural processing unit, all \
    drawing from a shared memory subsystem whose bandwidth usually sets the ceiling \
    on large-model inference. During decoding the device streams the entire set of \
    model weights out of memory for every token, so tokens-per-second is bounded by \
    the ratio of memory bandwidth to model size in bytes. Prefill processes all \
    prompt tokens in parallel and is limited by arithmetic throughput instead. As \
    the chip heats under sustained load the operating system lowers clock \
    frequencies to stay within its power and thermal envelope, so a benchmark that \
    runs for only a few seconds reports numbers a longer session cannot sustain, and \
    a device on external power is often allowed a higher thermal ceiling than one on \
    battery. A credible on-device benchmark therefore records latency, throughput, \
    thermal state, and power source, and distinguishes a brief burst from a \
    sustained run. Quantization reduces the bytes per weight, trading a little \
    numerical precision for a large cut in the data streamed per token, which is why \
    it is the most effective lever for decode speed on constrained hardware.
    """

    static let all: [Workload] = [
        Workload(id: "sp-sr", promptClass: "short", responseClass: "short",
                 label: "short prompt -> short response",
                 prompt: "What is 17 + 26? Reply with only the number.",
                 sequenceLength: 256, maxGenTokens: 32),
        Workload(id: "sp-lr", promptClass: "short", responseClass: "long",
                 label: "short prompt -> long response",
                 prompt: "Explain in thorough detail how a bicycle converts pedaling into forward motion.",
                 sequenceLength: 1024, maxGenTokens: 512),
        Workload(id: "lp-sr", promptClass: "long", responseClass: "short",
                 label: "long prompt -> short response",
                 prompt: "\(longContext)\n\nIn one short sentence, what is the main idea of the passage above?",
                 sequenceLength: 1024, maxGenTokens: 32),
        Workload(id: "lp-lr", promptClass: "long", responseClass: "long",
                 label: "long prompt -> long response",
                 prompt: "\(longContext)\n\nSummarize the passage, then expand on each point in detail.",
                 sequenceLength: 1024, maxGenTokens: 512),
    ]
}

// MARK: - Result schema (spec §8; Codable → JSON)

struct MetricStat: Codable {
    let p50: Double
    let p90: Double
    let runs: Int
}

struct WorkloadResult: Codable {
    let id: String
    let prompt_class: String
    let response_class: String
    let ttft_ms: MetricStat
    let decode_tok_per_sec: MetricStat
    let total_ms: MetricStat
    let peak_rss_mb: MetricStat
    let generated_tokens_median: Int
}

struct BuildInfo: Codable {
    let artifact_id: String
    let source_model: String
    let weights_sha256: String
    let quant: String
    let runtime: String
    let backend: String
    let provenance_tier: String
    let model_size_mb: Double
    let load_time_ms: Double
}

struct DeviceInfo: Codable {
    let platform: String
    let os_version: String
    let hw_machine: String        // e.g. "iPhone16,1" — honest hw id, not a marketing SoC name
    let ram_gb: Double
    let thermal_state: String
    let power_source: String
    let low_power_mode: Bool
}

struct RunRecord: Codable {
    let schemaVersion: String
    let build: BuildInfo
    let device: DeviceInfo
    let workloads: [WorkloadResult]
    let generatedAt: String
}

// MARK: - Engine

final class EdgebenchEngine {
    enum EngineError: Error { case notLoaded, generateFailed(String) }

    private let modelPath: String
    private let tokenizerPath: String
    private let specialTokens: [String]
    private let buildMeta: BuildInfo   // identity fields from the registry (sha256, quant, …)

    private var runner: TextRunner?
    private var loadTimeMs: Double = 0
    private var modelSizeMB: Double = 0

    /// `buildMeta` carries the registry identity for this artifact. load_time_ms and
    /// model_size_mb are filled in by `load()`; the rest you pass from artifacts.yaml.
    /// `specialTokens` is optional — leave it empty for an HF `tokenizer.json`
    /// (Qwen3/Phi), which already carries its own special tokens.
    init(modelPath: String, tokenizerPath: String, specialTokens: [String] = [], buildMeta: BuildInfo) {
        self.modelPath = modelPath
        self.tokenizerPath = tokenizerPath
        self.specialTokens = specialTokens
        self.buildMeta = buildMeta
    }

    func load() throws {
        // --- diagnostics: confirm the bundled files are really there + their sizes ---
        func sizeMB(_ p: String) -> String {
            guard let n = (try? FileManager.default.attributesOfItem(atPath: p)[.size] as? NSNumber) ?? nil
            else { return "MISSING" }
            return String(format: "%.1f MB", n.doubleValue / 1_048_576.0)
        }
        print("edgebench: load() model=\(modelPath) [\(sizeMB(modelPath))]")
        print("edgebench: load() tokenizer=\(tokenizerPath) [\(sizeMB(tokenizerPath))]")

        let t0 = DispatchTime.now().uptimeNanoseconds
        // HF json tokenizers use the 2-arg init; tokenizers needing explicit
        // specials (e.g. some SentencePiece/tiktoken exports) use the 3-arg init.
        let r = specialTokens.isEmpty
            ? TextRunner(modelPath: modelPath, tokenizerPath: tokenizerPath)
            : TextRunner(modelPath: modelPath, tokenizerPath: tokenizerPath, specialTokens: specialTokens)
        do {
            try r.load()
        } catch {
            let ns = error as NSError
            print("edgebench: ❌ LOAD failed — domain=\(ns.domain) code=\(ns.code) userInfo=\(ns.userInfo)")
            throw error
        }
        let t1 = DispatchTime.now().uptimeNanoseconds
        runner = r
        loadTimeMs = Double(t1 &- t0) / 1_000_000.0
        if let attrs = try? FileManager.default.attributesOfItem(atPath: modelPath),
           let size = attrs[.size] as? NSNumber {
            modelSizeMB = size.doubleValue / 1_048_576.0
        } else {
            modelSizeMB = 0
        }
        print("edgebench: ✅ model loaded \(String(format: "%.0f", modelSizeMB)) MB in \(String(format: "%.0f", loadTimeMs)) ms")
    }

    /// Wrap raw text in the Qwen3 chat template (domain-free: no persona system prompt).
    private func chatWrap(_ text: String) -> String {
        "<|im_start|>user\n\(text)\n<|im_end|>\n<|im_start|>assistant\n"
    }

    /// One measured generation. Greedy (temperature 0) for a deterministic perf path.
    private func runOnce(_ w: Workload) throws -> BenchmarkResult {
        guard let runner else { throw EngineError.notLoaded }
        runner.reset()                       // clear KV cache + stats between runs
        let rec = BenchmarkRecorder()
        rec.start()
        do {
            try runner.generate(chatWrap(w.prompt), Config {
                $0.temperature = 0.0               // greedy: deterministic perf path
                $0.sequenceLength = w.sequenceLength
                $0.maximumNewTokens = w.maxGenTokens  // pin the decode window exactly
            }) { _ in
                rec.recordToken()            // first call = TTFT; rest = decode
            }
        } catch {
            let ns = error as NSError
            print("edgebench: ❌ GENERATE failed (\(w.id)) — domain=\(ns.domain) code=\(ns.code) userInfo=\(ns.userInfo)")
            throw EngineError.generateFailed("\(error)")
        }
        return rec.finish()
    }

    /// Run the full matrix: `warmup` discarded runs, then `runs` measured runs per
    /// workload, reported as p50/p90 (spec §6). Returns a spec-compliant record.
    /// Call off the main thread — generation blocks.
    func runMatrix(runs: Int = 5, warmup: Int = 1,
                   progress: ((String) -> Void)? = nil) throws -> RunRecord {
        guard runner != nil else { throw EngineError.notLoaded }

        var results: [WorkloadResult] = []
        for w in Workloads.all {
            for _ in 0..<max(warmup, 0) {               // warm-up (discarded)
                progress?("warmup: \(w.label)")
                _ = try runOnce(w)
            }
            var ttfts: [Double] = [], decs: [Double] = [], totals: [Double] = [], rss: [Double] = [], toks: [Int] = []
            for i in 0..<max(runs, 1) {
                progress?("\(w.label) — run \(i + 1)/\(runs)")
                let r = try runOnce(w)
                ttfts.append(r.ttftMs); decs.append(r.decodeTokPerSec)
                totals.append(r.totalMs); rss.append(r.peakMemoryMB); toks.append(r.genTokens)
            }
            results.append(WorkloadResult(
                id: w.id, prompt_class: w.promptClass, response_class: w.responseClass,
                ttft_ms: stat(ttfts), decode_tok_per_sec: stat(decs),
                total_ms: stat(totals), peak_rss_mb: stat(rss),
                generated_tokens_median: Int(percentile(toks.map(Double.init), 0.5))
            ))
        }

        let record = RunRecord(
            schemaVersion: "0.1.0-draft",
            build: BuildInfo(
                artifact_id: buildMeta.artifact_id, source_model: buildMeta.source_model,
                weights_sha256: buildMeta.weights_sha256, quant: buildMeta.quant,
                runtime: buildMeta.runtime, backend: buildMeta.backend,
                provenance_tier: buildMeta.provenance_tier,
                model_size_mb: modelSizeMB, load_time_ms: loadTimeMs),
            device: Self.deviceInfo(),
            workloads: results,
            generatedAt: ISO8601DateFormatter().string(from: Date()))
        return record
    }

    /// Encode the record to JSON and write it to the app's Documents dir. Returns the path.
    @discardableResult
    func save(_ record: RunRecord) throws -> String {
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try enc.encode(record)
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("edgebench_runs", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(record.build.artifact_id)_\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: url)
        return url.path
    }

    // MARK: - Stats

    private func stat(_ xs: [Double]) -> MetricStat {
        MetricStat(p50: percentile(xs, 0.5), p90: percentile(xs, 0.9), runs: xs.count)
    }
    private func percentile(_ xs: [Double], _ p: Double) -> Double {
        guard !xs.isEmpty else { return 0 }
        let s = xs.sorted()
        let idx = Int((Double(s.count - 1) * p).rounded())
        return s[idx]
    }

    // MARK: - Device info (spec §6 gating inputs; nothing faked)

    static func deviceInfo() -> DeviceInfo {
        var sys = utsname(); uname(&sys)
        let machine = withUnsafeBytes(of: &sys.machine) { raw -> String in
            let p = raw.baseAddress!.assumingMemoryBound(to: CChar.self)
            return String(cString: p)
        }
        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_000_000_000.0
        let lpm = ProcessInfo.processInfo.isLowPowerModeEnabled

        var thermal = "unknown", power = "unknown", osVersion = "unknown", platform = "unknown"
        #if canImport(UIKit)
        platform = "ios"
        osVersion = UIDevice.current.systemVersion
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "nominal"; case .fair: thermal = "fair"
        case .serious: thermal = "serious"; case .critical: thermal = "critical"
        @unknown default: thermal = "unknown"
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        switch UIDevice.current.batteryState {
        case .charging, .full: power = "external"; case .unplugged: power = "battery"
        default: power = "unknown"
        }
        #endif

        return DeviceInfo(platform: platform, os_version: osVersion, hw_machine: machine,
                          ram_gb: ramGB, thermal_state: thermal, power_source: power,
                          low_power_mode: lpm)
    }
}
