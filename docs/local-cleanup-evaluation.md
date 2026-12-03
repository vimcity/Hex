# Local dictation cleanup evaluation

> Historical evaluation: the app now supports a short plain-text vocabulary sent
> in full, rather than matching only terms already present in the transcript.

## Selected implementation

Keep Parakeet/ANE and the existing single-tap recording patch unchanged. Run one
optional, non-thinking local Splash cleanup request after deterministic word rules.

- Use a conservative, editable editing prompt: retain questions, reasoning,
  constraints, uncertainty, numbers, identifiers, and attribution; do not summarize.
- Keep an explicitly enabled personal Org glossary separate from replacement rules.
  Select it through the file picker, which stores a read-only security-scoped
  bookmark so the sandboxed app can re-open it after relaunch.
- Match literal terms/aliases locally; send only relevant canonical spellings, at
  most 12 entries and 1,000 characters. No embedding model or index is needed.
- Store meanings and source links in the Org file for human reference, but do not
  send them to the model or follow links. Tests showed unwanted factual rewriting
  when definitions/relationships were included.
- Do not automatically import mined candidates as replacement rules or invent
  phonetic aliases. Frequency identifies candidates, not correctness.
- Reject empty/truncated/thinking output, numeric-value changes, missing inline-code
  identifiers, and output below 45% of input word count for inputs of 200+ words.
  A rejection uses the dictionary-corrected original instead. These are heuristics,
  not semantic verification, and may reject legitimate edits.
- Keep original dictation in history when history is enabled.

## Local experiment, 2026-12-02

Used the already-running `local-splash` service, configured as Qwen3.6-35B-A3B
UD-Q2_K_XL. No model downloads, server restarts, or cloud inference.

Private fixtures: six unique user messages from Pi sessions associated with
CMT-Reboot (281–1,130 words), plus four synthetic safety cases. Generated 300
review-only vocabulary candidates and manually curated 27 starter glossary entries
from recurring terms and source notes. Tested nine prompt/context strategies over
the six real messages, four final safety cases, and six large-context/cache trials:
64 recorded cases. Chunked cases involved multiple HTTP calls.

Final production requests were built by compiling the actual Swift request builder,
not just a Python approximation. Production outputs were also passed through the
actual Swift numeric/code/length validator.

### Production cleanup latency

| Real fixture | Input words | Relevant spellings | HTTP latency |
| --- | ---: | ---: | ---: |
| Refactoring | 335 | 2 | 1.78 s |
| Timeouts | 281 | 0 | 1.59 s |
| UI feedback | 1,130 | 1 | 5.90 s |
| Navigation/permissions | 522 | 0 | 2.52 s |
| Application integration | 798 | 4 | 3.81 s |
| Thread context | 302 | 0 | 1.63 s |

Median 2.15 s for these six non-streaming requests, not a broad performance estimate.
One output was rejected because a source numeric token disappeared during an ASR
phrase correction. Short synthetic cases took 0.18–0.25 s and all passed the local
validator. These timings exclude audio capture, ASR, paste, and UI overhead.

### Large context is fast only when its prefix is already cached

The same short dictation was tested with enlarged reference context:

| Total prompt tokens | Cached tokens on first pass | First HTTP request | Exact-prefix repeat |
| ---: | ---: | ---: | ---: |
| 10,492 | 0 | 7.59 s | 1.78 s |
| 25,513 | 10,048 | 13.05 s | 1.77 s |
| 50,548 | 25,088 | 32.07 s | 2.18 s |

Server-reported prefill on the first pass: 5.91 s, 11.46 s, and 29.93 s respectively.
The latter two are partially cached, not fully cold measurements. The repeated
prefixes were almost entirely cached. Other requests and context changes can
invalidate that advantage. The 50k-token first pass would exceed Hex's 15-second
cleanup deadline. Generation tokens/sec does not describe prefill latency.

### Quality findings / limits

- The original short 'concise' prompt reduced one 798-word message to 131 words,
  losing caveats and substantive detail. It is not the default anymore.
- A candidate glossary containing generic uppercase words caused bad corrections
  involving `NOT` and `GET`. Mining output remains disabled until reviewed.
- Definitions sometimes made the model substitute a repository name based on its
  context instead of preserving the dictated statement. Only spellings are sent.
- Sentence-chunked cleanup sometimes changed who performed an action and resolved
  contradictions across chunk boundaries. It was not adopted.
- Conservative single-pass cleanup preserved more material, but sometimes retained
  too much filler on long/confused messages. This quantized model is not a reliable
  perfect copy editor. Original text and an off switch remain important.
- Numeric and lexical anchors are smoke checks, not a semantic quality score.
  A draft test anchor absent from the source was excluded from interpretation.
- RAM impact and microphone-to-paste latency were not measured. Do not treat these
  results as a comparison between Hex, Jot, FluidVoice, or Rust implementations.

## Reproduce without publishing personal material

`dev/mine-vocabulary.py` writes review-only JSON or Org candidates, with counts and
local source links. Output creation refuses to overwrite existing files.

`dev/benchmark-cleanup.py` accepts private JSON fixtures (`id`, `text`, optional
`anchors`), a glossary, and a new output filename. It uses the existing loopback
Splash configuration and credential in the explicitly selected Pi config file;
credentials are never included in the results. Any HTTP failure aborts the run.

To benchmark the actual production prompt, first build its Foundation-only tool:

```bash
swiftc -parse-as-library \
  HexCore/Sources/HexCore/Models/WordRemapping.swift \
  HexCore/Sources/HexCore/Models/PersonalGlossary.swift \
  HexCore/Sources/HexCore/Models/TranscriptCleanup.swift \
  dev/cleanup-request.swift -o .build/cleanup-request

python3 dev/benchmark-cleanup.py \
  --variant production --request-tool .build/cleanup-request \
  --fixtures /private/path/fixtures.json \
  --glossary ~/Documents/org/hex-dictation-glossary.org \
  --output .build/new-cleanup-results.jsonl
```

Other experimental variants accept a JSON glossary with `term`, `aliases`, and
`definition` fields. Their prompts are retained for comparison, not production use.

Raw conversations, notes, and before/after examples remain in ignored `.build/`
artifacts and the local Org handoff, not in committed fixtures.

## Verification

- Release app build and signature verification succeeded.
- 24 XCTest tests passed: settings migration, cleanup, glossary selection/privacy,
  and output guards. Three Python mining tests passed.
- Full Swift Testing/app-level execution remains unverified: the local toolchain
  crashes in SwiftTesting metadata inspection before tests connect. Prior Release
  app testing also hit an IssueReporting dependency linker failure. These are not
  passing tests; the successful Release build does not replace interactive review.
