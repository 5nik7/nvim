# Neovim across Windows, WSL, Linux, and Termux

A personal LazyVim configuration with the same theme, keymaps, and language extras
on each platform. This is a **per-user** configuration: it becomes the default when
installed at Neovim's configuration directory. It does not install system packages.

## Requirements and behavior

Use Neovim **0.11.2 or newer**, built with LuaJIT, and Git **2.19 or newer**.
The latest stable Neovim is recommended. See the upstream
[LazyVim requirements](https://www.lazyvim.org/) and
[Mason prerequisites](https://github.com/mason-org/mason.nvim#requirements).
First installation and plugin updates require network access to GitHub and package
registries. Once installed, ordinary editing does not require a fresh bootstrap.

- Windows, Linux, and WSL use LazyVim's Mason integration for supported editor tools.
  Language runtimes and build tools still need to be installed separately.
- Termux uses native executables on PATH. Mason and mason-lspconfig are disabled,
  including dependencies introduced by language extras. Desktop Linux binaries
  are not interchangeable with Android binaries.
- Missing native servers, formatters, and linters are skipped. Editing and internal
  registers remain available. Install the missing tool and **restart Neovim** to
  re-evaluate server/plugin availability.
- Parser auto-installation requires a C compiler, `tree-sitter`, `curl`, and `tar`.
  Existing parsers remain usable without those tools. After installing prerequisites,
  restart and run `:TSUpdate`. CLI/compiler versions must also meet the requirements
  of the resolved nvim-treesitter revision (`:checkhealth nvim-treesitter`).
- Termux parser builds retain the native compiler's Android API target instead of
  cc-rs's unversioned target. Tree-sitter build/generate diagnostics use plain text
  so `:messages`, Noice and `:TSLog` do not display ANSI color escapes. These
  environment overrides apply only to those subprocesses.
- Completion uses Blink's native matcher when available and falls back to Lua.
  Snippets use Neovim's native `vim.snippet` engine through Blink (no LuaSnip);
  `snippets/*.json` files load from the config directory.
- LuaRocks support uses an existing system `luarocks`; it does not bootstrap
  Hererocks. Git dependencies provide the enabled plugins' ordinary functionality.
- The disabled Obsidian integration stays disabled. The configured palette and
  dashboard do not require pywal output to exist.
- The Snacks dashboard matches the widest displayed line of its selected banner. Change `header` in [lua/plugins/dashboard.lua](lua/plugins/dashboard.lua) to select another banner; its width is calculated when the configuration loads.
- The `:` command line uses Noice's full-width bottom layout on Termux. Other
  platforms use a 60-column popup and completion menu; below 64 terminal columns
  (including borders and padding), they use 80% of the terminal width. The layout
  updates when the terminal is resized. Configure this in `lua/plugins/noice.lua`.

## Install as the default config

Check the destination using an existing Neovim session:

```vim
:echo stdpath('config')
:echo stdpath('data')
```

| Platform       | Conventional config directory             | Clipboard setup                                                           |
| -------------- | ----------------------------------------- | ------------------------------------------------------------------------- |
| Linux          | `~/.config/nvim`                          | `wl-copy`/`wl-paste` for Wayland, or `xclip`/`xsel` for X11               |
| WSL            | `~/.config/nvim` inside the distribution  | Prefer `win32yank.exe` on WSL's PATH; otherwise Neovim detects a provider |
| Termux         | `~/.config/nvim` in Termux's private home | Termux:API app plus the `termux-api` package                              |
| Native Windows | `%LOCALAPPDATA%\nvim`                     | Neovim's detected Windows clipboard provider; optional `win32yank.exe`    |

These paths assume default `NVIM_APPNAME` and XDG settings. Honor the actual
`stdpath('config')` result if you override them. Keep separate plugin/data/cache
installations for Windows, WSL, Linux, and Android; share configuration source only.
Use a Nerd Font in your terminal for the configured icons.

### Linux, WSL, or Termux

Close Neovim first. These commands preserve an existing directory **or symlink**
under a unique backup name, then clone this repository. They assume the default
application name `nvim`.

```sh
nvim_config="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
nvim_backup="${nvim_config}.backup-$(date +%Y%m%d-%H%M%S)"
if [ -e "$nvim_backup" ] || [ -L "$nvim_backup" ]; then
  printf '%s\n' "Backup already exists: $nvim_backup"
elif [ -e "$nvim_config" ] || [ -L "$nvim_config" ]; then
  mv -- "$nvim_config" "$nvim_backup"
fi
# Run only once the config destination is absent.
git clone https://github.com/5nik7/nvim.git "$nvim_config"
```

To use an existing checkout instead of cloning, create the config parent directory
and link the checkout at the absent destination:

```sh
mkdir -p -- "$(dirname "$nvim_config")"
ln -s -- /absolute/path/to/checkout "$nvim_config"
```

The current development machine's active config was linked through a separate
`dots/androidots` checkout. Moving that link preserves its target; this repository's
implementation does not replace it automatically.

### Native Windows (PowerShell)

Close Neovim. For the default config location:

```powershell
$nvimConfig = Join-Path $env:LOCALAPPDATA 'nvim'
$nvimBackup = "$nvimConfig.backup-$(Get-Date -Format yyyyMMdd-HHmmss)"
if (Get-Item -LiteralPath $nvimBackup -Force -ErrorAction SilentlyContinue) {
  throw "Backup already exists: $nvimBackup"
}
if (Get-Item -LiteralPath $nvimConfig -Force -ErrorAction SilentlyContinue) {
  Move-Item -LiteralPath $nvimConfig -Destination $nvimBackup -ErrorAction Stop
}
git clone https://github.com/5nik7/nvim.git $nvimConfig
```

Alternatively, at an absent destination, create a junction to an existing local
checkout (use its absolute path):

```powershell
New-Item -ItemType Junction -Path $nvimConfig -Target 'C:\path\to\checkout'
```

The configuration selects `pwsh` when available, then Windows PowerShell, and
otherwise keeps Neovim's default shell. WSL keeps its Linux shell.

### First launch and rollback

Run `nvim`, allow plugin installation to finish, and restart. On desktop platforms,
open a source file to load language tooling, allow Mason installs to finish, then
restart again. Check `:Lazy`, `:checkhealth config`, and `:messages`.

For rollback, close Neovim, **rename the new config directory or link** to a separate
name, and restore the saved backup to the original location. Do not delete a linked
checkout or junction target. Plugin data is separate: preserve it before changing
or rolling back plugin versions as well. `:echo stdpath('data')` identifies it.

## External tools

Install core tools with the platform's package manager; this repo never invokes
`sudo`, `winget`, `apt`, or `pkg`. Package names and supported architectures vary.

| Platform    | Practical prerequisites                                                                                                                                                                                                                                               |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Linux / WSL | Recent Neovim, Git, curl, tar, unzip, ripgrep, fd; GCC or Clang and tree-sitter CLI for parsers. Node/npm and Python/venv for the relevant Mason packages. Some distributions name the fd executable `fdfind`; expose it as `fd` on PATH.                             |
| Windows     | Recent Neovim, Git, PowerShell, archive tools required by Mason, ripgrep, fd. Put a supported C compiler and tree-sitter CLI on PATH for parsers. Launch from a compiler-enabled shell if using MSVC. Install Node/npm and Python for the relevant language packages. |
| Termux      | `pkg install neovim git curl tar unzip ripgrep fd clang make tree-sitter` provides the editing/parser foundation. Install `nodejs`, `python`, and language tools only as needed. Use native packages/builds rather than desktop release archives.                     |

For Android clipboard integration, install the Termux:API companion app from a
source compatible with your Termux app and install `termux-api` inside Termux.
Both `termux-clipboard-set` and `termux-clipboard-get` must be on PATH. Command
presence cannot prove Android permissions or the companion service are working.
On WSL, Windows interoperability must work for `win32yank.exe` to run.
An explicit `vim.g.clipboard` setting is preserved. Without a usable provider,
Neovim's own provider detection and normal internal registers remain available.

The enabled language extras remain shared across machines. Install only the tools
you use. On desktops, `:Mason` manages packages supported by its registry; on Termux,
check `pkg search`, the tool's official native-build instructions, or its runtime's
package manager. Availability in Mason does not guarantee availability on Android.

| Area                    | Server / runtime                                  | Formatting, linting, or optional tools                                                                   |
| ----------------------- | ------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| Lua                     | `lua-language-server`                             | `stylua`; `luacheck` runs only with a discoverable `.luacheckrc` and the existing project-root condition |
| Shell / Fish            | `bash-language-server` with Node; `fish`          | `shfmt`, `fish_indent`                                                                                   |
| Python                  | `basedpyright-langserver`, `ruff`, Python         | Ruff formatting/import actions; project test dependencies for neotest                                    |
| Go                      | `gopls`, Go                                       | `goimports`, `gofumpt`, `golangci-lint`; project tests                                                   |
| Rust                    | `rust-analyzer`, Cargo / Rust                     | Cargo test/clippy; optional `codelldb`                                                                   |
| Java                    | `jdtls`, a compatible JDK, launcher prerequisites | Optional Mason Java debug/test bundles on desktops                                                       |
| Kotlin                  | `kotlin-language-server`, compatible JDK          | `ktlint`; optional `kotlin-debug-adapter`                                                                |
| TypeScript / JavaScript | `vtsls`, Node/npm, project TypeScript             | Prettier; `biome` for projects configured to use it                                                      |
| JSON / JSONC            | `vscode-json-language-server`, Node               | First available `prettierd`, then `prettier`; JSON alone can fall back to `jq`                           |
| Markdown                | `marksman`                                        | Prettier, `markdownlint-cli2`, `markdown-toc`; Node/npm for browser preview                              |
| YAML                    | `yaml-language-server`, Node                      | Prettier                                                                                                 |
| TOML                    | `taplo`                                           | Server formatting                                                                                        |
| Tailwind                | `tailwindcss-language-server`, Node               | Project Tailwind dependencies                                                                            |
| Zig                     | `zls`, compatible Zig                             | Zig formatting/testing                                                                                   |
| Nushell                 | `nu` (also supplies the language server)          | Nushell runtime                                                                                          |
| Git / navigation        | Git, `rg`, `fd`                                   | Optional `lazygit`                                                                                       |

Keep `lang.typescript.vtsls` selected when using LazyVim's Vue extra. On Termux,
`vtsls` uses the optional npm packages `@angular/language-server`,
`typescript-svelte-plugin`, and `@vue/language-server` when installed under
`$PREFIX/lib/node_modules`. An exported `npm_config_prefix` or `NPM_CONFIG_PREFIX`
overrides `$PREFIX` for these lookups. Missing packages are skipped. Angular needs
`ngserver` on PATH. Svelte also accepts `node_modules/.bin/svelteserver` in the
project root. Restart Neovim after installing tools.

The Eclipse JDTLS 1.64.0 distribution needs Java 25 to start. To use a separate
JDK for the language server, put its home at `stdpath("data")/jdtls/jdk` so that
`bin/java` (Windows `bin/java.exe`) is inside it. Neovim passes that executable
only to JDTLS. Without it, the launcher uses its usual Java selection. Termux
always uses the native launcher and runtime.

Browser Markdown preview installs JavaScript dependencies through npm instead of a
platform-specific bundled executable. If you add Node/npm later, restart and run
`:Lazy build markdown-preview.nvim`. A working browser/open command is still needed;
on Termux configure the plugin's browser option for `termux-open-url` if necessary.
Rust debugging uses Mason's CodeLLDB installation only when its executable and
platform-specific liblldb library both exist. A custom native adapter can be supplied
through `vim.g.rustaceanvim`; absent adapters do not block Rust editing.

## Codex inside Neovim

This config runs [Codex CLI](https://developers.openai.com/codex/cli/) in a
Snacks floating terminal. It uses the existing Snacks plugin and your Codex login,
model, and permission settings.

- **Termux:** uses [5nik7/codex-termux](https://github.com/5nik7/codex-termux),
  invoking `codex-termux --wrapper-no-update chatgpt --no-daemon` by default.
  Foreground resume commands append `resume` or `resume --last`. All Termux
  shortcuts disable wrapper update checks. The wrapper must be on Neovim's
  PATH; there is no fallback to the plain `codex` executable. Sign in with
  `codex-termux login` in your regular terminal if needed. The wrapper's runtime
  selection, proxy, and configuration apply normally.
- **Other platforms:** uses `codex`, `codex resume`, or `codex resume --last`
  from PATH. Sign in with `codex login` if needed. Server-connect commands
  display a Termux-only notification.

| Command                   | Normal-mode shortcut | Action                                                                                   |
| ------------------------- | -------------------- | ---------------------------------------------------------------------------------------- |
| `:Codex`                  | `<Space>ac`          | Toggle Codex in LazyVim's detected project root                                          |
| `:CodexResume`            | `<Space>ar`          | Open the project's saved-session picker, or toggle its running terminal                  |
| `:CodexResumeLast`        | `<Space>aR`          | Resume the project's latest session, or toggle its running terminal                      |
| `:CodexConnect`           | `<Space>aC`          | Connect to the configured server (Termux), or toggle its running terminal                |
| `:CodexConnectResumeLast` | `<Space>aL`          | Connect and resume the project's latest session (Termux), or toggle its running terminal |

The connect shortcuts run `codex-termux --wrapper-no-update connect --chatgpt`
and `codex-termux --wrapper-no-update connect --chatgpt resume --last`.
They require an already running server and use the wrapper's configured managed
or runit backend. They do not start a server or fall back to foreground mode on
failure. `--no-daemon` applies only to foreground launches; it is incompatible
with `connect`.

Type directly into the terminal to talk to Codex. To return to Neovim, press
`Ctrl-\` then `Ctrl-n`; press `q` in terminal normal mode to hide the window.
Opening it again keeps the running conversation. Escape passes through to Codex.
Each command uses a separate terminal, retained per project
until its process exits or Neovim closes. Use Codex's `/quit` to end a session.

Codex terminals answer foreground/background color queries using the active
Anodize palette, instead of Neovim's default black/white replies. Other
colorschemes use explicit window highlights when available; unresolved colors
and unrelated terminals retain Neovim's normal handling. If Neovim's default
handler cannot be identified, the integration warns once and leaves it intact.
The handler reads current colors for each query, but Codex may cache them:
restart its session after changing themes if its colors remain stale.

Stock Codex still chooses the input box's shading. This correction does not force
the input background to the theme's `dark_background`; Codex's `/theme` setting
controls syntax highlighting rather than that surface. Editor transparency and
the global terminal palette remain unchanged.

Save buffers before asking Codex to work on them: this integration reads files
from disk and does not automatically send unsaved buffers or visual selections.
Use `:checktime` to refresh files changed by Codex (modified buffers are protected
by Neovim's normal reload checks), then review the changes with Git.

## Pi inside Neovim

[pi.nvim](https://github.com/pablopunk/pi.nvim) provides an asynchronous prompt
interface alongside the existing Codex terminal. Lazy installs it on the next
normal startup and loads it only when a Pi command or shortcut is used.
The configured launcher is `~/.local/bin/pi` and must already be authenticated;
run Pi in your regular terminal to configure it first. No credentials or model
are stored in this Neovim config: the plugin uses Pi's configured provider/model,
enables skills and extensions, and uses medium thinking. Override plugin options
in `lua/plugins/pi.lua` if needed.

Extensions load for each request and can delay startup. A local Termux check
measured about 27 seconds with the installed extensions, versus about two seconds
without them. Extensions remain enabled, including the safety guard. The prompt
interface does not handle interactive extension dialogs.

| Command                | Shortcut             | Action                                          |
| ---------------------- | -------------------- | ----------------------------------------------- |
| `:PiAsk`               | `<Space>ap` (normal) | Ask with current buffer context                 |
| `:'<,'>PiAskSelection` | `<Space>ap` (visual) | Ask with selected lines and surrounding context |
| `:PiCancel`            | `<Space>ax` (normal) | Cancel the active request                       |
| `:PiLog`               | `<Space>al` (normal) | Open the session log                            |

Session logs are written to `stdpath("state") .. "/pi/session.log"` (normally
`~/.local/state/nvim/pi/session.log` on Termux), avoiding the unwritable `/tmp`
directory. `:PiLog` opens that same file; it may not exist before a request finishes.

This is a prompt interface, not an embedded Pi terminal or a persistent Pi chat.
It runs in Neovim's current working directory; use `:pwd` to check the project
before asking. Buffer/selection context is sent to your configured AI provider,
and Pi can edit files and run tools. Do not send sensitive buffers unintentionally.

**Save all buffers before asking and avoid editing while Pi runs.** Upstream
currently force-reloads loaded files changed on disk after a successful request,
which can discard unsaved edits. Cancellation does not undo changes already made;
review changes with Git. Context is size-limited and may be trimmed.

## Diagnostics and updates

LuaLS suppresses `undefined-doc-name` warnings for this config through `.luarc.json`.
LazyDev loads Snacks type definitions for both `Snacks` references and lowercase
`snacks` annotations; other Lua diagnostics remain enabled.
Keep `workspace.library` out of `.luarc.json`: a fixed list there overrides
LazyDev's runtime and plugin libraries, preventing plugin types from resolving.

`:checkhealth config` reports platform, paths, shell, clipboard provider selection,
parser prerequisites, and tool availability without installing tools or reading or
writing clipboard contents. Warnings describe optional capabilities, not a requirement
to install every listed tool. Use `:ConformInfo`, `:checkhealth vim.lsp`,
`:checkhealth nvim-treesitter`, and `:messages` for deeper inspection.

Update this checkout with Git, then use `:Lazy update`. Retain a copy of your local
`lazy-lock.json` before updates; restore it and run `:Lazy restore` to restore those
plugin revisions. The lockfile is intentionally ignored, so different machines can
resolve different revisions. CI retains its resolved lockfile with the logs.
Neovim, language runtimes, Mason tools, and native Termux packages have separate
update lifecycles. Re-run checks after updates.

If a Termux parser update fails with `Unversioned target triples are not supported!`,
restart Neovim and retry the affected parser. For example, run `:TSUpdate go` for
Go or `:TSUpdate tera` for Tera. Leave the working parser installed while retrying.

Native Termux builds allow up to three seconds for the compiler to report its
Android target. If the check times out, Neovim warns once per session in
`:messages` and the build continues with the existing compiler flags. Check
`:TSLog` in the same session for the full build diagnostic.

## Validation

From this repository:

```sh
stylua --check init.lua lua/ tests/
nvim --headless -u NONE -i NONE -l tests/portability.lua
nvim --headless -u NONE -i NONE -l tests/treesitter.lua
nvim --headless -u NONE -i NONE -l tests/codex_colors.lua
python scripts/check.py
```

The Codex color check uses Python PTY probes and simulated launchers; it does not
start Codex, contact a provider, or load your live LazyVim configuration.
The Tree-sitter check uses simulated subprocesses and platforms to verify scoped
build environments, plain diagnostics and unchanged calls to other programs.

The Python runner copies this config into temporary directories, isolates all four
XDG locations, and uses a sample project whose path contains spaces. It checks fresh
bootstrap, subsequent startup, lazy-loaded features, representative filetypes and
saving, shell invocation, and health reporting. It emits a synthetic `UIEnter` event
because headless Neovim does not attach a terminal UI. Logs and resolved plugin
versions are retained under ignored `.tests/results/`; temporary installations are
removed afterward. A plain `nvim --headless '+qa'` alone misses these lazy-load paths.

For a restricted-network **seeded** check, copy already installed plugins/parsers:

```sh
python scripts/check.py \
  --seed-plugins "$HOME/.local/share/nvim/lazy" \
  --seed-parsers "$HOME/.local/share/nvim/site" \
  --skip-parser-downloads \
  --output .tests/seeded
```

Use the actual data paths on your machine. This mode injects unavailable parser-build
capability and tests copied native parsers; it does **not** establish fresh-download
or parser-build success. Never copy native parsers from another OS or architecture.

GitHub Actions defines Linux and native Windows jobs for Neovim 0.11.2 and latest
stable, plus formatting checks. WSL and Android require separate native checks.
A workflow definition is not evidence that its jobs have already passed.

For each native platform, record OS/architecture, Neovim version, plugin lockfile,
and the following results:

1. Run the isolated checks above, then inspect `:checkhealth config` and `:messages`.
2. Open a real project for each language you use; verify LSP attachment, diagnostics,
   completion, formatting on save, and test/debug integrations you have installed.
3. Copy and paste multiline text between Neovim and another app. On WSL, include
   Windows interoperability; on Android, include Termux:API permissions.
4. Open the dashboard, picker/explorer, a terminal, and a snippet. Check icons,
   highlighting, keymaps, and paths containing spaces. On Windows also use backslashes.
5. Test with optional tooling absent: opening/saving must still work, health should
   explain what is missing, and JSONC comments must survive formatting.

Actual validation results for this change are recorded in [docs/validation.md](docs/validation.md).

## Shared Dots themes through Anodize

The local Anodize.nvim colorscheme reads validated published JSON from
`${XDG_STATE_HOME:-$HOME/.local/state}/dots/current/theme/palette.json`, with legacy
state fallback. The separate plugin checkout defaults to `~/repos/Anodize.nvim`;
set `ANODIZE_NVIM_DIR` before starting Neovim to use another local path. This is a
local Lazy specification, not a remote plugin installation. If it is absent, the
bridge reports the path and selects Neovim's bundled `habamax` fallback.

On the next normal start, the LazyVim colorscheme callback explicitly loads the
configured local plugin and selects `anodize`. It supports all published native
families, Pywal16, generic imported themes and themes authored by the Anodize CLI.
No CLI subprocess or downloaded theme code is needed by the reader. Without valid
published data it uses the plugin's bundled fallback; a failed reload retains the
last working palette.

The plugin watches the published state and handles focus/resume events. Use
`:DotsThemeReload` (compatibility alias), `:AnodizeReload`, or `:AnodizeStatus`.
Reloads apply only while Anodize is active. After manually selecting another
colorscheme, return explicitly with `:colorscheme anodize`; focus will not override
your selection. Optional native schemes remain declared for manual use.

Dots owns personal highlights in `lua/config/highlights/anodize.lua`: transparent
main windows, opaque floating surfaces, no terminal color assignments, 15% dimmer
inactive foregrounds, diagnostic/dashboard/picker formatting, and intentional Mocha
selected-line/comment/line-number exceptions. Other colors derive from normalized
semantic data. Native syntax rendering is replaced by Anodize's renderer, so it is
not a byte-for-byte reproduction of every native colorscheme. Lualine uses Anodize's
palette-backed theme while retaining the existing layout and mode labels.

The bufferline row, matching separators, and inactive tabs (including buffers visible in other windows) use Anodize's `dark_background`. Selected-tab backgrounds and text/diagnostic styling retain bufferline's defaults. These preferences follow theme reloads and apply only while Anodize is active. The personal `SnacksBackdrop` highlight also uses `dark_background`; Snacks versions that generate their own backdrop groups control those separately.

The dashboard header defaults to a five-second animated gradient of the theme's
info, hint, warning, error and accent colors. With Dots installed, set
`nvim.dashboard.header.mode` to `animated`, `static` or `solid`.
`nvim.dashboard.header.gradient` accepts `spectrum`, `cool`, `warm` or a JSON
array of color stops in display order. `nvim.dashboard.header.color` selects
the solid foreground and defaults to `accent`.

```sh
dots config set nvim.dashboard.header.mode static
dots config set nvim.dashboard.header.gradient '["accent", "#80c0ff"]'
```

Static and solid headers use no animation timer. With animations disabled,
the animated mode displays the usual plain Snacks header. Without Dots
preferences, the animated spectrum uses the active editor palette. Without
Anodize, it follows the editor's diagnostic and dashboard highlights, with
the normal text color as fallback. Repainting preserves animation phase,
direction and timing. Legacy
`options(opts)` and `pywal_colors()` remain data-only compatibility helpers backed
by a separate bounded raw reader; they do not activate native schemes.

When nested in Dots, `.dots/files.json` remains this repository's independent
resource catalog. Configuration changes belong to this Git repository; the
separate Anodize.nvim source and the Dots parent retain their own histories.

From the Dots parent, run `python3 -B tools/test_anodize_nvim.py`,
`python3 -B tools/test_themes.py`, and `python3 -B tools/test_theme_workflow.py`.
The tests copy public source and use disposable HOME/XDG/runtime/config roots;
they do not launch the normal LazyVim configuration. Build the Dots Anodize engine
first to exercise authored-theme publication. See [validation](docs/validation.md)
for coverage and remaining interactive checks.

The Dots catalog supplies a Windows-specific `${NVIM_CONFIG}/nvim` target, honoring XDG_CONFIG_HOME before LOCALAPPDATA. The parent checkout's explicit installer owns linking, backups and restore; ordinary Neovim startup does not install its config.

## Dots keybinding reference

`:DotsKeys` exports the current global/buffer mappings and opens the shared `dots keys` FZF browser. Buffer mappings take precedence, and unloaded plugins are not forced to load. Selection displays details without executing mappings. Dots must be installed on PATH; native Windows uses its PowerShell entry point. The bridge is implemented in `lua/util/dots_keys.lua`.
