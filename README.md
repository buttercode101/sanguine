# Sanguine

Sanguine is a local workspace suite written in [Blood](https://github.com/anomalyco/blood). It puts the tools people normally split across a terminal, editor, notes board, command palette, and remote-sharing utility into one keyboard-driven TUI:

- **Multi-buffer Editor** — open several files at once, edit UTF-8 text with syntax highlighting, undo/redo, word-wise navigation, auto-indent, find, go-to-line, and dirty-state guards.
- **Terminal** — run shell commands with a 120s timeout in the workspace directory and browse captured output.
- **Notes & Tasks** — capture notes, add tasks, and toggle completion. State persists on disk.
- **Command Palette** — fuzzy-find workspace files and commands with `Ctrl+P` / `F2`.
- **Relay** — start a pair-code-gated local HTTP dashboard plus JSON snapshot of the live workspace.
- **Intent bar** — slash commands, command history recall, and natural-language aliases such as `show files`, `run tests`, `git status`, and `open notes`.
- **Themes** — dark and persisted light theme.

No cloud service is contacted. The assistant is a deterministic local intent planner that explains what it can do instead of pretending to be a remote model.

## Quick start

A compiled binary is included at `./sanguine` (Linux aarch64):

```sh
cd /root/work/sanguine
./sanguine              # launch the TUI in the current directory
./sanguine --help
./sanguine --version
./sanguine doctor       # workspace health check
./sanguine pair         # print the workspace pair code
./sanguine snapshot     # print the workspace JSON snapshot
./sanguine relay --port 8787
```

The relay can also be started and stopped from inside the TUI with `/share`.

### Building from source

The project was built with Blood 0.0.23 and the compiler wrapper in `tools/blood-cc` (Termux clang targeting the host glibc sysroot):

```sh
export PATH="$HOME/.blood/bin:$PATH"
export BLOOD_CC=/root/work/sanguine/tools/blood-cc
cd /root/work/sanguine
blood check
blood test
blood build
```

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
| `/mode editor\|terminal\|notes\|relay` | Switch workspace |
| `/share` | Start or stop the relay child process |
| `/pair <code>` | Verify this workspace's pair code |
| `/theme` | Toggle dark/light theme |
| `/clear` | Clear the terminal log |

Natural-language aliases include `show files`, `where am i`, `git status`, `what changed`, `run tests`, `date`, `disk space`, `show processes`, `open notes`, `open editor`, `open terminal`, and `open relay`. Bare shell-looking input such as `ls -la` is executed directly.

## Relay

`/share` (or `./sanguine relay --port N`) starts a detached child process that serves:

- `GET /` — HTML dashboard with the active file preview and notes/tasks board.
- `GET /snapshot.json` — pretty-printed JSON workspace state.
- `GET /health` — `ok`.
- `POST /api/write.json` — pair-gated write: `{"action":"note"|"task","text":"..."}` appends a note/task to the workspace and returns the updated workspace JSON (400 for unknown actions or malformed JSON).

Every request re-reads `.sanguine/workspace.json`, so saved changes appear on refresh without IPC. The server binds all interfaces so it can be reached from another machine on a trusted LAN; replace `127.0.0.1` in the displayed URL with this machine's LAN IP. The relay PID is stored in `.sanguine/relay.pid`, and `/share` kills the recorded process when toggling off.

### Access control

The dashboard and snapshot are **pair-code gated**. Request the pair code with `?pair=SANG-XXXX-XXXX-XXXX` or the `X-Sanguine-Pair` header. Requests without a valid code receive an unlock page (`401`); `/health` stays open for liveness probes. Responses carry `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `X-Frame-Options: DENY`, and a restrictive `Content-Security-Policy`. The dashboard auto-refreshes every 3 seconds while keeping the pair token in the URL.

Pair codes are generated from OS entropy at first launch (`SANG-XXXX-XXXX-XXXX`); legacy deterministic codes are upgraded automatically at startup. The relay is still plain HTTP: it does not provide remote terminal/editor control or TLS. Use it only on trusted networks. Writes are limited to appending a note or task via `POST /api/write.json`.

## Persistence

Workspace notes/tasks, open buffers, command history, the active file, theme choice, and the pair code are stored in `.sanguine/workspace.json` under the directory where Sanguine runs. Writes are atomic (temp file + rename) and mirrored to `.sanguine/workspace.json.bak` so a crash or corrupt primary file falls back to the last known-good copy. Files themselves are ordinary files in that directory.

## Architecture

- `main.blood` — CLI argument parsing (TUI, relay, snapshot, pair, doctor, version), TUI runtime wiring, and relay server startup/shutdown.
- `app.blood` — application state, multi-buffer model, undo/redo, palette, history, command dispatch, key/paste handling, theme selection, and view rendering.
- `editor.blood` — UTF-8-safe cursor and text-splice primitives, word navigation, find, auto-indent.
- `logic.blood` — intent planner, modes, notes/tasks helpers, pair-code derivation, help text, command catalog.
- `ops.blood` — file listing/walking, bounded file loading, atomic saves, timed shell execution, HTML escaping, relay process helpers.
- `store.blood` — schema-versioned workspace JSON load/save with backup recovery and entropy-based pair tokens.
- `relay.blood` — `http.App` layer for pair-gated dashboard, JSON snapshot, and health routes.
- `*_tests.blood` — unit and headless `tui.TestApp` render/input tests, plus HTTP layer tests.

Dependencies from the Blood package registry: `tui`, `syntax`, `fuzzy`, and `http` (see `package.lock`).

## Tests

```sh
export PATH="$HOME/.blood/bin:$PATH"
export BLOOD_CC=/root/work/sanguine/tools/blood-cc
cd /root/work/sanguine
blood test
```

The suite covers intent planning, task/note state, editor boundaries and UTF-8 editing, word navigation/find/goto, file/shell/HTML operations, workspace store round-trips, HTTP relay routes and pair-code gating, and headless TUI rendering, palette, buffer cycling, and undo/redo key handling.
