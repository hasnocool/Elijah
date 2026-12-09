# Elijah Terminal Shell — Stage 1 TODO

**Branch:** `feat/elijah-terminal-shell`  
**Scope:** Elijah application only. Do not alter TempleOS's global shell or keyboard system.

## Objective

Replace Elijah's minimal `GetS` prompt with a simple terminal-first interface inspired by Bash, Fish and Zsh, while preserving the existing inference engine, command implementations, tokenizer, KV cache and TempleOS-native execution.

The detailed API audit is in [TEMPLEOS_SHELL_API_AUDIT.md](TEMPLEOS_SHELL_API_AUDIT.md).

## Non-negotiable constraints

- Audit before adding files; do not duplicate existing functionality.
- Keep all model and inference code intact.
- Keep slash commands working as compatibility aliases.
- Shell history is separate from `ElijahSess.hist`.
- No global keyboard hook, TempleOS shell replacement or custom GUI framework.
- No busy-wait input polling.
- Keep shell code independent of model allocations so it can later be extracted.
- Safe-print user/model text; never interpret arbitrary content as DolDoc commands.
- Bound line length, history size, parser token count and completion candidates.
- Release all allocations and stop multiprocessing before freeing inference/model memory.
- Do not claim runtime validation without testing in TempleOS V5.03.

## M0 — API verification

- [ ] Verify `GetKey(&scan_code, ...)` exact semantics and whether it blocks or polls.
- [ ] Verify key-up/key-description behavior and arrow/Home/End/Delete/Backspace scan codes on V5.03.
- [ ] Verify how the active task receives input and how output redraw interacts with the current DolDoc document.
- [ ] Verify `CDirEntry` fields and `FilesFind` flags against V5.03 source.
- [ ] Verify `DirEntryDel(root)` ownership and behavior for empty results.
- [ ] Confirm startup failure and normal cleanup paths; add one cleanup path only if it improves existing safety.
- [ ] Record the tested TempleOS build/runtime and exact commands used.

## M1 — Minimal reusable shell core

- [ ] Add a shell state structure containing only line buffer, cursor, history metadata, prompt configuration and command registry reference.
- [ ] Add a bounded command-history ring buffer; never reuse model token history.
- [ ] Add a minimal command registry with exact-name matching and an Elijah callback/context.
- [ ] Add a slash-command compatibility adapter that routes to existing `ElijahHandleCmd()`.
- [ ] Support bare aliases for existing commands where safe: `help`, `reset`, `stats`, `bench`, `kv`, `simd`, `temperature`, `topk`, `topp`, `system`, `raw`, `exit`.
- [ ] Keep argument parsing deliberately limited; preserve the current raw slash-command parser until quoted argument handling is tested.
- [ ] Replace only the input-loop seam in `ElijahChat()`; do not change generation/model semantics.
- [ ] Use a restrained prompt, e.g. `elijah $ `, with black background and clear semantic colors.

## M2 — Interactive line editor

- [ ] Fixed-capacity line buffer initially compatible with the current 255-byte input.
- [ ] Printable insertion at cursor.
- [ ] Backspace and Delete.
- [ ] Left/Right, Home/End.
- [ ] Enter submits; Escape clears current input.
- [ ] Up/Down history navigation with preservation of the current draft.
- [ ] Correct redraw after edits, wrapping and cursor movement.
- [ ] Ignore key-description and key-up events where required by verified API semantics.
- [ ] No busy polling; use a supported blocking key-read or event wait.

## M3 — Fish/Zsh usability

- [ ] Tab completion for registered command names.
- [ ] Later filesystem completion through bounded `FilesFind` enumeration.
- [ ] Optional grey autosuggestion from prior history; Right accepts, Tab completes.
- [ ] Reverse history search only after basic history navigation is stable.

## M4 — Compatibility and extraction readiness

- [ ] Existing slash commands continue to behave identically.
- [ ] Existing model chat context and generation settings remain unchanged.
- [ ] Clean exit and startup-failure paths release all allocations.
- [ ] Shell modules compile/load independently of model code where TempleOS module semantics allow.
- [ ] Document shell public API and Elijah adapter boundary.

## Acceptance tests

1. Enter ordinary chat text and verify the same model response path is used.
2. Run every existing slash command and compare behavior to pre-shell behavior.
3. Edit a line in the middle, delete characters, move to ends and submit.
4. Navigate history without changing the model conversation history.
5. Type literal dollar signs and control-like text; confirm no DolDoc command injection.
6. Test empty line, maximum-length line, repeated Up/Down, Escape and clean exit.
7. Test startup failure at tokenizer load, checkpoint load and inference allocation.
8. Test normal shutdown after generation and after command-only use.
9. Verify no extra worker/task leaks and no unbounded history growth.

## Deferred

- Standalone TempleOS-wide shell.
- Pipelines, redirection, environment variables and process execution.
- Background jobs and asynchronous generation cancellation.
- Global key hooks or changes to TempleOS keyboard handling.
- Mouse-driven terminal UI.
- Filesystem completion before the V5.03 API audit is complete.

## Reporting

For every iteration report: files changed, existing code reused, tests actually run, runtime not available, unresolved API assumptions, and next smallest safe task. Do not mark any runtime test as passed unless it ran inside the target TempleOS environment.
