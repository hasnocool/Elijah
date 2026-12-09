# Elijah Shell — Milestone 0 Audit and TODO

Status: **STATIC API AUDIT COMPLETE; initial shell entry-point implementation added; V5.03 runtime validation pending**
Repository: `hasnocool/Elijah`
Baseline: `main` at `8fdcf9be524ff8a5139bae72c1f1161e79f909fc`
Scope: native TempleOS V5.03 HolyC application, shell UX, input editing, command dispatch, console/document APIs, and possible window integration.

## 1. Goal

Make an Elijah-native, keyboard-first shell the default TempleOS experience. It should feel familiar to Bash, Fish, and Zsh users while remaining idiomatic HolyC and preserving stock TempleOS functionality.

The shell must work without loading the model. AI chat is an optional command/mode layered onto the shell, not the shell's foundation.

## 2. Baseline repository inventory

The inspected default-branch tree contains:

- `src/holyllama.HC`: application entry, `ElijahSess`, token feeding, streaming, command handling, chat loop, model load and teardown.
- `src/ui/BANNER.HC` and `src/ui/BANNER.BIN`: startup document/sprite banner; not a general GUI or window manager.
- `src/core/ELIJAH.HC`: model, tokenizer, layer, activation structures and model constants.
- `src/core/BPE.HC`: BPE load/train/encode/decode/save/free.
- `src/inference/MODEL.HC`, `HOLYQUANT.HC`, `REFKV.HC`, `SAMPLE.HC`: inference allocation, execution, KV implementations and sampling.
- `src/x86/SIMD.HC`: x86 SIMD implementation.
- `train/*.HC`: native training implementation.
- `README.md`, `NATIVE.md`, `TRAINING.md`, `CHANGELOG.md`: usage, architecture and benchmark documentation.

No shell-specific source directory, general command-line editor, completion engine, persistent command history, shell configuration, terminal emulator, or custom window-manager implementation appears in the inspected repository tree. TempleOS itself supplies the underlying operating-system facilities; those APIs must be verified against the exact TempleOS V5.03 source/docs before implementation.

## 3. Existing implementation findings

### 3.1 Application and session ownership

`ElijahChat()` in `src/holyllama.HC` currently owns:
- tokenizer/model allocation and loading;
- model/checkpoint compatibility validation;
- multiprocessor initialization;
- inference activation allocation;
- initialization of `ElijahSess`;
- the interactive input loop;
- worker shutdown and model/tokenizer cleanup.

`ElijahSess` owns model/runtime references, RNG, context position, sampling settings, token history, chat-mode state, and system prompt.

**Required boundary:** do not create a second model session or duplicate model-loading/inference lifecycle for the shell. Define an application/session boundary so shell-only operation does not require model allocation.

### 3.2 Current input

The current prompt is printed with `"User> "`, and input is read with `GetS(line, 255)` into a fixed 256-byte buffer.

Elijah itself does not implement a separate line editor, but the stock V5.03 input path is richer than this call site first suggests. The kernel disassembly confirms the default `GetS(..., allow_ext=TRUE)` path calls `GetStr`, which dispatches through `fp_getstr2`; the normal DolDoc terminal installs `DocGetStr2`. The native document key handler already supports cursor movement, insertion/deletion, Home/End and other editing operations. Elijah therefore already benefits from the stock editor when run in the normal terminal.

No Elijah-specific command history, reverse search, shell completion, autosuggestions, or alias/config system exists yet. Keep `GetS`; do not create a parallel input loop. The remaining input work is to test the native path in the actual target and then add only the missing shell-specific features through safe document-local extension points. Do not assume Unix termios, ANSI terminal behavior, POSIX process semantics, or a Linux PTY exists in TempleOS.

### 3.3 Existing command dispatch

`ElijahHandleCmd()` recognizes slash-prefixed commands and returns `TRUE` when handled. Existing commands include help, reset, raw/chat mode, system prompt, stats, KV selection, SIMD selection, sampling settings, benchmark, and oracle reply.

The main loop treats a slash-prefixed line as an Elijah command; otherwise it sends the line to the model.

**Required boundary:** preserve every current command and its behavior. Introduce a common command registry/dispatcher only after documenting command grammar and collision rules. Keep slash aliases working during migration.

### 3.4 Output and document UI

`ElijahPrintChar()`, `ElijahPrintToken()`, and `ElijahStream()` handle generated text output. `ElijahBanner()` uses `DocPut`, `DocSprite()`, and drawing-context helpers to render a banner into the current document.

This establishes that the project uses native TempleOS output/document facilities, but does not establish that the application owns a separate terminal window or window manager.

**Required boundary:** retain the existing streaming path and benchmark quiet/output behavior. A shell renderer must not corrupt or interleave generated output.

### 3.5 Inference and worker lifecycle

Inference state and KV allocations are managed by `ElijahAllocInfer()` / `ElijahFreeInfer()`; model resources by `ElijahLoad()` / `ElijahFreeModel()`; multiprocessor work is initialized/stopped in the application lifecycle.

**Required boundary:** shell input, completion and rendering must not mutate inference buffers or session state from unsafe concurrent paths. Establish a single owner for terminal rendering/input state. If background inference is introduced, define message passing and cancellation before implementing it.

## 4. Architecture decision

Build an **Elijah Shell application layer**, not a replacement operating system shell or window manager.

Proposed logical modules (names are provisional; create only where a concrete need exists):

- `src/shell/SHELL.HC`: shell lifecycle and prompt loop, using existing `GetS()` and native document output.
- `src/shell/COMMAND.HC`: command parsing and dispatch; prefer a small table/dispatcher that adapts existing functionality.
- `src/shell/HISTORY.HC`: bounded command history, only if native document navigation is insufficient; optional persistence is deferred.
- `src/shell/COMPLETE.HC`: command/path completion, potentially using `CDoc.user_put_key` as a document-local extension point.
- `src/shell/CONFIG.HC`: aliases and user preferences, after persistence semantics are tested.
- `src/shell/ELIJAH_CMD.HC`: adapters to existing model/session commands.

Do **not** create a custom `INPUT.HC` line editor or `RENDER.HC` terminal renderer by default. The V5.03 `GetS()` path already reaches `GetStr()` and the active `fp_getstr2` callback; normal DolDoc installs `DocGetStr2`. Use `DocPrint`/the stock document output path. A separate prompt module is unnecessary until the prompt becomes complex. The native callback findings and caveats are in `docs/TEMPLEOS_V503_API_NOTES.md`.

### Operating modes

1. **Shell:** usable without loading model weights.
2. **Chat:** enter Elijah conversation using the existing inference runtime.
3. **Split/secondary view:** only if stock TempleOS document/window APIs support it cleanly without building a custom window manager.

The default experience should be a clean prompt, not a desktop full of widgets.

### Command compatibility

Keep existing slash commands. Add familiar commands incrementally:
`help`, `ls`, `cd`, `pwd`, `cat`, `edit`, `clear`, `history`, `alias`, `status`, `config`, `elijah`, `exit`.

Do not reimplement filesystem/editor commands if native TempleOS functions already provide the required behavior. Determine exact command/function semantics and error handling in Milestone 0.

## 5. Milestone 0 — implementation-ready TODO

### A. Establish source and API evidence

- [x] Record the exact Elijah repository commit and TempleOS V5.03 target; pin the upstream TempleOS source revision in `docs/TEMPLEOS_V503_API_NOTES.md`.
- [x] Trace the direct include graph from `src/holyllama.HC` through core, math/SIMD, tokenizer, inference and banner modules. Remaining work: audit every relevant function path and build/install include resolution.
- [x] Inspect the stock V5.03 keyboard, DolDoc input/editor, document callback, window-manager, and initial filesystem APIs. See `docs/TEMPLEOS_V503_API_NOTES.md`; GetS internals and several filesystem details remain open.
- [x] Verify the relevant stock document and window-manager facilities. Use the normal DolDoc terminal and stock WinMgr; no custom window manager is justified.
- [ ] Determine whether a native terminal-like document/window can be used directly.
- [x] Verify character/scan-code separation, modifier flags, and extended cursor/navigation scan codes in the stock keyboard source.
- [ ] Document remaining filesystem contracts (path normalization, `CDirEntry` ownership, `Cd` failure behavior, read/write, persistence); initial `DirCur`/`FilesFind` evidence is recorded.
- [ ] Record API evidence with source paths and line references in `docs/TEMPLEOS_V503_API_NOTES.md` (or an equivalent existing documentation location).

### B. Trace existing application behavior

- [x] Map the normal startup path from `#include "holyllama.HC"` through banner, tokenizer/model loading, MP initialization, prompt, and normal teardown. Exception/partial-allocation cleanup remains open.
- [x] Map every existing `ElijahHandleCmd()` command, aliases, syntax, state mutations and outer-loop `/quit` behavior. Remaining failure-path review is tied to initialization/cleanup analysis.
- [x] Trace `ElijahStream()` callers (`/bench`, `/god`, and the main chat loop) and document synchronous output/session ownership.
- [ ] Verify `GetS()` behavior, buffer termination, maximum input, cancellation, and whether it blocks the main loop.
- [ ] Identify all global mutable state touched by inference, workers, input, and rendering.
- [ ] Verify cleanup on every model/tokenizer/inference initialization failure path.
- [ ] Determine the smallest refactor that permits shell-only startup without loading weights.

### C. Define contracts before implementation

- [ ] Define shell state separately from `ElijahSess`; shell must exist when no model is loaded.
- [ ] Define command descriptor fields: canonical name, aliases, usage, help text, argument policy, handler, and whether model access is required.
- [ ] Define parsing/quoting/escaping rules. Avoid pretending to support full Bash syntax in the first release.
- [ ] Define command precedence for native commands, Elijah commands, aliases, and slash compatibility.
- [ ] Reassess editor contract: reuse native DolDoc editing; do not define a parallel line editor unless testing reveals a concrete gap.
- [ ] Define history bounds, duplicate policy, persistence format, and failure behavior.
- [ ] Define completion integration through a verified DolDoc extension point; avoid a competing key hook until its lifecycle and priority are proven.
- [ ] Define output ownership and a safe cancellation/interrupt contract.
- [ ] Define prompt format and configurable prompt tokens.
- [ ] Define shell-only, chat, and exit lifecycle transitions.

### D. Performance and safety constraints

- [ ] Keep the common prompt/edit path allocation-free after initialization where practical.
- [ ] Use bounded buffers and validate all lengths before copying/appending.
- [ ] Avoid scanning the full filesystem on every keypress; cache completion candidates and invalidate on directory changes.
- [ ] Bound history memory and avoid unbounded token/output buffers.
- [ ] Do not busy-wait for keyboard input or add polling loops without confirming TempleOS scheduling semantics.
- [ ] Do not introduce worker threads merely for shell input.
- [ ] Keep inference worker ownership and existing MP synchronization unchanged.
- [ ] Ensure Ctrl+C/interrupt behavior cannot leave worker state, model allocations, or terminal rendering corrupted.
- [ ] Make persistence optional and tolerate read-only/full-disk/error conditions.

### E. Verification plan

- [ ] Create a command compatibility table covering every existing slash command.
- [ ] Specify manual TempleOS tests for input editing, history, completion, command parsing, path handling, redraw, and cancellation.
- [ ] Specify shell-only startup test with model files absent.
- [ ] Specify chat entry/exit test proving context remains intact when intended.
- [ ] Specify inference-output test proving no prompt/response interleaving.
- [ ] Specify memory-bound tests for maximum input, history capacity, and completion candidates.
- [ ] Record which tests require real TempleOS V5.03/QEMU and which can be static/source checks.
- [ ] Do not claim tests passed until actually run in the target environment.

## 6. Acceptance criteria for Milestone 0

Milestone 0 is complete only when:

1. Every in-repository UI, input, command and output path relevant to the shell has been traced.
2. TempleOS V5.03 API choices are backed by source/documentation evidence.
3. It is clear whether native document/window facilities are sufficient; no custom window manager is assumed.
4. Existing Elijah commands and session lifecycle are documented.
5. Shell-only startup and model-loaded chat lifecycle are specified.
6. Command, input, history, completion, rendering and concurrency contracts are written down.
7. The implementation sequence and target-environment verification plan are reviewed.
8. No duplicate shell/editor/filesystem/window functionality has been implemented during the audit.

## 7. Deferred scope

Do not implement these in Milestone 0:

- Full Bash/Zsh language compatibility, pipelines, job control, Unix process semantics or POSIX PTYs.
- A custom TempleOS window manager or desktop environment.
- A graphical settings application.
- Plugin/package manager.
- Network shell or remote execution.
- AI-generated command execution without explicit user confirmation.

## 8. Proposed implementation order after Milestone 0

1. Shell-only lifecycle and minimal prompt.
2. Command registry with existing slash-command adapters.
3. Native key input and line editor.
4. Bounded history and Tab completion.
5. Prompt customization, aliases and config persistence.
6. Elijah chat command/mode integration.
7. Optional native document/window presentation if justified by the API audit.

**Current status:** no source code changed by this specification. All target-OS API assumptions remain verification tasks until checked against TempleOS V5.03.


## 9. Native API audit update — 2026-12-09

A source-backed partial audit of the official TempleOS V5.03 final snapshot is recorded in `docs/TEMPLEOS_V503_API_NOTES.md` (upstream revision `c26482bb6ad3f80106d28504ec5db3c6a360732c`).

Key architectural correction: stock TempleOS already provides a native interactive DolDoc editor. `DocPutKey` handles cursor movement, Home/End, deletion and other editing; `KDDocPutKey` routes keys into the active document; `MakeDoc.HC` registers the standard key/string handlers and installs `DocGetStr2` as the string-input callback. Consequently, a custom `src/shell/INPUT.HC` line editor is not justified at this stage. The shell should use the normal TempleOS terminal and build completion/suggestions around the native editor only after verifying a safe extension point.

The stock keyboard layer exposes character and scan-code data separately, including modifier and navigation-key state. The native window manager remains responsible for refresh and scheduling. Filesystem evidence confirms `DirCur` and `FilesFind` are available; path normalization, entry ownership and persistence contracts still need inspection.

**Milestone 0 remains in progress.** The exact kernel implementation of `GetS` was not located in the audited user-mode sources; only its external declaration was verified. Do not assume its return, truncation, cancellation or buffer-termination semantics. QEMU/TempleOS interactive tests have not been run. No runtime source files have been changed.

### Additional source trace update

The API notes now include the Elijah include graph and session lifecycle trace. In particular, `ElijahChat()` currently owns a stack-local `ElijahSess` and contains the interactive loop; the top-level `#ifndef ELIJAH_NO_AUTORUN` invokes it on include. Making Shell the default therefore requires a later entry-point change and explicit session lifecycle design. The existing `ElijahStream()` and command handlers should remain the inference/session implementation rather than being duplicated.

The include graph also shows `MATH.HC` owns the linear MP worker functions and includes `SIMD.HC`, while `MODEL.HC` includes the quantized KV, reference KV and sampling implementations. The repository stores SIMD under `src/x86`; verify the deployment include layout before moving or rewriting paths.

Milestone 0 is still not complete: exact `GetS` kernel semantics, filesystem ownership/path contracts, failed MP/inference initialization cleanup, target terminal launch behavior, and actual QEMU/TempleOS input tests remain open.

Filesystem audit update: stock `FilesFind` returns an allocated directory-entry list/tree with documented `DirEntryDel`/`DirTreeDel` cleanup; `DirContextNew/Del` save and restore the prior path context; `Cd` returns a Boolean but should not be treated as an atomic transaction; `FileRead` returns an allocated whole-file buffer and `FileWrite` resolves/creates parent context. Full evidence and ownership notes are in `docs/TEMPLEOS_V503_API_NOTES.md`.


The existing command compatibility contract is now documented in `docs/TEMPLEOS_V503_API_NOTES.md`, including the `/fast` KV aliases, numeric clamps, temporary inference contexts for `/bench` and `/god`, outer-loop-only `/quit`, and the current behavior where unknown slash-prefixed input falls through as a model prompt. The new shell dispatcher must preserve that legacy behavior or make a deliberate, documented compatibility change.

### Input/lifecycle audit update

The V5.03 input path is now traced through `Kernel/KMain.HC`, `Kernel/KDbg.HC`, `Kernel/KernelC.HH`, `Adam/DolDoc/MakeDoc.HC`, and `Adam/DolDoc/DocGet.HC`. Normal TempleOS startup replaces the kernel fallback callback with `DocGetStr2`; direct Elijah `GetS()` therefore bypasses the native document editor. The intended integration point is `GetStr()`, but prompt rendering and ownership must be runtime-verified before code changes. Exact `GetS` implementation is compiled into the kernel and is not present in the public HolyC source tree.

The lifecycle audit identified resource-stage assumptions in `ElijahAllocInfer`, `ElijahLoad`, `LinearInitMP`, `ElijahBench`, `/god`, and the local `ElijahSess` ownership. These are recorded in `docs/TEMPLEOS_V503_API_NOTES.md`. A staged resource-state/rollback design is now required before extracting reusable chat/session lifecycle.



### Allocator exception audit update

TempleOS V5.03 `MAlloc` throws `OutMem` rather than returning NULL, and `CAlloc` relies on this behavior. Elijah's gap is missing exception-safe cleanup after partial allocations and partial MP worker creation, not missing NULL checks. The source evidence and consequences are documented in `docs/TEMPLEOS_V503_API_NOTES.md`.

### GetS disassembly correction — 2026-12-09

The exact V5.03 kernel image has now been disassembled for `GetS` and `GetStr`. The prior statement that Elijah's direct `GetS` call bypasses DolDoc was incorrect: its default `allow_ext=TRUE` calls `GetStr(NULL,NULL,0)`, which dispatches through `fp_getstr2`. Normal DolDoc installs `DocGetStr2`, so the existing call already uses the stock editor. Preserve `GetS`; no custom input loop is needed. See the corrected call-path and buffer-capacity details in `docs/TEMPLEOS_V503_API_NOTES.md`.


### DolDoc completion extension audit

Found a stock per-document extension point: `CDoc.user_put_key` / `user_put_s`. `DocPutKey` invokes the document callback before native editing and allows it to consume a key; `DocPutS` provides the analogous string callback. A stock Psalmody app demonstrates this mechanism. This is a better candidate for Tab/history integration than a global `KeyDevAdd` hook, but must be tested for callback composition, insertion recursion, and restoration before implementation. See section 11 of `docs/TEMPLEOS_V503_API_NOTES.md`.

### Architecture correction from native input audit

The provisional module list has been reduced. Native `GetS` already routes to `GetStr` and the active input callback; a normal TempleOS terminal therefore uses the DolDoc editor. Native document output is also already available. Do not create a parallel input or terminal-rendering subsystem. Completion/history should be added through a narrowly scoped per-document callback only after target-runtime tests prove it can be composed and restored safely.

## 10. First runtime change — shell/application separation

The first runtime slice has now been added on this branch:

- Added `src/shell/SHELL.HC` with a small model-independent shell loop.
- `src/holyllama.HC` includes the shell only after the existing `ElijahChat()` function is defined, then starts `ElijahShell` by default.
- The shell uses the existing `GetS(line,sizeof(line))` path. It does not implement a second line editor or keyboard hook. Its initial native commands are `help`, `pwd`, `cd [path]`, `ls [mask]`, `elijah`/`chat`, and `exit`/`quit`; `pwd` frees the allocated `DirCur` result, `ls` delegates to `Dir`, and failed `cd` attempts restore the previous directory where available.
- Model weights are not loaded at shell startup. Typing `elijah` or `chat` calls the existing `ElijahChat()` with the same inference defaults; `/quit` completes its existing cleanup and returns to the shell.
- `help`, `exit`, and `quit` are shell commands. Existing slash commands remain in chat mode and their dispatcher has not been changed.
- The README's guest image copy command now includes `src/shell/*` so the new include is present at the root of the guest volume.

**Current shell scope:** this is the lifecycle foundation only. Filesystem commands, aliases, persistent history, completion, and prompt customization are not implemented yet. The existing `ElijahSess` remains stack-local to `ElijahChat()`; context is retained across turns within one chat invocation but not after `/quit` and a later re-entry. No inference implementation or model format was changed.

**Verification status:** GitHub source changes were reviewed after commit, but no TempleOS compiler, QEMU guest, or V5.03 runtime was available in this execution environment. Do not treat this patch as runtime-tested. The next validation must use the documented QEMU packaging steps and verify shell startup without model files, `elijah` lazy loading, native input behavior, chat return, and existing command compatibility. The initialization/MP exception-safe cleanup gaps documented in the API notes remain a separate hardening task before relying on recovery from `OutMem` during chat startup.

### Status correction

The audit is no longer planning-only: the first minimal runtime entry-point separation has been implemented in `src/shell/SHELL.HC` and `src/holyllama.HC`. The API audit itself is source/disassembly-backed, but target runtime validation remains pending. The implementation status and test limitations are recorded in section 10 below.
