# TempleOS V5.03 Native API Audit Notes

Status: partial source audit; findings below are grounded in the official public TempleOS V5.03 final snapshot.
TempleOS repository: https://github.com/cia-foundation/TempleOS
Audited source revision: `c26482bb6ad3f80106d28504ec5db3c6a360732c`
Elijah repository baseline: `8fdcf9be524ff8a5139bae72c1f1161e79f909fc`

## 1. Input and editing: reuse DolDoc

### Keyboard events

- `GetKey(&sc, ...)` is used by native input helpers in `Adam/InFile.HC`; callers receive a character and scan-code state separately.
- `Kernel/SerialDev/Keyboard.HC` defines normal, shifted and control character maps, translates extended scan codes, and tracks Shift/Ctrl/Alt state. Cursor, Home, End, Insert and Delete scan codes are represented.
- `Kernel/KeyDev.HC` implements the keyboard output-handler chain. Handlers are priority ordered; the standard document handler is registered at `0x80000000`. The source explicitly documents that per-key delivery is slower and that a bulk string path (`PutS`) exists.
- `Doc/KeyDev.DD` documents the handler chain and user key-hook model. Do not assume every conventional terminal shortcut is free: TempleOS already assigns many combinations.

### Native line editing

- `Adam/DolDoc/DocPutKey.HC` implements `DocPutKey(CDoc *doc, I64 ch, I64 sc)`.
- Its source contains explicit handling for Home, End, left/right cursor movement, Delete, Backspace and modifier-sensitive editing behavior.
- `KDDocPutKey()` forwards keyboard input to `DocPutKey(DocPut, ch, scan_code)`.
- `Adam/DolDoc/MakeDoc.HC` includes `DocPutKey`, `DocPutS`, `DocGet`, and `DocTerm`; it registers `KDDocPutKey/KDDocPutS` with `KeyDevAdd(..., 0x80000000, TRUE)`, assigns `fp_getstr2=&DocGetStr2`, and assigns `fp_doc_put=&DocPut`.
- `Adam/DolDoc/DocGet.HC` implements `DocGetKey()` using `GetKey()` and `DocRecalc()`; `DocGetStr2()` reads the current document line(s) and returns a string.

**Decision:** do not implement a parallel line editor or cursor renderer in the first shell milestone. The default shell should run in a normal TempleOS user terminal and reuse its native DolDoc editing behavior. Add completion/suggestion behavior only through a verified extension point that does not break existing document editing or key bindings.

### GetS boundary

- `Kernel/KExts.HC` declares `GetS(U8 *buf, I64 size, Bool allow_ext=TRUE)` as an external kernel function.
- The public HolyC source tree exposes the declaration but the implementation is not located in the audited user-mode source files.
- Elijah currently calls `GetS(line, 255)` with a 256-byte buffer. The current code therefore relies on the kernel implementation and its default `allow_ext=TRUE`.

**Open item:** trace the exact kernel implementation/behavior of `GetS` from the matching V5.03 kernel source or runtime symbol, including return value, truncation, terminator guarantees, cancellation and extended input behavior. Do not claim these semantics are verified yet.

## 2. Document and window ownership

- `Adam/DolDoc/MakeDoc.HC` wires the document input/output callbacks and the standard keyboard handler.
- `DocPut` is the active output document callback exposed through `fp_doc_put`; `DocBottom()` is a native document cursor/navigation operation.
- `Adam/WinMgr.HC` implements the stock window-manager refresh/message loop. It uses scheduler-friendly operations such as `Yield` and `Sleep`; it is not an API to be replaced by a shell-owned polling loop.
- The shell should remain inside a normal TempleOS terminal/document task. Do not create a custom window manager or a custom framebuffer terminal for the initial implementation.
- A separate/split shell view is not justified yet. It would add lifecycle and focus complexity without evidence that the normal terminal is insufficient.

**Decision:** use the stock terminal/document and window manager. Keep shell state scoped to the shell task; use normal TempleOS task/window facilities only where a separate task is actually needed.

## 3. Filesystem and current directory

- `DirCur(task=NULL, mem_task=NULL)` returns an allocated copy of the current directory with drive letter (source: `Kernel/BlkDev/DskStrA.HC`).
- `Cd(...)` is used throughout stock sources to change directory.
- `FilesFind(mask, flags)` returns a directory-entry tree; `Kernel/BlkDev/DskFind.HC` normalizes a directory context and delegates to the active filesystem implementation.
- `Doc/FileUtils.DD` documents wildcard masks, including `*`, `?`, semicolon-separated masks, and the home-directory marker.

**Verified ownership and behavior:**

- `FilesFind()` returns a heap-allocated directory-entry tree. Its source comment explicitly requires freeing through `DirEntryDel`, `DirEntryDel2`, `DirTreeDel` or `DirTreeDel2`, depending on the result shape. `Dir()` demonstrates walking a flat list and calling `DirEntryDel` on each entry.
- `DirContextNew()` saves the current drive and directory, normalizes the supplied mask, and may temporarily change the task's current directory. `DirContextDel()` restores the prior drive/directory by default and frees its saved strings/context.
- `Cd()` returns a Boolean and handles drive prefixes, root, `.`, `..` and home-directory paths. Its failure behavior is not a transaction guarantee: it can process path components before returning false. Use `DirContextNew/Del` when temporary path context must be restored.
- `FileRead()` returns a heap-allocated whole-file buffer, writes a trailing NUL in its resident-cache branch, optionally returns the byte size and attributes, and supports compressed files. Caller must free the returned buffer. The source implementation may search parent directories, so do not assume it is a strict current-directory-only read.
- `FileWrite()` accepts filename, buffer, size, date and attributes, and uses `DirContextNew(..., make_dirs=TRUE)` to resolve/create the parent context.

**Decision:** shell `pwd`, `cd`, `ls`, `cat`, and completion must wrap these native facilities rather than invent a filesystem abstraction. Completion should enumerate only on demand and cache candidates for the current directory; never call recursive `FilesFind` on every keypress. Ensure every `FilesFind` result is released with the matching directory-entry/tree deletion function and every `FileRead` buffer is freed.

**Open item:** test these contracts on the target runtime and verify the exact path behavior of `FileNameAbs`, drive selection and persistence locations before implementing config/history writes.

## 4. Consequences for Elijah architecture

The previous proposed `INPUT.HC` editor module is not currently justified. Keep the shell architecture smaller:

- shell lifecycle/state independent of `ElijahSess`;
- a small command dispatcher/adapters for existing Elijah slash commands;
- prompt/status rendering using native document output;
- optional bounded history and completion, implemented only after confirming how they integrate with the active DolDoc input flow;
- an explicit chat entry/return path that owns the existing model runtime.

Do not replace the stock DolDoc key handler. Do not attach a competing high-priority `KeyDevAdd` hook until its priority, teardown, task scope and interaction with `KDDocPutKey` are proven.

## 5. Source evidence index

All links below are pinned to the audited V5.03 snapshot:

- [Keyboard translation and scan-code maps](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/SerialDev/Keyboard.HC)
- [Keyboard handler chain and priorities](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KeyDev.HC)
- [Native DolDoc key editing](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/DocPutKey.HC)
- [DolDoc key/string input](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/DocGet.HC)
- [DolDoc registration and callback wiring](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/MakeDoc.HC)
- [Window manager](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/WinMgr.HC)
- [Current directory and path context](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskStrA.HC)
- [File discovery](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskFind.HC)
- [GetS external declaration](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KExts.HC)
- [File utility wildcard semantics](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Doc/FileUtils.DD)

## 6. Remaining Milestone 0 work

- [ ] Trace the matching kernel implementation of `GetS` and document its complete contract.
- [ ] Inspect `DirContextNew`, `Cd`, `CDirEntry` lifetime, file read/write and path normalization.
- [ ] Finish tracing all Elijah includes and the full startup/teardown failure matrix.
- [ ] Verify which stock terminal task is the Elijah entry point and how it is launched on the target image.
- [ ] Test the native DolDoc editor and key bindings in TempleOS V5.03/QEMU.
- [ ] Define the least invasive way to add Tab completion without overriding native editor behavior.
- [ ] Decide whether bounded persistent history can be added safely without replacing native editing.
- [ ] Update the implementation architecture to remove the unnecessary custom line-editor proposal.

## 7. Elijah source dependency and lifecycle trace

Audited Elijah source revision: `main` at `8fdcf9be524ff8a5139bae72c1f1161e79f909fc`.

### Include graph

`src/holyllama.HC` includes, in order:

1. `ELIJAH.HC` — model/tokenizer/runtime structures and constants.
2. `MATH.HC` — numerical helpers and the linear backend/MP worker implementation; it includes `SIMD.HC`.
3. `BPE.HC` — tokenizer lifecycle, encode/decode and persistence.
4. `MODEL.HC` — model/inference allocation, execution and teardown; it includes `HOLYQUANT.HC`, `REFKV.HC` and `SAMPLE.HC`.
5. `BANNER.HC` — startup banner only.

The repository paths place SIMD at `src/x86/SIMD.HC`; the build/copy layout that makes `#include "SIMD.HC"` resolve must be verified against the actual TempleOS install workflow before changing include paths.

### Existing runtime ownership

- `ElijahChat()` is the current top-level owner. It creates local `BpeTok`, `ElijahModel`, `ElijahSess`, and a 256-byte input buffer.
- It calls `ElijahBanner()`, loads the tokenizer and checkpoint, checks vocab compatibility, starts MP workers with `LinearInitMP`, allocates the inference activation/KV state, initializes sampling/chat settings, and enters the input/generation loop.
- On normal `/quit`, it calls `LinearStopMP()`, `ElijahFreeInfer()`, `ElijahFreeModel()`, `BpeFree()`, and frees tokenizer/model allocations.
- Tokenizer-load, model-load and vocab-mismatch failures have explicit cleanup paths. The audit has not yet verified exception/partial-allocation cleanup if inference allocation or MP startup fails.
- `ElijahStream()` is synchronous from the chat loop's perspective and writes through `ElijahPrintToken()` unless `quiet` is enabled. It updates the same `ElijahSess` context/KV state used by subsequent turns.
- `ElijahHandleCmd()` mutates this session for `/reset`, `/raw`, `/sys`, sampling settings and KV backend changes; `/bench` and `/god` allocate temporary inference contexts.
- The current `#ifndef ELIJAH_NO_AUTORUN` block invokes `ElijahChat(...)` immediately when this file is included unless the build defines the guard.

### Architectural consequence

To make the shell the default without changing inference semantics, later implementation must remove the unconditional chat autorun and give the shell its own entry point. The current `ElijahSess` is a local variable inside `ElijahChat()`; a shell command that needs to enter chat and return while retaining context will require an explicit session lifecycle (initialize, run one or more turns, shutdown) rather than nesting the existing infinite chat loop unchanged.

Do not perform that lifecycle refactor during the native API audit. First specify cleanup behavior for failed MP/inference initialization and decide whether chat state persists when the user returns to shell. The simplest safe first version may make `elijah` enter a chat submode and return to shell only after orderly chat shutdown; preserving the context across mode switches requires a longer-lived session object.


### Filesystem source evidence

- [Directory context save/restore and mask normalization](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskDirContext.HC)
- [Cd path handling and stock Dir listing cleanup](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskDirB.HC)
- [FileRead/FileWrite allocation and path handling](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskFile.HC)
- [FilesFind result ownership and FileFind behavior](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskFind.HC)
- [Absolute path construction](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/BlkDev/DskStrA.HC)

## 8. Existing Elijah command compatibility trace

The dispatcher in `src/holyllama.HC` is string-based and operates on the live `ElijahSess`. Preserve these behaviors when adapting commands into a shell registry:

| Input | Existing behavior |
|---|---|
| `/help` | Prints command help. |
| `/reset` | Resets KV/context position and token-history count. |
| `/raw` | Toggles chat/raw mode and resets context/history. |
| `/sys <text>` | Replaces the system prompt and resets context/history. |
| `/stats` | Prints cumulative token throughput and context/worker telemetry. |
| `/kv`, `/kv q8`, `/kv f64` | Reports or switches KV backend; switching allocates a new inference state and clears context/history. Q8 requires SSE2. |
| `/fast`, `/fast on`, `/fast off` | Compatibility aliases for the KV selection path. |
| `/simd`, `/simd auto`, `/simd scalar`, `/simd sse2`, `/simd avx2`, `/simd avx512` | Reports or selects SIMD backend, rejecting unavailable levels. |
| `/temp <number>` | Clamps temperature to 0–5. |
| `/topk <integer>` | Clamps Top-K to 1–vocabulary size. |
| `/topp <number>` | Clamps Top-P to 0.05–1.0. |
| `/rep <number>` | Clamps repetition penalty to 1.0–2.5. |
| `/len <integer>` | Clamps generation length to 1–sequence length. |
| `/bench [quiet|long|longquiet]` | Creates a temporary session/inference allocation for benchmarking; does not intentionally replace the live context. |
| `/god` | Creates a temporary inference context for an oracle response; adds generated token/time totals to the live session telemetry. |
| `/quit` | Not handled by `ElijahHandleCmd`; the outer `ElijahChat` loop checks it and then shuts down MP/inference/model/tokenizer resources. |

Important compatibility behavior: a line beginning with `/` is passed to `ElijahHandleCmd`; if it returns FALSE, the line is treated as a normal model prompt. A future shell must not accidentally reinterpret an unknown legacy slash command as a destructive shell command. Preserve the legacy fallback or explicitly announce a compatibility change.

The `/bench` path copies the session struct but allocates separate inference state; `/god` similarly allocates a temporary context. `/kv` replacement frees the previous inference state only after allocating the new one. Keep these ownership/order properties unless a separately reviewed change proves a safer alternative.


## 9. Input call-path verification: `GetS` already reaches DolDoc

**Correction to the initial audit:** direct `GetS()` does not necessarily bypass the DolDoc editor. The default third argument is `allow_ext=TRUE`, and the actual V5.03 kernel implementation confirms that this path calls `GetStr(NULL,NULL,0)`.

The official V5.03 kernel image `0000Boot/0000Kernel.BIN.C` was fetched at the pinned source revision and the `GetS` and `GetStr` machine-code bodies were disassembled. This is stronger evidence than the declaration alone.

### Verified `GetS` behavior

- Public signature: `GetS(U8 *buf,I64 size,Bool allow_ext=TRUE)`.
- If the destination pointer is NULL or `size == 0`, the function returns 0 without reading input.
- With the default `allow_ext=TRUE`, it calls `GetStr(NULL,NULL,0)`.
- It obtains the returned string length, copies the complete string when it fits, or copies at most `size-1` bytes when it does not fit.
- It writes a terminating NUL at the end of the copied string (including explicitly at `buf[size-1]` on the truncation path).
- It returns the length of the string actually stored in `buf`.
- With `allow_ext=FALSE`, it takes a separate lower-level character-input path with explicit Enter and Backspace handling; this is not the path Elijah currently uses.

### Verified `GetStr` callback behavior

- The disassembled `GetStr` loads and invokes the function pointer `fp_getstr2`.
- `Kernel/KMain.HC` initializes that pointer to `SysGetStr2` as a fallback.
- `Adam/DolDoc/MakeDoc.HC` replaces it with `DocGetStr2` when the normal DolDoc terminal is installed.
- `DocGetStr2` uses `DocGetKey` and the active document editing path. It returns an allocated string from `DocScanLine`/related allocation helpers.
- Consequently, Elijah's current `GetS(line,255)` call with the default `allow_ext=TRUE` already uses the normal DolDoc editor in the normal TempleOS terminal. **Do not replace it with a custom line editor or a competing key hook.**

### Buffer-size detail in current Elijah code

Elijah declares `U8 line[256]` but calls `GetS(line,255)`. Because `size` is the destination capacity and the maximum copied payload is `size-1`, this currently stores at most 254 input bytes plus NUL, leaving one byte of the 256-byte array unused. A future, separately tested cleanup may pass `sizeof(line)` to allow 255 payload bytes. This is not a reason to change the input API.

### Disassembly coordinates

The pinned image's symbol metadata gives `GetS` at kernel address `0x1C94B` with size `0x11B`, and `GetStr` at `0x1C8CB` with size `0x79`. In the relocatable kernel image, the code bytes were extracted using the image's `0x7C00` load base (file offset = symbol address minus `0x7C00`). Both bodies begin with the expected x86-64 function prologue. In `GetS`, the relative call at function offset `0x3D` resolves exactly to the `GetStr` symbol, independently confirming the default path described above. The `GetStr` body loads and indirectly calls the `fp_getstr2` function pointer.

### Disassembly provenance

- Kernel image: [`0000Boot/0000Kernel.BIN.C`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/0000Boot/0000Kernel.BIN.C)
- Public symbol metadata: [`GetS` and `GetStr`](https://tinkeros.github.io/WbTempleOS/Home/Web/SymsAlpha.html)
- Declarations and callback pointer: [`Kernel/KernelC.HH`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KernelC.HH)
- Fallback callback initialization: [`Kernel/KMain.HC`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KMain.HC)
- Fallback implementation: [`Kernel/KDbg.HC`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KDbg.HC)
- Normal DolDoc callback registration: [`Adam/DolDoc/MakeDoc.HC`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/MakeDoc.HC)
- Native editor callback: [`Adam/DolDoc/DocGet.HC`](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/DocGet.HC)

**Remaining runtime check:** run Elijah on the exact V5.03 target and verify prompt rendering, cursor behavior, history behavior (if any), long-line truncation, Enter, Escape, Shift-Escape and input when the normal DolDoc callback is not installed. Static disassembly verifies the kernel path; it does not prove every launch environment installs the DolDoc callback.

## 10. Elijah initialization and teardown audit

The current `ElijahChat()` startup sequence is:

1. Allocate `BpeTok` and `ElijahModel` records.
2. Print the banner.
3. Load tokenizer; on failure free the two records.
4. Try three model checkpoint paths; on total failure free tokenizer contents and both records.
5. Verify model/tokenizer vocabulary equality; on mismatch free model contents, tokenizer contents, and both records.
6. Start the MP pool.
7. Allocate inference state.
8. Initialize the stack-local `ElijahSess` and enter the chat loop.
9. On `/quit`, stop MP workers, free inference state, model contents, tokenizer contents and the two records.

### Lifecycle gaps that must be fixed before shell/session extraction

- TempleOS `MAlloc()` does not return NULL on out-of-memory in the audited V5.03 allocator: the assembly implementation throws the `OutMem` exception. `CAlloc()` immediately calls `MemSet` on the returned pointer, relying on that throw behavior. Elijah's allocation helpers therefore do not use nullable allocation checks; the missing protection is exception-safe unwinding, not NULL checking.
- `ElijahAllocInfer()` performs many sequential allocations for activation buffers and per-layer KV state. If an allocation throws `OutMem`, there is no local catch/rollback for already acquired buffers.
- `ElijahLoad()` validates file metadata/size before its large allocations, but an `OutMem` thrown after allocation begins has no local cleanup path for the file buffer, temporary matrix, or already-created model tensors.
- `LinearInitMP()` marks the global pool active before spawning workers. `Spawn()` allocates the task record with `CAlloc`, so it can throw `OutMem`; an exception partway through worker creation can leave the global pool marked active and already-created workers running. There is no staged rollback around the spawn loop.
- `LinearStopMP()` requests worker shutdown and waits with `Yield` until each recorded task is no longer valid. Its correctness assumes worker handles accurately represent successful spawns; the wait is a deliberate worker-termination join, not a shell input polling strategy.
- `ElijahChat()` has orderly cleanup for normal load failures and normal `/quit`, but no structured single cleanup path for failure after MP startup or partial inference allocation.
- `ElijahSess` is stack-local to `ElijahChat()`; model, tokenizer, activation and session are not currently reusable across shell mode transitions.
- The unconditional autorun block calls `ElijahChat()` when the file is included unless `ELIJAH_NO_AUTORUN` is defined. A shell entry point must take ownership of startup and prevent nested autorun.
- `ElijahFeedStr()` allocates a temporary token buffer; its allocation is not checked. `ElijahBench()` and `/god` allocate temporary inference contexts and assume successful allocation.
- `ElijahKVCommand()` allocates the replacement inference state before freeing the old state, which is the correct transactional ordering, but it assumes the replacement allocation succeeds.
- The MP worker loops use `PAUSE` while idle; this is existing inference-worker behavior, not a pattern to copy into the shell input loop.

**Decision:** before extracting the session lifecycle, add a separately reviewed resource-state design: tokenizer-loaded, model-loaded, MP-started, inference-ready, session-active. Every initialization stage must either complete or unwind only the resources it successfully acquired. Do not mix this hardening into the first shell UI patch without tests, because it changes core inference resource ownership.

### Allocator exception evidence and correction

The V5.03 allocator source `Kernel/Mem/MAllocFree.HC` shows `_MALLOC` throws the `OutMem` exception when page allocation fails. The HolyC `CAlloc` wrapper calls `MAlloc` and then `MemSet` without checking for NULL. Therefore, the earlier wording about missing allocation-failure checks should not imply that these functions return NULL. The real lifecycle gap is exception safety: if `OutMem` is caught at the application boundary, all successfully acquired resources and worker tasks must be unwound in reverse acquisition order. If it is not caught, the exception escapes the current Elijah function and TempleOS task-level exception handling takes over.

The MP spawn path in `Kernel/KTask.HC` allocates each worker task record using `CAlloc` and then initializes its task state. `LinearInitMP` must therefore be treated as a potentially throwing multi-step initialization. A robust refactor needs a worker-start count (or equivalent recorded handles) and rollback that signals/stops and joins only workers actually created before resetting the global state.

Evidence:
- [MAlloc throws OutMem; CAlloc wrapper](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/Mem/MAllocFree.HC)
- [Spawn allocates and initializes worker tasks](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KTask.HC)

## 11. DolDoc per-document extension point for completion

A native extension point exists that is more appropriate than a global `KeyDevAdd` hook:

- `CDoc` in `Kernel/KernelA.HH` exposes `user_put_data`, `user_put_key(CDoc*,U8*,I64 ch,I64 sc)`, and `user_put_s(CDoc*,U8*,U8*)`.
- `DocPutKey()` in `Adam/DolDoc/DocPutKey.HC` calls `doc->user_put_key` before its normal editing behavior. If the callback returns TRUE, native handling of that key is skipped.
- `DocPutS()` in `Adam/DolDoc/DocPutS.HC` similarly offers `user_put_s` before default string insertion.
- Stock `Apps/Psalmody/JukeBox.HC` demonstrates assigning a document-local `user_put_key` callback to a newly created document.

**Design implication:** a Fish-style Tab completion feature can likely be attached to the active terminal document's callback rather than inserting a global keyboard device or replacing `DocGetStr2`. This is a candidate extension point, not yet an implementation decision: Elijah must preserve any existing callback/data, avoid callback recursion when inserting completion text, and restore prior document callback state on every exit path. Test how the standard terminal's `DocPut` is owned and whether changing its callback is appropriate for a command running in that task.

This extension point does not provide persistent history by itself. History should remain a separate bounded shell data structure, with Up/Down handling layered through the document-local callback only after cursor and selection behavior is tested.

Evidence:
- [CDoc user callbacks](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Kernel/KernelA.HH)
- [DocPutKey callback invocation](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/DocPutKey.HC)
- [DocPutS callback invocation](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Adam/DolDoc/DocPutS.HC)
- [Stock per-document callback example](https://github.com/cia-foundation/TempleOS/blob/c26482bb6ad3f80106d28504ec5db3c6a360732c/Apps/Psalmody/JukeBox.HC)

