# Sanguine

Sanguine is a local workspace suite written in [Blood](https://github.com/anomalyco/blood). It puts the tools people normally split across a terminal, editor, notes board, command palette, and remote-sharing utility into one keyboard-driven TUI:

- **Editor** — open, create, and edit UTF-8 text files with line numbers, syntax highlighting, a save shortcut, and a scrollable viewport.
- **Terminal** — run shell commands in the workspace directory and browse captured output.
- **Notes & Tasks** — capture notes, add tasks, and toggle completion. State persists on disk.
- **Relay** — start a local HTTP dashboard plus JSON snapshot of the live workspace, and verify a workspace pair code.
- **Intent bar** — slash commands and natural-language aliases such as `show files`, `run tests`, `git status`, and `open notes`.
- **Themes** — dark and persisted light theme.

No cloud service is contacted. The assistant is a deterministic local intent planner that explains what it can do instead of pretending to be a remote model.

## Quick start

A compiled binary is included at `./sanguine` (Linux aarch64):

```sh
cd /root/work/sanguine
./sanguine              # launch the TUI in the current directory
./sanguine --help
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
| `Esc` | Leave editor focus, clear command input, or close help |
| `Ctrl+S` | Save the active editor buffer |
| `F1` | Open/close the command reference overlay |
| `Ctrl+C` | Quit |

When the editor is focused, printable text, Enter, Backspace, Delete, arrows, Home/End, Page Up/Down, and bracketed paste edit the buffer. The command bar remains one `Tab` away.

### Commands

| Command | Action |
| --- | --- |
| `/help` | Show command reference |
| `!<cmd>`, `/term <cmd>`, `/run <cmd>` | Run a shell command in the workspace directory |
| `/open <path>` | Open an existing file in the editor |
| `/new <path>` | Create (if needed) and open a file |
| `/save` | Save the active editor buffer |
| `/note <text>` | Add a note |
| `/todo <text>` | Add a task |
| `/done <id>` | Toggle completion for a note/task id |
| `/mode editor\|terminal\|notes\|relay` | Switch workspace |
| `/share` | Start or stop the relay child process |
| `/pair <code>` | Verify this workspace's pair code |
| `/theme` | Toggle dark/light theme |

Natural-language aliases include `show files`, `where am i`, `git status`, `what changed`, `run tests`, `date`, `disk space`, `show processes`, `open notes`, `open editor`, `open terminal`, and `open relay`. Bare shell-looking input such as `ls -la` is executed directly.

## Relay

`/share` (or `./sanguine relay --port N`) starts a detached child process that serves:

- `GET /` — HTML dashboard with the active file and notes/tasks board.
- `GET /snapshot.json` — pretty-printed JSON workspace state.
- `GET /health` — `ok`.

Every request re-reads `.sanguine/workspace.json`, so saved changes appear on refresh without IPC. The server binds all interfaces so it can be reached from another machine on a trusted LAN; replace `127.0.0.1` in the displayed URL with this machine's LAN IP. The relay PID is stored in `.sanguine/relay.pid`, and `/share` kills the recorded process when toggling off.

This is a read-only sharing prototype: it does not provide remote terminal/editor control, authentication, or TLS. The pair code is a deterministic workspace identifier that can be displayed and verified, not an access credential. Use plain HTTP only on trusted networks.

## Persistence

Workspace notes/tasks, the active file, and theme choice are stored in `.sanguine/workspace.json` under the directory where Sanguine runs. Files themselves are ordinary files in that directory.

## Architecture

- `main.blood` — CLI argument parsing, TUI runtime wiring, and relay server startup/shutdown.
- `app.blood` — application state, command dispatch, key/paste handling, theme selection, and view rendering.
- `editor.blood` — UTF-8-safe cursor and text-splice primitives.
- `logic.blood` — intent planner, modes, notes/tasks helpers, pair-code derivation, help text.
- `ops.blood` — file listing/loading/saving, shell execution, HTML escaping, relay process helpers.
- `store.blood` — workspace JSON load/save.
- `relay.blood` — `http.App` layer for dashboard, JSON, and health routes.
- `*_tests.blood` — unit and headless `tui.TestApp` render/input tests, plus HTTP layer tests.

Dependencies from the Blood package registry: `tui`, `syntax`, `fuzzy`, and `http` (see `package.lock`).

## Tests

```sh
export PATH="$HOME/.blood/bin:$PATH"
export BLOOD_CC=/root/work/sanguine/tools/blood-cc
cd /root/work/sanguine
blood test
```

The suite covers intent planning, task/note state, editor boundaries and UTF-8 editing, file/shell/HTML operations, HTTP relay routes, and headless TUI rendering and key handling. The binary was also smoke-tested end to end in a pseudo-terminal: create/edit/save a file, add notes and tasks, start the relay and fetch its pages, run a shell command, stop the relay, toggle themes, and exit cleanly.
