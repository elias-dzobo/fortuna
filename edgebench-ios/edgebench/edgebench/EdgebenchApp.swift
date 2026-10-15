//
//  EdgebenchApp.swift
//  edgebench — standalone SwiftUI harness
//
//  The UI is an instrument, not a product: load the bundled model once, run each
//  workload on demand (or all), watch the live thermal state (a bad state means a
//  throttled, non-comparable result), export the record. Measurement lives in
//  EdgebenchEngine; this file only drives it.
//

import SwiftUI
import UIKit

@main
struct EdgebenchApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

// MARK: - Bundled build identity (keep in sync with models/artifacts.yaml)

enum Bundled {
    static let modelResource = "qwen3_0_6b_8da4w_et150_sdpa"  // fused SDPA+KV-cache build
    static let tokenizerResource = "tokenizer"
    static let specialTokens: [String] = []                   // HF tokenizer.json carries its own

    static let buildMeta = BuildInfo(
        artifact_id: "qwen3-0.6b.8da4w.executorch.gold",
        source_model: "Qwen/Qwen3-0.6B",
        weights_sha256: "07786b553d9661d36431426d06c268f385d453314f6722ca79f66c7e79653b48",
        quant: "8da4w", runtime: "executorch", backend: "xnnpack", provenance_tier: "gold",
        model_size_mb: 0, load_time_ms: 0)
}

// MARK: - View model

@MainActor
final class BenchVM: ObservableObject {
    @Published var modelLoaded = false
    @Published var loading = false
    @Published var runningId: String?            // workload id currently running, or "ALL"
    @Published var status = "Load the model to begin"
    @Published var errorText = ""
    @Published var results: [String: WorkloadResult] = [:]
    @Published var savedPath = ""
    @Published var thermal = EdgebenchEngine.thermalStateString()
    @Published var shaVerified = false
    @Published var loadedShaShort = ""

    let workloads = Workloads.all
    private var engine: EdgebenchEngine?

    init() {
        NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.thermal = EdgebenchEngine.thermalStateString() }
        }
    }

    var busy: Bool { loading || runningId != nil }

    func loadModel() {
        guard engine == nil, !loading else { return }
        loading = true; errorText = ""; status = "Locating model…"
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                guard let m = Bundle.main.path(forResource: Bundled.modelResource, ofType: "pte") else {
                    throw Self.err("\(Bundled.modelResource).pte not in app bundle") }
                guard let t = Bundle.main.path(forResource: Bundled.tokenizerResource, ofType: "json") else {
                    throw Self.err("\(Bundled.tokenizerResource).json not in app bundle") }
                let e = EdgebenchEngine(modelPath: m, tokenizerPath: t,
                                        specialTokens: Bundled.specialTokens, buildMeta: Bundled.buildMeta)
                await self.set("Loading model…")
                try e.load()
                await self.onLoaded(e)
            } catch { await self.fail(error.localizedDescription) }
        }
    }

    func run(_ w: Workload) { runSet([w], id: w.id) }
    func runAll() { runSet(workloads, id: "ALL") }

    private func runSet(_ ws: [Workload], id: String) {
        guard let engine, runningId == nil else { return }
        runningId = id; errorText = ""; savedPath = ""
        UIApplication.shared.isIdleTimerDisabled = true   // no auto-lock mid-run (corrupts timing)
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                for w in ws {
                    let r = try engine.runWorkload(w, runs: 5, warmup: 1) { msg in
                        Task { @MainActor in self.status = msg }
                    }
                    await self.store(r)
                }
                await self.doneRunning()
            } catch { await self.fail(error.localizedDescription) }
        }
    }

    func export() {
        guard let engine, !results.isEmpty else { return }
        let ordered = workloads.compactMap { results[$0.id] }   // registry order
        do { savedPath = try engine.save(engine.makeRecord(results: ordered)) }
        catch { errorText = "\(error)" }
    }

    nonisolated private static func err(_ m: String) -> NSError {
        NSError(domain: "edgebench", code: 1, userInfo: [NSLocalizedDescriptionKey: m])
    }
    private func set(_ s: String) { status = s }
    private func onLoaded(_ e: EdgebenchEngine) {
        engine = e; modelLoaded = true; loading = false; status = "Ready"
        thermal = EdgebenchEngine.thermalStateString()
        shaVerified = e.shaVerified
        loadedShaShort = String(e.loadedSha256.prefix(12))
    }
    private func store(_ r: WorkloadResult) {
        results[r.id] = r; thermal = EdgebenchEngine.thermalStateString()
    }
    private func doneRunning() {
        runningId = nil; status = "Idle"; thermal = EdgebenchEngine.thermalStateString()
        UIApplication.shared.isIdleTimerDisabled = false
    }
    private func fail(_ m: String) {
        errorText = m; runningId = nil; loading = false
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

// MARK: - View

struct ContentView: View {
    @StateObject private var vm = BenchVM()

    private var thermalColor: Color {
        switch vm.thermal {
        case "nominal": return .green
        case "fair": return .yellow
        case "serious", "critical": return .red
        default: return .secondary
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("on-device LLM inference benchmark")
                        .font(.subheadline).foregroundStyle(.secondary)

                    deviceCard
                    buildCard

                    if !vm.modelLoaded {
                        Button { vm.loadModel() } label: {
                            Label(vm.loading ? "Loading model…" : "Load model", systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).disabled(vm.loading)
                    } else {
                        workloadList
                    }

                    if !vm.status.isEmpty { Text(vm.status).font(.callout).foregroundStyle(.secondary) }
                    if !vm.errorText.isEmpty { Text(vm.errorText).font(.callout).foregroundStyle(.red) }
                    if !vm.savedPath.isEmpty {
                        Text("Saved: \(vm.savedPath)").font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                .padding()
            }
            .navigationTitle("edgebench")
        }
    }

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("thermal", systemImage: "thermometer.medium").font(.caption).foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 6) {
                    Circle().fill(thermalColor).frame(width: 8, height: 8)
                    Text(vm.thermal).font(.caption).foregroundStyle(thermalColor)
                }
            }
            if vm.thermal != "nominal" {
                Text("Results are only comparable at thermal=nominal — let the device cool.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }

    private var buildCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(Bundled.buildMeta.artifact_id).font(.caption).foregroundStyle(.secondary)
            Text("\(Bundled.buildMeta.quant) · \(Bundled.buildMeta.runtime) · \(Bundled.buildMeta.backend) · \(Bundled.buildMeta.provenance_tier)")
                .font(.caption2).foregroundStyle(.secondary)
            Text("\(Bundled.modelResource).pte").font(.caption2).foregroundStyle(.secondary)
            if vm.modelLoaded {
                if vm.shaVerified {
                    Label("sha256 verified · \(vm.loadedShaShort)…", systemImage: "checkmark.seal")
                        .font(.caption2).foregroundStyle(.green)
                } else {
                    Label("sha256 MISMATCH — bundled .pte ≠ declared build", systemImage: "exclamationmark.triangle")
                        .font(.caption2).foregroundStyle(.red)
                }
            }
        }
    }

    private var workloadList: some View {
        VStack(spacing: 10) {
            ForEach(vm.workloads, id: \.id) { w in
                workloadRow(w)
            }
            HStack {
                Button { vm.runAll() } label: {
                    Label("Run all", systemImage: "play.circle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).disabled(vm.busy)
                Button { vm.export() } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered).disabled(vm.results.isEmpty || vm.busy)
            }
        }
    }

    private func workloadRow(_ w: Workload) -> some View {
        let r = vm.results[w.id]
        let isRunning = vm.runningId == w.id || vm.runningId == "ALL"
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(w.label).font(.subheadline)
                    Text("\(w.promptClass) prompt → \(w.responseClass) response")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Button { vm.run(w) } label: {
                    if isRunning { ProgressView() } else { Image(systemName: "play.fill") }
                }
                .buttonStyle(.bordered).disabled(vm.busy)
            }
            if let r {
                Text(String(format: "TTFT %.0f ms  ·  decode %.1f tok/s  ·  peak %.0f MB  ·  %d tok",
                            r.ttft_ms.p50, r.decode_tok_per_sec.p50, r.peak_rss_mb.p50, r.generated_tokens_median))
                    .font(.caption).foregroundStyle(.primary)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }
}
