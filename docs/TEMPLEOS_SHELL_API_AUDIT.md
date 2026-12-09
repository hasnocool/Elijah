# TempleOS Native Shell API Audit

**Repository:** hasnocool/Elijah  
**Audited ref:** main at 8fdcf9be524ff8a5139bae72c1f1161e79f909fc  
**Audit branch:** feat/elijah-terminal-shell  
**Scope:** Elijah-first terminal shell; no TempleOS-wide shell changes.

## Executive findings

Elijah currently runs as a normal foreground HolyC routine from `src/holyllama.HC`. It loads tokenizer/model/inference state, prints a banner and status through TempleOS output, then repeatedly calls `GetS(line, 255)`. Slash commands are dispatched by `ElijahHandleCmd()`; non-command input is sent to `ElijahStream()`. Normal shutdown stops the multiprocessing worker facility and frees inference, model and tokenizer allocations.

There is no existing `src/shell/` directory or shell-specific command history/editor in the audited tree. `ElijahSess.hist[64]` is model-token repetition history and must not be reused for shell history.

This is a source/documentation audit, not a TempleOS runtime test. The repository does not include a TempleOS emulator/runtime test harness in this tree. Do not claim the new editor is validated until it is exercised in TempleOS V5.03.

## 1. Keyboard input and line editing

### Verified facts

- The current application uses `GetS(line, 255)` for the entire input line. It provides a working baseline but does not expose an Elijah-owned editing model.
- TempleOS keyboard documentation describes the editor as a `GetKey()/PutKey()` loop. `GetKey(&sc, ...)` returns a character/key value and supplies scan-code information through the second argument.
- Scan codes distinguish cursor keys from printable characters. The cursor scan codes include `SC_CURSOR_LEFT`, `SC_CURSOR_RIGHT`, `SC_CURSOR_UP`, and `SC_CURSOR_DOWN`; Delete and Backspace are distinct.
- The scan-code value carries modifier flags such as `SCF_SHIFT`, `SCF_CTRL`, and `SCF_ALT`. The low byte identifies the scan-code key; TempleOS also documents an extended byte representation.
- `DocGetKey()` is an existing DolDoc-oriented helper, but its implementation has additional document recalculation and escape-handling behavior. It should not be adopted blindly as a generic shell input primitive.

### Design decision

Implement a bounded, application-local line editor around TempleOS key input, initially with a fixed maximum line size consistent with the current 255-byte input limit. Handle printable input, Backspace, Delete, Left/Right, Home/End, Enter, Escape and history navigation. Keep editing state separate from the model session.

Before coding the key loop, verify the exact `GetKey` second-argument semantics and return behavior against the TempleOS V5.03 source/runtime. In particular, establish whether the call blocks, how it behaves under window focus and whether key-description events must be filtered. Do not poll in a tight loop or add a busy-wait. A blocking foreground key read is acceptable for the initial synchronous shell; asynchronous input is not required for the first milestone.

Do not install a global `KeyDevAdd` hook or override TempleOS editor/system keyboard handling for this application-level feature.

## 2. DolDoc output and rendering

### Verified facts

- Elijah already prints through normal HolyC string output and uses `DocPrint` in its token-printing path.
- `src/ui/BANNER.HC` uses `DocPut`, `DCNew`, `DC2Sprite`, and `DocSprite` to render its optional banner.
- DolDoc uses dollar-delimited commands; color names such as `$$GREEN$$`, `$$PURPLE$$`, `$$RED$$`, and `$$FG$$` change foreground colors. Untrusted model/user text must not be interpreted as DolDoc markup.
- DolDoc provides document prompt/cursor and clear commands; the shell should use the least invasive output path.

### Design decision

Keep the first shell visually plain: black background, bright text, a short colored prompt, subtle secondary status, and no persistent banner requirement. Use native DolDoc/text output only. Escape or safely print arbitrary input and model output so dollar signs and embedded control bytes cannot execute DolDoc commands. Do not implement a custom windowing or graphics framework.

Input editing redraw must be tested for cursor placement, line wrapping, terminal width changes and preserving scrollback. Prefer a simple redraw strategy before introducing document mutation or custom DolDoc callbacks.

## 3. Directory enumeration and path completion

### Verified facts

- TempleOS uses drive-qualified paths and forward slashes; the current directory and drive are part of the native environment.
- Native documentation describes `FilesFind(mask, flags)` returning a linked list of `CDirEntry` records. The returned list must be released with `DirEntryDel(root)`.
- `FUF_JUST_FILES`, `FUF_JUST_DIRS`, `FUF_RECURSE`, and related flags support filtering. `FileFind()` is available for a single matching path.
- `Dir` is a built-in directory listing command, not a shell completion API.

### Design decision

Do not implement filesystem completion in the first core commit. Later completion should enumerate only the current path component, filter directories/files appropriately, preserve drive/path syntax, and always release the list returned by `FilesFind`. Completion must not recurse by default and must cap candidates to a bounded amount.

Verify the exact `CDirEntry` field names and `FilesFind` flag semantics against TempleOS V5.03 headers before implementing the provider.

## 4. Application lifecycle and cleanup

### Verified facts

- `ElijahChat()` owns the session allocations and the foreground input loop.
- On the normal `/quit` path it calls `LinearStopMP()`, `ElijahFreeInfer()`, `ElijahFreeModel()`, `BpeFree()`, and frees tokenizer/model memory.
- Startup failures perform partial cleanup in the load-error branches.
- TempleOS exposes task primitives including `Spawn`, `Kill`, `TaskWait`, `DeathWait`, `Yield`, and `Exit`; these are system-level lifecycle tools, not a reason to spawn an extra shell task.
- The current shell is synchronous. Inference generation is performed in the same foreground call path as command dispatch.

### Design decision

Keep the shell in the existing foreground task for Stage 1. Introduce a single cleanup path or carefully structured cleanup helper so all normal exits release the same resources. Preserve `LinearStopMP()` ordering before model/inference memory is freed. Avoid new worker tasks, global keyboard hooks and shared mutable shell state in the first milestone.

Inference currently blocks further command entry until generation returns. A responsive asynchronous generation/cancel UI is a separate later milestone and requires explicit ownership and synchronization design.

## 5. Existing Elijah integration points

- Entry point and input loop: `src/holyllama.HC`, `ElijahChat()`.
- Existing command dispatch: `ElijahHandleCmd(ElijahSess *s, U8 *line)`.
- Existing help: `ElijahPrintHelp()`.
- Existing generation: `ElijahStream()`.
- Existing session token history: `ElijahSess.hist[64]` — model-only, not shell history.
- Existing banner: `src/ui/BANNER.HC`.

Preserve the current slash command behavior as a compatibility adapter. New command names should map to the existing implementation rather than duplicate model-setting logic.

## 6. Proposed Stage 1 module boundaries

Only add these after confirming no equivalent implementation exists:

- `src/shell/SHELL.HC`: shell lifecycle and input/dispatch loop.
- `src/shell/LINEEDIT.HC`: bounded editable line and key translation.
- `src/shell/HISTORY.HC`: bounded command history, independent from model history.
- `src/shell/PARSE.HC`: tokenization and quoted arguments; no shell expansion.
- `src/shell/COMMANDS.HC`: command registry and dispatch adapter.
- `src/shell/PROMPT.HC`: prompt rendering and safe text output.

Keep the first pass deliberately small. Tab completion and autosuggestions follow only after the editor is stable. Pipes, redirection, environment variables and process execution are not Stage 1 requirements.

## 7. Source references

- Elijah entry point and existing lifecycle: `src/holyllama.HC` at audited main.
- Elijah banner: `src/ui/BANNER.HC` at audited main.
- TempleOS keyboard devices and GetKey/PutKey model: https://tinkeros.github.io/WbTempleOS/LiveHelp/KeyDev.html
- TempleOS scan-code and character representation: https://tinkeros.github.io/WbTempleOS/Doc/CharOverview.html
- TempleOS DolDoc grammar and output commands: https://tinkeros.github.io/WbTempleOS/Doc/DolDocOverview.html
- TempleOS native directory listing and path conventions: https://templeos.info/Wb/Doc/CmdLineOverview.DD.HTML
- FilesFind examples and cleanup requirement: https://templeos.net/wp-content/uploads/2025/03/LearningTempleOSSample-1.pdf
- TempleOS task lifecycle primitives: https://tinkeros.github.io/WbTempleOS/LiveHelp/Task.html
- TempleOS DolDoc input helper source (reference only): https://git.reim.ar/Reimar/templeos-info/src/commit/6548bc18cc31c9c125e5fb63106d82045f73ceeb/public/Wb/Adam/DolDoc/DocGet.HC

## 8. Audit exit status

- [x] Existing Elijah input and command dispatch located.
- [x] Model history distinguished from shell history.
- [x] Native key input and scan-code model identified from TempleOS references.
- [x] DolDoc output model identified.
- [x] Native directory enumeration and returned-list cleanup identified.
- [x] Existing normal shutdown sequence identified.
- [ ] Exact GetKey polling/blocking semantics verified on TempleOS V5.03.
- [ ] Exact CDirEntry layout and FilesFind behavior verified against the target V5.03 source.
- [ ] Interactive line editor tested in TempleOS.
- [ ] Full normal/error shutdown tested in TempleOS.

The unchecked items are explicit runtime/source-verification gates, not silently assumed behavior.
