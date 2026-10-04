//
//  Benchmark.swift
//  edgebench — per-run measurement recorder
//
//  Runtime-agnostic: it timestamps every token callback. TTFT is the time to the
//  first REAL token (end of prefill); decode throughput is computed over the decode
//  window only, so prefill never contaminates tok/s (spec §2, §5).
//
//  Why the priming filter: ExecuTorch's TextRunner fires one callback at
//  generate-start, before prefill compute (observed: first callback ~0.06 ms,
//  callback count = maxNewTokens + 1). A real decoded token cannot arrive within a
//  few ms of submit, so any leading callback inside `primingThresholdNs` is that
//  priming emission and is excluded — the first callback after it is the true
//  first token. This is a physical bound, not a guess about runner internals.
//

import Foundation

/// One measured generation run.
struct BenchmarkResult {
    let ttftMs: Double          // submit -> first REAL token (prefill latency)
    let decodeTokPerSec: Double // steady-state decode (eq. 1), prefill excluded
    let totalMs: Double         // submit -> last token
    let genTokens: Int          // real generated tokens (priming callbacks excluded)
    let peakMemoryMB: Double
}

/// Records per-token timestamps + memory for a single generation.
///
///   let rec = BenchmarkRecorder()
///   rec.start()                 // immediately before submitting the prompt
///   // in the per-token callback:  rec.recordToken()
///   let result = rec.finish()   // after generation returns
final class BenchmarkRecorder {
    private var startNs: UInt64 = 0
    private var tokenNs: [UInt64] = []
    private var peakMemoryMB = 0.0

    /// A decoded token cannot plausibly arrive within this window of submit;
    /// earlier callbacks are the runner's priming emission. 5 ms is far below any
    /// real prefill latency, yet far above the ~0.06 ms priming callback.
    private let primingThresholdNs: UInt64 = 5_000_000  // 5 ms

    func start() {
        startNs = DispatchTime.now().uptimeNanoseconds
        tokenNs.removeAll(keepingCapacity: true)
        peakMemoryMB = 0
        sampleMemory()
    }

    /// Call once per token callback. We just record the time; classification into
    /// prefill vs decode happens in finish().
    func recordToken() {
        tokenNs.append(DispatchTime.now().uptimeNanoseconds)
        sampleMemory()
    }

    func finish() -> BenchmarkResult {
        let endNs = DispatchTime.now().uptimeNanoseconds
        let totalMs = ms(startNs, endNs)

        // First callback landing > threshold after start = the first REAL token
        // (prefill done). Everything before it is priming and is dropped.
        guard let k = tokenNs.firstIndex(where: { ($0 &- startNs) > primingThresholdNs }) else {
            // No real token seen (shouldn't happen on a real run).
            return BenchmarkResult(ttftMs: 0, decodeTokPerSec: 0, totalMs: totalMs,
                                   genTokens: 0, peakMemoryMB: peakMemoryMB)
        }

        let firstRealNs = tokenNs[k]
        let lastNs = tokenNs[tokenNs.count - 1]
        let realTokens = tokenNs.count - k                 // includes the first real token
        let ttftMs = ms(startNs, firstRealNs)

        // decode window = first real token -> last token; tok/s over tokens AFTER
        // the first real one (realTokens - 1 intervals).
        let decodeMs = ms(firstRealNs, lastNs)
        let decodeIntervals = realTokens - 1
        let decodeTokPerSec = (decodeIntervals > 0 && decodeMs > 0)
            ? Double(decodeIntervals) / (decodeMs / 1000.0) : 0

        return BenchmarkResult(
            ttftMs: ttftMs,
            decodeTokPerSec: decodeTokPerSec,
            totalMs: totalMs,
            genTokens: realTokens,
            peakMemoryMB: peakMemoryMB
        )
    }

    private func ms(_ a: UInt64, _ b: UInt64) -> Double {
        Double(b &- a) / 1_000_000.0
    }

    /// Resident memory of this process (MB); we keep the max across the run — that
    /// peak is what decides whether a bigger model OOMs on device (spec §5 peak_rss).
    private func sampleMemory() {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kerr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return }
        peakMemoryMB = max(peakMemoryMB, Double(info.resident_size) / 1_048_576.0)
    }
}
