# Sanguine

Sanguine is a local workspace suite written in [Blood](https://github.com/anomalyco/blood). It puts the tools people normally split across a terminal, editor, notes board, command palette, and remote-sharing utility into one keyboard-driven TUI:

- **Multi-buffer Editor** — open several files at once, edit UTF-8 text with syntax highlighting, undo/redo, word-wise navigation, auto-indent, find, go-to-line, and dirty-state guards.
- **Terminal** — run shell commands with a 120s timeout in the workspace directory and browse captured output.
- **Notes & Tasks** — capture notes, add tasks, toggle completion, and delete items. Deletions are tombstoned so concurrent writers cannot resurrect them, while tombstones stay hidden from every user-facing view.
- **Command Palette** — fuzzy-find workspace files and commands with `Ctrl+P` / `F2`.
- **Relay** — start a pair-code-gated local HTTP dashboard plus JSON API of the live workspace. Binds to localhost by default; pass `--lan` to expose it on a trusted LAN.
- **Intent bar** — slash commands, command history recall, and natural-language aliases such as `show files`, `run tests`, `git status`, and `open notes`.
- **Themes** — dark and persisted light theme.
- **Crash-safe persistence** — atomic writes, a mirrored `.bak`, cross-process locking, revision compare-and-swap, three-way merging, and explicit corruption recovery.

No cloud service is contacted. The assistant is a deterministic local intent planner that explains what it can do instead of pretending to be a remote model.

## Quick start

A compiled binary is included at `./sanguine` (Linux aarch64):

```sh
cd /root/work/sanguine
./sanguine              # launch the TUI in the current directory
./sanguine --help
./sanguine --version
./sanguine doctor       # read-only workspace health check (non-zero on problems)
./sanguine pair         # print the workspace pair code
./sanguine snapshot     # print the workspace JSON snapshot (tombstones hidden)
./sanguine snapshot --redacted  # hide the pair code too
./sanguine relay --port 8787    # localhost relay
./sanguine relay --lan --port 8787  # explicitly expose on all interfaces
./sanguine recover --confirm    # archive corrupt files as .corrupt and reset
```

The relay can also be started and stopped from inside the TUI with `/share`.

`SANGUINE_WORKSPACE_DIR` overrides the state directory (default: `.sanguine` in the current directory). Tests use it to isolate every workspace file, lock, command catalog, and relay PID/start file.

## Installation

A pre-built binary can be installed in one step:

```sh
# Linux x64 / arm64, macOS arm64
curl -fsSL https://github.com/buttercode101/sanguine/releases/latest/download/install.sh | sh
```

After installing, launch Sanguine with:

```sh
sanguine
```

Or build from source (see below).

### Building from source

Blood 0.0.23 discovers the system Clang when `BLOOD_CC` is unset, so on a normal Linux x64/arm64 or macOS arm64 machine you need no extra toolchain:

```sh
export PATH="$HOME/.blood/bin:$PATH"
cd /root/work/sanguine
blood check
blood test
blood build
```

For special environments (Termux/PRoot on aarch64 with an Android-targeted Clang), set the wrapper explicitly:

```sh
export PATH="$HOME/.blood/bin:$PATH"
export BLOOD_CC=/root/work/sanguine/tools/blood-cc
cd /root/work/sanguine
blood build
```

To cross-compile for a specific target, pass `--target <triple>` (e.g. `--target aarch64-linux-gnu`, `--target x86_64-linux-gnu`, `--target aarch64-apple-darwin`).

## Using the TUI

The layout has a header with workspace tabs and pair code, a file sidebar, the active workspace, a command bar, and a status bar.

### Keys

| Key | Action |
| --- | --- |
| `Ctrl+1` / `Ctrl+2` / `Ctrl+3` / `Ctrl+4` | Editor / Terminal / Notes / Relay |
| `Tab` | Move focus between command bar and editor (in Editor workspace) |
| `Esc` | Leave editor focus, clear command input, or close help/palette |
| `Ctrl+S` | Save the active editor buffer |
| `Ctrl+Z` / `Ctrl+Y` | Undo / redo |
| `Ctrl+Left/Right` | Move by word |
| `Ctrl+Backspace` / `Ctrl+Delete` | Delete word before / at cursor |
| `Alt+D` | Duplicate the current line |
| `Alt+Up` / `Alt+Down` | Move the current line up / down |
| `Ctrl+Shift+K` | Delete the current line |
| `Alt+Left/Right`, `Ctrl+PageUp/PageDown` | Cycle open buffers |
| `Alt+W` | Close the active buffer (guards unsaved changes) |
| `Ctrl+P` or `F2` | Open the fuzzy command palette |
| `F3` | Repeat the last `/find` search |
| `F1` | Open/close the command reference overlay |
| `Up` / `Down` | Recall command history in the command bar |
| `Ctrl+C` | Quit |

When the editor is focused, printable text, Enter, Backspace, Delete, arrows, Home/End, Page Up/Down, and bracketed paste edit the buffer. The command bar remains one `Tab` away.

### Commands

| Command | Action |
| --- | --- |
| `/help` | Show command reference |
| `!<cmd>`, `/term <cmd>`, `/run <cmd>` | Run a shell command in the workspace directory |
| `/open <path>`, `/edit <path>` | Open an existing file in a buffer |
| `/new <path>` | Create (if needed) and open a file |
| `/save` | Save the active editor buffer |
| `/close`, `/close!` | Close the active buffer (discard with `!`) |
| `/palette [query]`, `/files`, `/commands` | Open the fuzzy file/command palette |
| `/find <text>` | Jump to the next match in the buffer (`F3` repeats) |
| `/goto <line>` | Jump to a line in the active buffer |
| `/note <text>` | Add a note |
| `/todo <text>` | Add a task |
| `/done <id>` | Toggle completion for a note/task id |
| `/delete <id>` (also `/del`, `/rm`) | Delete a note/task (tombstoned for safe merges) |
| `/mode editor\|terminal\|notes\|relay` | Switch workspace |
| `/share` | Start or stop the relay child process |
| `/pair <code>` | Verify this workspace's pair code |
| `/theme` | Toggle dark/light theme |
| `/clear` | Clear the terminal log |

Natural-language aliases include `show files`, `where am i`, `git status`, `what changed`, `run tests`, `date`, `disk space`, `show processes`, `open notes`, `open editor`, `open terminal`, `open relay`, `delete note <id>`, and `remove task <id>`. Bare shell-looking input such as `ls -la` is executed directly.

## Relay

`/share` (or `./sanguine relay --port N`) starts a detached child process that serves:

- `GET /` — HTML dashboard with the active file preview and notes/tasks board.
- `GET /snapshot.json` — pretty-printed JSON workspace state (pair code redacted, tombstones hidden).
- `GET /health` — `ok\n` (the only unauthenticated route, intended for liveness probes).
- `GET /api/state.json` — machine-readable workspace state (same redaction as the snapshot).
- `GET /api/notes.json` — JSON array of visible notes/tasks only.
- `GET /api/files.json` — JSON array of workspace files discovered for the palette.
- `POST /api/write.json` — pair-gated write: `{"action":"note"|"task","text":"..."}` appends a note/task and returns the updated redacted workspace JSON.

Write responses are explicit about failures: `400` for malformed JSON, missing text, or unknown actions; `401` when the pair code is missing or invalid; `409` when another writer advanced the workspace revision before this write committed; `413` for bodies over 64 KiB (declared `Content-Length` is rejected before buffering); `429` when the visible-note limit is reached; and `500` when persistence fails (for example, a corrupt workspace). Tombstones never count toward the note limit, and visible capacity is enforced consistently with the TUI.

Every request re-reads `.sanguine/workspace.json`, so saved changes appear on refresh without IPC. By default the server listens on `127.0.0.1` only. Pass `--lan` (or `sanguine relay --lan`) to bind all interfaces when exposing it to another machine on a trusted LAN. The relay PID and kernel start time are stored in `.sanguine/relay.pid` and `.sanguine/relay.start`; `/share` and `stop_relay` verify the recorded process identity before signalling, so a recycled PID is never killed by mistake.

### Access control

The dashboard and all JSON endpoints except `/health` are **pair-code gated**. Request the pair code with `?pair=SANG-XXXX-XXXX-XXXX` or the `X-Sanguine-Pair` header. Requests without a valid strong code receive an unlock page or JSON error (`401`). Weak/legacy stored tokens fail closed and never grant access while the deterministic fallback is present. Responses carry `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `X-Frame-Options: DENY`, and a restrictive `Content-Security-Policy`. The dashboard auto-refreshes every 3 seconds while keeping the pair token in the URL; JSON responses redact the token.

Pair codes are generated from OS entropy at first launch (`SANG-XXXX-XXXX-XXXX`); legacy deterministic codes are upgraded automatically at startup. The relay is still plain HTTP: it does not provide remote terminal/editor control or TLS. Use it only on trusted networks.

## Persistence and recovery

Workspace notes/tasks, open buffers, command history, the active file, theme choice, and the pair code are stored in `.sanguine/workspace.json` (overridable with `SANGUINE_WORKSPACE_DIR`). Files themselves are ordinary files in that directory.

- **Atomic writes** — the primary file and mirrored `.sanguine/workspace.json.bak` are written through exclusive sibling temp files and atomic replacement; a crash cannot leave torn JSON.
- **Cross-process serialization** — saves take an exclusive advisory lock on `<workspace-dir>/workspace.lock` around the whole read-validate-write sequence.
- **Revision CAS** — every save uses compare-and-swap on a monotonic `revision`; stale writers receive a conflict instead of silently clobbering a newer write.
- **Three-way merge** — on a conflict, the app merges local changes from the last persisted snapshot with the newer disk state: concurrent creations with colliding ids are renumbered and both kept, deletions are tombstone-dominant, unchanged fields accept the changed side, and conflicting field edits resolve locally.
- **Tombstones** — deletion marks an item `deleted: true` with empty text and keeps its id reserved. Tombstones are persisted for merge correctness but filtered from the TUI, snapshots, relay HTML, and all JSON APIs.
- **Read-only diagnostics** — `sanguine doctor` reports `healthy`, `recovered from backup`, `missing`, or `corrupt`, hides the pair token, hides tombstones from counts, and exits non-zero when problems are found. It never mutates workspace files.
- **Explicit recovery** — `sanguine recover` without `--confirm` only reports status and refuses corrupt workspaces with exit code 1, leaving bytes untouched. `sanguine recover --confirm` archives existing bad files as `workspace.json.corrupt[.N]` / `workspace.json.bak.corrupt[.N]` without overwriting prior archives, then writes a fresh workspace and pair code. Startup never silently resets a workspace where both primary and backup are unreadable.

## Architecture

- `main.blood` — CLI argument handling (TUI, relay, snapshot, pair, doctor, recover, version), TUI runtime wiring, and relay server startup/shutdown.
- `app.blood` — application state, multi-buffer model, undo/redo, palette, history, command dispatch, merge-aware persistence, key/paste handling, theme selection, and view rendering.
- `editor.blood` — UTF-8-safe cursor and text-splice primitives, word navigation, find, auto-indent.
- `logic.blood` — intent planner, modes, notes/tasks and tombstone helpers, pair-code derivation, help text, command catalog.
- `ops.blood` — file listing/walking, bounded file loading, atomic saves, timed shell execution, HTML escaping, relay HTML, and relay process identity helpers.
- `store.blood` — schema-versioned workspace JSON load/save with locking, CAS, three-way merge, backup recovery, corruption preservation, and entropy-based pair tokens.
- `relay.blood` — `http.App` layer for the pair-gated dashboard, JSON snapshot/API, write endpoint, and health route.
- `*_tests.blood` — unit, headless `tui.TestApp`, temp-isolated filesystem, and in-process HTTP layer tests.

Dependencies from the Blood package registry: `tui`, `syntax`, `fuzzy`, and `http` (see `package.lock`).

## Tests

## Tests

```sh
export PATH="$HOME/.blood/bin:$PATH"
cd /root/work/sanguine
blood test
```

In the Termux/PRoot sandbox (aarch64 with an Android-targeted Clang), set the wrapper as well: `export BLOOD_CC=/root/work/sanguine/tools/blood-cc`.

The suite includes 172 tests covering intent planning and local assistant replies, note/task lifecycle and tombstones, editor boundaries and UTF-8 editing, word navigation/find/goto/line operations, file/shell/HTML operations, proc stat and relay process identity parsing, workspace store round-trips, pair-code validation/migration, CAS conflicts, three-way merge cases, corrupt-file recovery and archive preservation, archival-failure aborts, workspace generation identity, in-process HTTP relay gating/redaction/limits/write conflicts, headless TUI rendering, palette, history, buffer cycling, undo/redo, persistence flows, and genuine multiprocess/subprocess tests against real `sanguine` binaries. Every filesystem test runs in its own `TempDir` with `SANGUINE_WORKSPACE_DIR` overridden, so the suite never touches the repository workspace.
