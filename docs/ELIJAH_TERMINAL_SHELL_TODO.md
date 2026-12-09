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

- [x] Verify one-argument `GetKey(&scan_code)` foreground wait usage from V5.03 `InGetKey` and native editor examples. Optional argument meanings remain unused because the builtin signature is not exposed in ordinary source.
- [x] Verify key-up/key-description flags and cursor/Home/End/Delete/Backspace scan codes against V5.03 source.
- [x] Verify the foreground task input pattern and DolDoc key-description filtering.
- [x] Verify `FilesFind` flags and directory-entry fields against V5.03 source.
- [x] Verify ownership: `DirEntryDel` frees one node; `DirTreeDel` frees the full returned list/tree.
- [ ] Confirm startup failure and normal cleanup paths; add one cleanup path only if it improves existing safety.
- [ ] Record the tested TempleOS build/runtime and exact commands used.

## M1 — Minimal reusable shell core

- [x] Add a bounded shell state structure and fixed-size command-history storage, independent of model state.
- [x] Add a bounded 32-entry command-history ring buffer; never reuse model token history.
- [ ] Add a minimal command registry with exact-name matching and an Elijah callback/context.
- [x] Add a slash-command compatibility adapter that routes to existing `ElijahHandleCmd()`.
- [x] Support bare aliases for existing commands where safe: `help`, `reset`, `stats`, `bench`, `kv`, `simd`, `temperature`, `topk`, `topp`, `system`, `raw`, `exit`.
- [ ] Keep argument parsing deliberately limited; preserve the current raw slash-command parser until quoted argument handling is tested.
- [x] Replace the `GetS` input seam with the Elijah-local native line editor; retain existing command and inference dispatch.
- [x] Use a restrained `elijah $ ` prompt with a green prompt, bright input and subdued grey autosuggestion.

## M2 — Interactive line editor

- [x] Fixed-capacity line buffer compatible with the current 255-byte input.
- [x] Printable insertion at cursor.
- [x] Backspace and Delete.
- [x] Left/Right, Home/End.
- [x] Enter submits; Escape cancels current input.
- [x] Up/Down history navigation with preservation of the current draft.
- [x] Horizontal viewport redraw keeps long lines on one row.
- [x] Ignore key-description and key-up events.
- [x] No busy polling; use the one-argument foreground GetKey read.

## M3 — Fish/Zsh usability

- [x] Tab completion for registered command names; ambiguous prefixes extend to their longest common prefix.
- [ ] Later filesystem completion through bounded `FilesFind` enumeration and `DirTreeDel` cleanup.
- [x] Grey autosuggestion from prior history; Right accepts, Tab completes.
- [ ] Reverse history search only after basic history navigation is stable.

- [x] Add `shelltest` self-test command for deterministic history, alias, completion and suggestion checks. Run it inside TempleOS before treating those tests as passed.

## M4 — Compatibility and extraction readiness

- [ ] Existing slash commands continue to behave identically.
- [ ] Existing model chat context and generation settings remain unchanged.
- [ ] Clean exit and startup-failure paths release all allocations.
- [ ] Shell modules compile/load independently of model code where TempleOS module semantics allow.
- [ ] Document shell public API and Elijah adapter boundary.

## Acceptance tests

1. Run `shelltest` inside TempleOS and verify deterministic shell-core checks pass.
2. Enter ordinary chat text and verify the same model response path is used.
3. Run every existing slash command and compare behavior to pre-shell behavior.
4. Edit a line in the middle, delete characters, move to ends and submit.
5. Navigate history without changing the model conversation history.
6. Type literal dollar signs and control-like text; confirm no DolDoc command injection.
7. Test empty line, maximum-length line, repeated Up/Down, Escape and clean exit.
8. Test startup failure at tokenizer load, checkpoint load and inference allocation.
9. Test normal shutdown after generation and after command-only use.
10. Verify no extra worker/task leaks and no unbounded history growth.

## Deferred

- Standalone TempleOS-wide shell.
- Pipelines, redirection, environment variables and process execution.
- Background jobs and asynchronous generation cancellation.
- Global key hooks or changes to TempleOS keyboard handling.
- Mouse-driven terminal UI.
- Filesystem completion before the V5.03 API audit is complete.

## Reporting

For every iteration report: files changed, existing code reused, tests actually run, runtime not available, unresolved API assumptions, and next smallest safe task. Do not mark any runtime test as passed unless it ran inside the target TempleOS environment.
