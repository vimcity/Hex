# Tinycast dictation trial

## Plan
Try Tinycast's built-in local dictation and its separate Quick Actions on real use before deciding whether it can replace Hex for everyday dictation. Do not modify Tinycast or Hex in this trial.

## Decisions
- Trial the integrated product first: Tinycast dictation is local Core ML; Parakeet decoder/joint use CPU+ANE. Redux encoder intentionally CPU+GPU due long ANE compile; Ultra encoder uses ANE. Qwen models also Core ML.
- Keep raw transcription/insertion and LLM transformation conceptually separate. Try Tinycast's preview-first custom Quick Action (or Rewrite) manually on selected dictated text; extensions do not have documented access to dictation transcript/audio and cannot add a post-transcription hook.
- No Tinycast fork, extension build, port, or Hex retirement unless trial exposes a concrete gap worth solving. Anonymization needs human review; no anonymity guarantee.

## Trial checklist
1. Install/open Tinycast from the user's chosen source; enable Dictation, grant microphone, download a model, assign a shortcut. Use press-toggle mode; select output and confirm accessibility only if pasting.
2. Try Parakeet Redux first (default; 220 MB; 25 languages). Compare against Ultra/Qwen only if accuracy/language coverage warrants it. Note warm first-run/model-load delays and cold next-run behavior. Keep dictation audio local.
3. Use Ctrl+T-like toggle workflow if configurable; compare hold vs toggle, reliability, paste/copy, capitalization, active-app targeting, long ramblings and technical proper nouns. Keep a small private set of representative phrases and score verbatim accuracy, latency, edits, glitches, and friction.
4. Dictate a representative paragraph, select it, run a custom Quick Action for "preserve meaning and my voice; only light cleanup" and inspect preview/diff before replacing. Optionally test a separate anonymize prompt with fictitious data, reviewing all identifiers manually.
5. Compare daily-use friction with Hex: settings/permissions, shortcut reliability, model performance, cleanup quality, repeat edits, and whether one-app workflow is genuinely better.

## Decision gates
- If raw dictation is not a clear win over Hex, stop: keep Hex and do not integrate.
- If Tinycast dictation is strong but manual Quick Action is acceptable, use Tinycast alone for dictated text + explicit preview action; no code needed.
- If the extra selection/action step is a frequent real annoyance, ask Tinycast upstream whether they accept a native post-transcription hook proposal. Do not implement a fork/plugin before that answer; the extension API does not expose the required hook.
- If lightweight automatic cleanup is desired, compare Tinycast Quick Actions' available model/provider latency and preview approach. Don't silently auto-run stronger brain-dump planning; reserve that for explicit, reviewable transformation.

## Current evidence
- Local source clone: `~/Projects/tinycast`, clean `main` at `204a37e2` when inspected (2026-12-03).
- Tinycast supports local Parakeet Ultra/Redux and Qwen 0.6/1.7B with Core ML; dictation runs in separate helper, audio in memory. Settings exposes model, shortcut mode, live insertion, capitalization adaptation, and memory release.
- Tinycast's native Quick Actions and custom prompts work on selected text through its AI provider layer, with previews. Dictation currently inserts recognized/formatted text directly; no transcript-to-Quick-Action hook.
- Tinycast Raycast extensions run as JS commands in JavaScriptCore. Documented APIs don't provide dictation audio/transcript or a native dictation postprocess callback. Thus not a route to equivalent automatic cleanup without Tinycast changes.
- Official docs inspected: https://tinycast.dev/docs/features/dictation/ ; https://tinycast.dev/docs/extensions/ ; https://tinycast.dev/docs/extensions/compatibility/ ; https://tinycast.dev/docs/features/quick-actions/ .

## State / next checkpoint
No repo changes made. Next action is user's hands-on Tinycast dictation trial; return with concrete notes, then decide whether Quick Actions meet the cleanup use case. Do not download models or change app permissions/service on user's behalf without request.
