# Hex Personal

Personal Hex fork for local voice dictation on macOS.

## Install

```bash
task install
```

Installs `/Applications/Hex.app`. Quit Hex before updating; the installer retains
its bundle identity and backs up the previous app. This preserves its sandbox
settings and model cache. Launch Hex after the install.

## Update From Upstream

Merge upstream without replacing the installed app:

```bash
./dev/sync-upstream.sh --stash --no-install
```

Review the merge, then quit Hex and run `task install`. The sync script's
legacy default installer targets `~/Applications/Hex Personal.app`; always use
`--no-install` to avoid creating a second app.

Check only:

```bash
./dev/sync-upstream.sh --check
# or: ./dev/check-upstream.sh
```

Merge without rebuilding:

```bash
./dev/sync-upstream.sh --no-install
```

Push your fork after syncing:

```bash
./dev/sync-upstream.sh --stash --no-install --push
```

`./dev/update-from-upstream.sh` is an alias for `./dev/sync-upstream.sh`.

Remotes:

- `origin` → your fork (`vimcity/Hex`)
- `upstream` → `kitlangton/Hex` (added automatically by the sync scripts)

## Notes

- Plain `Esc` stays free.
- `Ctrl+Esc` cancels recording.
- App auto-update is disabled in personal installs. Updates come through `git` + rebuild.

## License

MIT. See `LICENSE`.

## Local AI cleanup (experimental)

The installer preserves previous app copies under `.build/previous-installs/`
and refuses to replace an unrelated app. The sandboxed app may require
microphone, Accessibility, and Input Monitoring permissions after an ad-hoc-signed
rebuild; its stable bundle ID preserves its existing settings and model cache.

Under Settings → Local AI cleanup:

- Use **Test cleanup connection** to verify the saved key and local server. If
  cleanup fails, Hex pastes the original transcript instead.

- Leave cleanup disabled for the original fast dictation path.
- Enter your local OpenAI-compatible server's base URL and served model ID.
  For example, this setup uses Splash at `http://127.0.0.1:8001/v1` with
  `local-splash`; other runners such as oMLX use their own URL and model ID.
- If the server requires an API key, enter it and click **Save API key** (stored
  in Keychain, not the settings JSON). Hex does not import credentials from Pi.
- Edit the style guide, then enable cleanup. Start the runner separately.
- **Send non-thinking options** sends non-standard parameters supported by some
  runners; turn it off if your server rejects them.
- Add custom heard → preferred spellings in Word rules → Replacements. These
  are post-transcription replacements, not acoustic vocabulary training.

Pipeline: Parakeet/ANE → word rules/dictionary → optional local LLM cleanup →
output formatting → history/paste. The dictionary runs only once to avoid chained
expansions; preferred spellings are passed to the LLM as guidance, not guaranteed.
Scratchpad preview skips AI cleanup. Cleanup is local-only, can request non-thinking
mode with optional runner-specific parameters, and has a 15-second deadline. HTTP errors, empty/truncated output,
and exposed thinking text fall back to the dictionary-corrected transcript.
When history is enabled, expand **Original dictation** to compare against the output.
Timing diagnostics log cleanup latency without transcript content.

No model downloads, server restarts, MCP tools, or cloud providers are added.

### Personal vocabulary

In Settings → Local AI cleanup, choose a UTF-8 `.txt` file containing one
personal name or term per line. Blank lines and `#` comments are ignored.
The app sends up to 100 terms / 1,000 characters with each cleanup, even if
the speech recognizer misspells one. This is a hint to the model, not a guarantee.
Existing `.org` glossary files remain supported. Definitions and links in Org
files are never sent. Add explicit heard → preferred replacements in Word rules
for recurring errors. Vocabulary hints do not change acoustic recognition.

The file picker grants the sandbox persistent access; the file is re-read each
cleanup. Missing or inaccessible files do not block dictation. Existing vocabulary
mining outputs are review-only and are not imported automatically.

Cleanup rejects heavily shortened long transcripts, changed numeric values, and
missing inline-code identifiers. These checks are conservative heuristics, not a
guarantee of semantic fidelity; review important text against Original dictation.
See [evaluation methodology](docs/local-cleanup-evaluation.md).
