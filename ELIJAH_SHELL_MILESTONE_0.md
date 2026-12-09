# Elijah Shell — Milestone 0 Audit and TODO

Status: **AUDIT / PLANNING ONLY — no runtime source changes**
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

This is a basic line-input path, not a Fish/Zsh-quality editor. No in-repository implementation was found for:
- cursor movement within a line;
- insertion/deletion in the middle of a line;
- history traversal or reverse search;
- tab completion;
- autosuggestions;
- multiline editing;
- key-chord handling;
- terminal resize/repaint behavior.

Before replacing `GetS`, inspect its exact stock TempleOS semantics and the available keyboard/input APIs. Do not assume Unix termios, ANSI terminal behavior, POSIX process semantics, or a Linux PTY exists in TempleOS.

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

Proposed logical modules (names are provisional until the API audit is complete):

- `src/shell/SHELL.HC`: shell lifecycle and prompt loop.
- `src/shell/INPUT.HC`: key decoding, line buffer and editing.
- `src/shell/HISTORY.HC`: bounded in-memory history and optional persistence.
- `src/shell/COMPLETE.HC`: command/path completion and suggestions.
- `src/shell/COMMAND.HC`: command registry, parsing and dispatch.
- `src/shell/PROMPT.HC`: prompt formatting and current-directory display.
- `src/shell/CONFIG.HC`: aliases and user preferences.
- `src/shell/RENDER.HC`: shell output and redraw coordination.
- `src/shell/ELIJAH_CMD.HC`: adapters to existing model/session commands.

These are proposed boundaries, not permission to create files before the audit proves each module is needed. Prefer fewer modules if TempleOS/HolyC conventions make that simpler.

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

- [ ] Record the exact repository commit and TempleOS V5.03 target.
- [ ] Inspect all current UI/input/entry/command/output code and all includes reachable from `src/holyllama.HC`.
- [ ] Inspect stock TempleOS V5.03 source for keyboard input, key events, line input, screen/document output, cursor positioning, colors, file/directory operations, current-directory state, and native editor invocation.
- [ ] Identify whether stock `WinMgr`, `Doc`, `DocPut`, `DocTop`, `DocBottom`, `DocRecalc`, `DocPrint`, `DocSprite`, and related facilities are relevant; verify names and semantics rather than assuming them.
- [ ] Determine whether a native terminal-like document/window can be used directly.
- [ ] Document supported key codes and whether modifier combinations can be distinguished reliably.
- [ ] Document filesystem path conventions, directory iteration, file existence, and persistent config/history storage.
- [ ] Record API evidence with source paths and line references in `docs/TEMPLEOS_V503_API_NOTES.md` (or an equivalent existing documentation location).

### B. Trace existing application behavior

- [ ] Map startup from `#include "holyllama.HC"` through banner, model/tokenizer loading, MP initialization, prompt, and teardown.
- [ ] Map every `ElijahHandleCmd()` command, accepted syntax, state mutations, output, and failure path.
- [ ] Trace every `ElijahStream()` caller and document output ownership.
- [ ] Verify `GetS()` behavior, buffer termination, maximum input, cancellation, and whether it blocks the main loop.
- [ ] Identify all global mutable state touched by inference, workers, input, and rendering.
- [ ] Verify cleanup on every model/tokenizer/inference initialization failure path.
- [ ] Determine the smallest refactor that permits shell-only startup without loading weights.

### C. Define contracts before implementation

- [ ] Define shell state separately from `ElijahSess`; shell must exist when no model is loaded.
- [ ] Define command descriptor fields: canonical name, aliases, usage, help text, argument policy, handler, and whether model access is required.
- [ ] Define parsing/quoting/escaping rules. Avoid pretending to support full Bash syntax in the first release.
- [ ] Define command precedence for native commands, Elijah commands, aliases, and slash compatibility.
- [ ] Define input-editor buffer limits and allocation policy.
- [ ] Define history bounds, duplicate policy, persistence format, and failure behavior.
- [ ] Define completion sources and safe behavior when directory enumeration is unavailable.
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
