//
//  Benchmark.swift
//  edgebench — per-run measurement recorder
//
//  Runtime-agnostic: it wraps a token stream. The FIRST recorded token marks the
//  prefill→decode boundary (TTFT); throughput is computed over the decode window
//  only, so prefill never contaminates tok/s (spec §2, §5).
//

import Foundation

/// One measured generation run.
struct BenchmarkResult {
    let ttftMs: Double          // prefill latency: submit -> first token
    let decodeTokPerSec: Double // steady-state decode (eq. 1), prefill excluded
    let totalMs: Double
    let genTokens: Int
    let peakMemoryMB: Double
}

/// Records timing + memory for a single generation.
///
///   let rec = BenchmarkRecorder()
///   rec.start()                 // immediately before submitting the prompt
///   // in the per-token callback:
///   rec.recordToken()
///   // after generation returns:
///   let result = rec.finish()
final class BenchmarkRecorder {
    private var startNs: UInt64 = 0
    private var firstTokenNs: UInt64 = 0
    private var lastTokenNs: UInt64 = 0
    private var genTokens = 0
    private var peakMemoryMB = 0.0

    func start() {
        startNs = DispatchTime.now().uptimeNanoseconds
        firstTokenNs = 0
        lastTokenNs = 0
        genTokens = 0
        peakMemoryMB = 0
        sampleMemory()
    }

    /// Call once per generated token. First call marks TTFT; rest feed throughput.
    func recordToken() {
        let now = DispatchTime.now().uptimeNanoseconds
        if firstTokenNs == 0 { firstTokenNs = now }   // prefill boundary
        lastTokenNs = now
        genTokens += 1
        sampleMemory()
    }

    func finish() -> BenchmarkResult {
        let endNs = DispatchTime.now().uptimeNanoseconds
        let ttftMs = firstTokenNs > 0 ? ms(startNs, firstTokenNs) : 0
        let totalMs = ms(startNs, endNs)
        // decode window = first token -> last token; tok/s over tokens AFTER the first.
        let decodeMs = (firstTokenNs > 0 && lastTokenNs > firstTokenNs) ? ms(firstTokenNs, lastTokenNs) : 0
        let decodeTokens = max(genTokens - 1, 0)
        let tokPerSec = decodeMs > 0 ? Double(decodeTokens) / (decodeMs / 1000.0) : 0
        return BenchmarkResult(
            ttftMs: ttftMs,
            decodeTokPerSec: tokPerSec,
            totalMs: totalMs,
            genTokens: genTokens,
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
