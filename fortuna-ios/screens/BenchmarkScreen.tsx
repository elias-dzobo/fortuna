import React, { useEffect, useRef, useState } from 'react';
import {
  StyleSheet,
  Text,
  View,
  Button,
  ScrollView,
  SafeAreaView,
  Platform,
} from 'react-native';
import * as FileSystem from 'expo-file-system/legacy';
import { useFortunaModel } from '../hooks/useFortunaModel';
import { BENCHMARK_WORKLOADS, BenchmarkWorkload } from '../eval/benchmarkWorkloads';

// One measured run of a single workload. This shape is the seed of the edgebench
// result schema (docs/EDGEBENCH_SPEC.md, TODO) — keep it honest:
//   - ttftMs: prefill latency (prompt submit -> first token)
//   - decodeTokPerSec: tokens AFTER the first, over the decode window only
//     (i.e. prefill is excluded, so this is the eq.1 bandwidth-bound number)
interface WorkloadResult {
  id: string;
  label: string;
  promptClass: string;
  responseClass: string;
  promptChars: number;
  ttftMs: number | null;
  totalMs: number;
  generatedTokens: number;
  decodeTokPerSec: number | null;
}

const RESULT_DIR = 'edgebench_runs';

export const BenchmarkScreen: React.FC = () => {
  const {
    isReady,
    isGenerating,
    sendMessage,
    response,
    token,
    error,
    downloading,
    downloadProgress,
    configure,
    getGeneratedTokenCount,
    activeModelFilename,
  } = useFortunaModel();

  const [running, setRunning] = useState(false);
  const [progressText, setProgressText] = useState('');
  const [results, setResults] = useState<WorkloadResult[]>([]);
  const [savedPath, setSavedPath] = useState('');

  const responseRef = useRef('');
  // Per-workload timing, captured via refs so values are readable synchronously
  // right after `await sendMessage(...)` resolves (state would be stale here).
  const genStartMsRef = useRef<number | null>(null);
  const firstTokenMsRef = useRef<number | null>(null);
  const awaitingFirstTokenRef = useRef(false);

  useEffect(() => {
    responseRef.current = response || '';
  }, [response]);

  // Mark the prefill->decode boundary the instant the first token arrives.
  useEffect(() => {
    if (!awaitingFirstTokenRef.current || !token || genStartMsRef.current == null) return;
    if (firstTokenMsRef.current == null) {
      firstTokenMsRef.current = Date.now();
      awaitingFirstTokenRef.current = false;
    }
  }, [token]);

  const runOne = async (w: BenchmarkWorkload): Promise<WorkloadResult> => {
    // Reset chat history so each workload is measured in isolation.
    configure({
      chatConfig: { initialMessageHistory: [], contextWindowLength: 5 },
      generationConfig: { temperature: 0.0 }, // greedy: deterministic perf path
    });

    firstTokenMsRef.current = null;
    awaitingFirstTokenRef.current = true;
    genStartMsRef.current = Date.now();

    await sendMessage(w.prompt);

    const endMs = Date.now();
    const startMs = genStartMsRef.current ?? endMs;
    const ttftMs = firstTokenMsRef.current != null ? firstTokenMsRef.current - startMs : null;
    const totalMs = endMs - startMs;
    const generatedTokens = getGeneratedTokenCount();

    // decode tok/s excludes prefill: (tokens-1) over (total - ttft).
    let decodeTokPerSec: number | null = null;
    if (ttftMs != null && generatedTokens > 1) {
      const decodeMs = totalMs - ttftMs;
      if (decodeMs > 0) decodeTokPerSec = (generatedTokens - 1) / (decodeMs / 1000);
    }

    awaitingFirstTokenRef.current = false;
    genStartMsRef.current = null;

    return {
      id: w.id,
      label: w.label,
      promptClass: w.promptClass,
      responseClass: w.responseClass,
      promptChars: w.prompt.length,
      ttftMs,
      totalMs,
      generatedTokens,
      decodeTokPerSec,
    };
  };

  const runMatrix = async () => {
    if (!isReady || !sendMessage) return;
    setRunning(true);
    setResults([]);
    setSavedPath('');

    const collected: WorkloadResult[] = [];
    try {
      for (let i = 0; i < BENCHMARK_WORKLOADS.length; i += 1) {
        const w = BENCHMARK_WORKLOADS[i];
        setProgressText(`Running ${i + 1}/${BENCHMARK_WORKLOADS.length}: ${w.label}`);
        const r = await runOne(w);
        collected.push(r);
        setResults([...collected]);
      }

      // Emit a structured run record (seed of the edgebench result schema).
      const runRecord = {
        schemaVersion: '0.0.1-draft',
        model: { filename: activeModelFilename },
        device: {
          platform: Platform.OS,
          osVersion: String(Platform.Version),
          // TODO: SoC, RAM, thermal state, power source are NOT exposed by RN —
          // these require the native path. Logged as a known gap, not faked.
        },
        generatedAt: new Date().toISOString(),
        workloads: collected,
      };

      const dir = `${FileSystem.documentDirectory}${RESULT_DIR}/`;
      await FileSystem.makeDirectoryAsync(dir, { intermediates: true });
      const safeName = activeModelFilename.replace(/[^a-zA-Z0-9_.-]/g, '_');
      const outPath = `${dir}${safeName}_${Date.now()}.json`;
      await FileSystem.writeAsStringAsync(outPath, JSON.stringify(runRecord, null, 2));
      setSavedPath(outPath);
      setProgressText(`Complete: ${BENCHMARK_WORKLOADS.length}/${BENCHMARK_WORKLOADS.length}`);
    } catch (e: any) {
      console.error('Benchmark failed:', e);
      setProgressText(`Failed: ${String(e?.message || e)}`);
    } finally {
      setRunning(false);
    }
  };

  return (
    <SafeAreaView style={styles.container}>
      <ScrollView contentContainerStyle={styles.content}>
        <Text style={styles.title}>edgebench</Text>
        <Text style={styles.subtitle}>on-device LLM inference benchmark</Text>

        <View style={styles.statusContainer}>
          <Text style={styles.statusText}>
            Status: {downloading
              ? `Downloading model (${(downloadProgress * 100).toFixed(1)}%)`
              : isReady ? 'Ready' : 'Loading model...'}
          </Text>
          <Text style={styles.statusSubText}>Model: {activeModelFilename}</Text>
          {downloading && (
            <View style={styles.progressBarBackground}>
              <View style={[styles.progressBarForeground, { width: `${downloadProgress * 100}%` }]} />
            </View>
          )}
          {running && <Text style={styles.generatingText}>{progressText}</Text>}
          {!running && !!progressText && <Text style={styles.statusSubText}>{progressText}</Text>}
          {error && <Text style={styles.errorText}>Error: {String(error)}</Text>}
        </View>

        <Button
          title={running ? 'Running benchmark...' : 'Run benchmark matrix'}
          onPress={runMatrix}
          disabled={!isReady || isGenerating || running}
        />

        {results.length > 0 && (
          <View style={styles.resultsContainer}>
            <Text style={styles.resultsTitle}>Results</Text>
            {results.map((r) => (
              <View key={r.id} style={styles.resultRow}>
                <Text style={styles.resultLabel}>{r.label}</Text>
                <Text style={styles.resultMetric}>
                  TTFT: {r.ttftMs != null ? `${r.ttftMs} ms` : 'n/a'}   ·   decode:{' '}
                  {r.decodeTokPerSec != null ? `${r.decodeTokPerSec.toFixed(1)} tok/s` : 'n/a'}
                </Text>
                <Text style={styles.resultSub}>
                  total {r.totalMs} ms · {r.generatedTokens} tok · prompt {r.promptChars} chars
                </Text>
              </View>
            ))}
            {!!savedPath && <Text style={styles.pathText}>Saved: {savedPath}</Text>}
          </View>
        )}

        {!!response && (
          <View style={styles.outputContainer}>
            <Text style={styles.outputLabel}>Last output</Text>
            <Text style={styles.outputText}>{response}</Text>
          </View>
        )}
      </ScrollView>
    </SafeAreaView>
  );
};

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#fff' },
  content: { padding: 20, paddingBottom: 40 },
  title: { fontSize: 28, fontWeight: 'bold', marginTop: 10, textAlign: 'center' },
  subtitle: { fontSize: 14, color: '#666', textAlign: 'center', marginBottom: 20 },
  statusContainer: { marginBottom: 15, padding: 10, backgroundColor: '#f5f5f5', borderRadius: 8 },
  statusText: { fontSize: 16 },
  statusSubText: { fontSize: 13, color: '#555', marginTop: 4 },
  generatingText: { fontSize: 15, color: 'blue', marginTop: 5 },
  errorText: { fontSize: 15, color: 'red', marginTop: 5 },
  progressBarBackground: { height: 10, backgroundColor: '#e0e0e0', borderRadius: 5, marginTop: 10, overflow: 'hidden' },
  progressBarForeground: { height: '100%', backgroundColor: '#4CAF50' },
  resultsContainer: { marginTop: 20, borderTopWidth: 1, borderTopColor: '#eee', paddingTop: 12 },
  resultsTitle: { fontSize: 18, fontWeight: '700', marginBottom: 10 },
  resultRow: { marginBottom: 14 },
  resultLabel: { fontSize: 14, fontWeight: '600' },
  resultMetric: { fontSize: 15, marginTop: 2 },
  resultSub: { fontSize: 12, color: '#777', marginTop: 2 },
  pathText: { marginTop: 8, fontSize: 11, color: '#444' },
  outputContainer: { marginTop: 20, borderTopWidth: 1, borderTopColor: '#eee', paddingTop: 10 },
  outputLabel: { fontSize: 16, fontWeight: 'bold', marginBottom: 6 },
  outputText: { fontSize: 14, lineHeight: 20, color: '#333' },
});
