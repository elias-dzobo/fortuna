//
//  EdgebenchApp.swift
//  edgebench — standalone SwiftUI harness
//
//  Catalog-driven: the app holds a list of bundled models (mirroring
//  models/artifacts.yaml), you pick one, load it, run each workload, and export.
//  Measurement lives in EdgebenchEngine; this file only drives it.
//

import SwiftUI
import UIKit

@main
struct EdgebenchApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

// MARK: - Bundled model catalog (mirror of models/artifacts.yaml)

struct BundledModel: Identifiable {
    let id: String              // == buildMeta.artifact_id
    let name: String            // short display name
    let modelResource: String   // .pte basename in the bundle
    let tokenizerResource: String
    let tokenizerExt: String    // "json" (Qwen HF) | "model" (Llama tiktoken)
    let specialTokens: [String]
    let buildMeta: BuildInfo
}

enum ModelCatalog {
    static let qwen3_0_6b = BundledModel(
        id: "qwen3-0.6b.8da4w.executorch.gold", name: "Qwen3-0.6B",
        modelResource: "qwen3_0_6b_8da4w_et150_sdpa",
        tokenizerResource: "tokenizer", tokenizerExt: "json",
        specialTokens: [],
        buildMeta: BuildInfo(
            artifact_id: "qwen3-0.6b.8da4w.executorch.gold", source_model: "Qwen/Qwen3-0.6B",
            weights_sha256: "07786b553d9661d36431426d06c268f385d453314f6722ca79f66c7e79653b48",
            quant: "8da4w", runtime: "executorch", backend: "xnnpack", provenance_tier: "gold",
            model_size_mb: 0, load_time_ms: 0))

    // Phase-1 generality test: different family, size, tokenizer format.
    // sha256 is TODO until the export runs — until then the app will (correctly)
    // show a sha-mismatch warning, which is the honest state.
    static let llama3_2_1b = BundledModel(
        id: "llama-3.2-1b.8da4w.executorch.gold", name: "Llama-3.2-1B",
        modelResource: "llama3_2_1b_8da4w_et150",
        tokenizerResource: "llama_tokenizer", tokenizerExt: "model",
        specialTokens: [],
        buildMeta: BuildInfo(
            artifact_id: "llama-3.2-1b.8da4w.executorch.gold", source_model: "meta-llama/Llama-3.2-1B",
            weights_sha256: "TODO", quant: "8da4w", runtime: "executorch", backend: "xnnpack",
            provenance_tier: "gold", model_size_mb: 0, load_time_ms: 0))

    static let all = [qwen3_0_6b, llama3_2_1b]
}

// MARK: - View model

@MainActor
final class BenchVM: ObservableObject {
    @Published var selected: BundledModel = ModelCatalog.all[0]
    @Published var modelLoaded = false
    @Published var loading = false
    @Published var runningId: String?
    @Published var status = "Pick a model, then load it"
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

    /// Switch the selected model. Unloads any loaded engine and clears results so a
    /// run can never mix models.
    func select(_ m: BundledModel) {
        guard !busy, m.id != selected.id else { return }
        selected = m
        engine = nil; modelLoaded = false; results = [:]; savedPath = ""
        shaVerified = false; loadedShaShort = ""
        status = "Pick a model, then load it"
    }

    func loadModel() {
        guard engine == nil, !loading else { return }
        let sel = selected
        loading = true; errorText = ""; status = "Locating \(sel.name)…"
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                guard let m = Bundle.main.path(forResource: sel.modelResource, ofType: "pte") else {
                    throw Self.err("\(sel.modelResource).pte not in app bundle") }
                guard let t = Bundle.main.path(forResource: sel.tokenizerResource, ofType: sel.tokenizerExt) else {
                    throw Self.err("\(sel.tokenizerResource).\(sel.tokenizerExt) not in app bundle") }
                let e = EdgebenchEngine(modelPath: m, tokenizerPath: t,
                                        specialTokens: sel.specialTokens, buildMeta: sel.buildMeta)
                await self.set("Loading \(sel.name)…")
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
        UIApplication.shared.isIdleTimerDisabled = true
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
        let ordered = workloads.compactMap { results[$0.id] }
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
        shaVerified = e.shaVerified; loadedShaShort = String(e.loadedSha256.prefix(12))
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

                    modelPicker
                    deviceCard
                    buildCard

                    if !vm.modelLoaded {
                        Button { vm.loadModel() } label: {
                            Label(vm.loading ? "Loading \(vm.selected.name)…" : "Load \(vm.selected.name)",
                                  systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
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

    private var modelPicker: some View {
        Picker("Model", selection: Binding(
            get: { vm.selected.id },
            set: { id in if let m = ModelCatalog.all.first(where: { $0.id == id }) { vm.select(m) } }
        )) {
            ForEach(ModelCatalog.all) { Text($0.name).tag($0.id) }
        }
        .pickerStyle(.segmented)
        .disabled(vm.busy)   // switching while loaded unloads + clears via select()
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
            Text(vm.selected.buildMeta.artifact_id).font(.caption).foregroundStyle(.secondary)
            Text("\(vm.selected.buildMeta.quant) · \(vm.selected.buildMeta.runtime) · \(vm.selected.buildMeta.backend) · \(vm.selected.buildMeta.provenance_tier)")
                .font(.caption2).foregroundStyle(.secondary)
            Text("\(vm.selected.modelResource).pte").font(.caption2).foregroundStyle(.secondary)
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
            ForEach(vm.workloads, id: \.id) { w in workloadRow(w) }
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
