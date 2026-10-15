//
//  EdgebenchApp.swift
//  edgebench — minimal standalone SwiftUI harness
//
//  The UI is deliberately an instrument, not a product: load the bundled model,
//  tap Run, get a spec-compliant run record. All measurement lives in
//  EdgebenchEngine; this file only drives it and shows progress.
//

import SwiftUI
import UIKit

@main
struct EdgebenchApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

// MARK: - Bundled build identity
//
// These MUST stay in sync with models/artifacts.yaml for the artifact you bundle.
// Baseline: qwen3-0.6b.8da4w.executorch.gold — base Qwen3-0.6B, exported with
// ExecuTorch 1.5.0 (matches the app's swiftpm-1.5.0 runtime) by our own recipe.
// See models/artifacts.yaml and docs/EDGEBENCH_SPEC.md §4.
enum Bundled {
    static let modelResource = "qwen3_0_6b_8da4w_et150_sdpa"  // fused SDPA+KV-cache build in the bundle
    static let tokenizerResource = "tokenizer"                // tokenizer.json in the bundle

    // Empty: Qwen3 ships an HF tokenizer.json that already carries its special
    // tokens, so the engine uses TextRunner's 2-arg initializer (same as the
    // upstream Phi-4 json-tokenizer test). If generation doesn't stop correctly,
    // that points at a tokenizer.json mismatch, not a missing specials list here.
    static let specialTokens: [String] = []

    static let buildMeta = BuildInfo(
        artifact_id: "qwen3-0.6b.8da4w.executorch.gold",
        source_model: "Qwen/Qwen3-0.6B",
        weights_sha256: "07786b553d9661d36431426d06c268f385d453314f6722ca79f66c7e79653b48",
        quant: "8da4w",
        runtime: "executorch",
        backend: "xnnpack",
        provenance_tier: "gold",
        model_size_mb: 0,   // filled in by engine.load()
        load_time_ms: 0     // filled in by engine.load()
    )
}

// MARK: - View model

@MainActor
final class BenchVM: ObservableObject {
    @Published var status = "Idle"
    @Published var running = false
    @Published var rows: [WorkloadResult] = []
    @Published var savedPath = ""
    @Published var errorText = ""

    func run() {
        guard !running else { return }
        running = true; errorText = ""; rows = []; savedPath = ""
        status = "Locating model…"
        // Keep the screen awake for the whole run — an auto-lock mid-run would let
        // iOS idle/suspend the app and corrupt the wall-clock timing.
        UIApplication.shared.isIdleTimerDisabled = true

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                guard let modelPath = Bundle.main.path(forResource: Bundled.modelResource, ofType: "pte") else {
                    throw NSError(domain: "edgebench", code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: "\(Bundled.modelResource).pte not in app bundle"])
                }
                guard let tokPath = Bundle.main.path(forResource: Bundled.tokenizerResource, ofType: "json") else {
                    throw NSError(domain: "edgebench", code: 2,
                                  userInfo: [NSLocalizedDescriptionKey: "\(Bundled.tokenizerResource).json not in app bundle"])
                }

                let engine = EdgebenchEngine(modelPath: modelPath, tokenizerPath: tokPath,
                                             specialTokens: Bundled.specialTokens, buildMeta: Bundled.buildMeta)
                await self.set(status: "Loading model…")
                try engine.load()

                let record = try engine.runMatrix(runs: 5, warmup: 1) { msg in
                    Task { await self.set(status: msg) }
                }
                let path = try engine.save(record)
                await self.finish(rows: record.workloads, path: path)
            } catch {
                await self.fail("\(error.localizedDescription)")
            }
        }
    }

    private func set(status: String) { self.status = status }
    private func finish(rows: [WorkloadResult], path: String) {
        self.rows = rows; self.savedPath = path; self.status = "Complete"; self.running = false
        UIApplication.shared.isIdleTimerDisabled = false
    }
    private func fail(_ msg: String) {
        self.errorText = msg; self.status = "Failed"; self.running = false
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

// MARK: - View

struct ContentView: View {
    @StateObject private var vm = BenchVM()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("on-device LLM inference benchmark").foregroundStyle(.secondary).font(.subheadline)
                    Text("Build: \(Bundled.buildMeta.artifact_id)").font(.caption).foregroundStyle(.secondary)

                    Button(vm.running ? "Running…" : "Run benchmark matrix") { vm.run() }
                        .buttonStyle(.borderedProminent).disabled(vm.running)

                    Text(vm.status).font(.callout)
                    if !vm.errorText.isEmpty {
                        Text(vm.errorText).foregroundStyle(.red).font(.callout)
                    }

                    ForEach(vm.rows, id: \.id) { r in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.id).font(.headline)
                            Text(String(format: "TTFT p50 %.0f ms  ·  decode p50 %.1f tok/s",
                                        r.ttft_ms.p50, r.decode_tok_per_sec.p50))
                            Text(String(format: "total p50 %.0f ms  ·  peak %.0f MB  ·  %d tok (median)",
                                        r.total_ms.p50, r.peak_rss_mb.p50, r.generated_tokens_median))
                                .font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 4)
                    }

                    if !vm.savedPath.isEmpty {
                        Text("Saved: \(vm.savedPath)").font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding()
            }
            .navigationTitle("edgebench")
        }
    }
}
