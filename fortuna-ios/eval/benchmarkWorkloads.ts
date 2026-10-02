// edgebench workload matrix (seed).
//
// The 2x2 matrix isolates the two cost centers of LLM inference:
//   - PROMPT length  -> prefill cost (TTFT, KV-cache fill)
//   - RESPONSE length -> sustained decode cost (tok/s, thermal drift)
//
// NOTE (honest limitation): react-native-executorch@0.6.0 does NOT let us force
// an exact output length (no max_new_tokens). So "response length" is *requested*
// via the prompt instruction, not guaranteed. The real spec (docs/EDGEBENCH_SPEC.md,
// TODO) will pin exact token counts once we move to a runtime path that can cap
// decode length. Until then, treat response-length as approximate.

export type PromptClass = 'short' | 'long';
export type ResponseClass = 'short' | 'long';

export interface BenchmarkWorkload {
  id: string;
  promptClass: PromptClass;
  responseClass: ResponseClass;
  prompt: string;
  /** Human label for the quadrant, e.g. "long prompt -> short response". */
  label: string;
}

// A neutral, domain-free long context (~600-800 tokens) used to stress prefill.
// Domain-free on purpose: edgebench measures the engine, not any app's content.
const LONG_CONTEXT = `
The following is a technical passage used only to create a long input context.
A modern smartphone system-on-chip integrates several distinct compute units on a
single die: general-purpose CPU cores arranged in performance and efficiency
clusters, a graphics processing unit, an image signal processor, and a dedicated
neural processing unit. Each unit draws from a shared memory subsystem, and the
bandwidth of that subsystem frequently determines the ceiling on large-model
inference throughput. During language-model decoding, the device must stream the
entire set of model weights out of memory for every single token it generates,
which means that the achievable tokens-per-second is bounded above by the ratio of
memory bandwidth to model size in bytes. Prefill, by contrast, processes all of the
prompt tokens in parallel and is limited instead by arithmetic throughput. Thermal
behaviour complicates both: as the chip heats under sustained load, the operating
system reduces clock frequencies to stay within a power and temperature envelope,
so a benchmark that runs for only a few seconds will report numbers that a longer
session cannot sustain. Battery state matters too, because a device connected to
power is often permitted a higher thermal ceiling than one running on its battery.
A credible on-device benchmark therefore records not only latency and throughput
but also the thermal state, the power source, and whether the measurement reflects
a brief burst or a sustained run. Quantization reduces the number of bytes used to
represent each weight, trading a small amount of numerical precision for a large
reduction in the data that must be streamed per token, which is why it is the single
most effective lever for decode speed on constrained hardware.
`.trim();

export const BENCHMARK_WORKLOADS: BenchmarkWorkload[] = [
  {
    id: 'sp-sr',
    promptClass: 'short',
    responseClass: 'short',
    label: 'short prompt -> short response',
    prompt: 'What is 17 + 26? Reply with only the number.',
  },
  {
    id: 'sp-lr',
    promptClass: 'short',
    responseClass: 'long',
    label: 'short prompt -> long response',
    prompt:
      'Explain in thorough detail, over several paragraphs, how a bicycle ' +
      'converts a rider’s pedaling into forward motion.',
  },
  {
    id: 'lp-sr',
    promptClass: 'long',
    responseClass: 'short',
    label: 'long prompt -> short response',
    prompt: `${LONG_CONTEXT}\n\nIn one short sentence, what is the single main idea of the passage above?`,
  },
  {
    id: 'lp-lr',
    promptClass: 'long',
    responseClass: 'long',
    label: 'long prompt -> long response',
    prompt: `${LONG_CONTEXT}\n\nSummarize the passage, then expand on each point it raises in thorough detail over several paragraphs.`,
  },
];
