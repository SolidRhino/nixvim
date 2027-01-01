# Nixvim

Declarative Neovim configuration built with [Nixvim](https://github.com/nix-community/nixvim), using pinned Nix flake inputs for Apple Silicon macOS and Linux.

[![Validate Nix Flake](https://github.com/SolidRhino/nixvim/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/SolidRhino/nixvim/actions/workflows/check.yml)

![Nixvim with Catppuccin Frappé, Telescope file search, and a live Nix configuration preview](docs/screenshots/nixvim.png)

## Quick start

Requires Nix with `nix-command` and `flakes` enabled, a true-color terminal and preferably a [Nerd Font](https://www.nerdfonts.com/). Supported systems: `aarch64-darwin`, `aarch64-linux` and `x86_64-linux`.

```sh
nix run github:SolidRhino/nixvim -- .
nix run github:SolidRhino/nixvim -- path/to/file
```

To customize and test locally:

```sh
git clone https://github.com/SolidRhino/nixvim.git
cd nixvim
nix run . -- flake.nix
```

Optional standalone installation: `nix profile install github:SolidRhino/nixvim`. Use `nix profile upgrade <name>` to update, or `nix profile remove <name>` to uninstall (find the name with `nix profile list`). If another Neovim package is installed, prefer `nix run` to avoid a binary name conflict.

### Declarative installation

Add to the consuming flake's inputs and pass `inputs` to the appropriate module:

```nix
inputs.nixvim.url = "github:SolidRhino/nixvim";
```

In Home Manager (also on macOS):

```nix
{ inputs, pkgs, ... }:
{
  home.packages = [ inputs.nixvim.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
```

For NixOS or nix-darwin system-wide installation, use `environment.systemPackages` instead. The package already provides `nvim`; do not install another Neovim alongside it. Update the consuming flake's lockfile to advance its pinned version. The standalone package can be customized with its `extend` method (see [Configuration](#configuration)).

## Features

- **Readable UI:** Catppuccin Frappé by default, alternative Base16 palettes, high-contrast comments, selections and line numbers. The current line shows its absolute number; surrounding lines show relative numbers.
- **Completion and navigation:** Blink.cmp, LuaSnip, LSP, Telescope, mini.files, Grapple, Bufferline and smart splits. Snacks handles text prompts with session-only history; Telescope handles selection.
- **Editing:** Treesitter, text objects, folding, persistent undo, native commenting, mini.surround, formatting and diagnostics.
- **Git:** LazyGit, inline blame and mini.diff gutter indicators.
- **Languages:** Nix, JavaScript/TypeScript, React, Svelte, HTML/CSS/Tailwind, PHP/Laravel/Blade, Python, Go, Lua, Docker/Compose, YAML/JSON, shell, Markdown, TeX, Terraform/HCL and Liquidsoap. Dutch and English spellchecking in Markdown and TeX, including offline Dutch dictionaries.
- **Optional AI:** GitHub Copilot and CodeCompanion (disabled by default); local Refine grammar suggestions on macOS when installed.

Language servers fall back to pinned packages on `PATH`, letting `direnv`, `devenv` and project shells provide their own versions. Formatting uses Conform; linting uses nvim-lint. See the [language servers](config/plug/lsp/lsp.nix), [formatters](config/plug/lsp/conform.nix) and [linters](config/plug/lsp/lint.nix) for the exact tools. Intelephense is the only explicitly allowed unfree Nix package.

Project-specific tools: install Laravel Pint with Composer (usually `vendor/bin/pint`, not nixpkgs' unrelated `pint`), the Svelte Prettier plugin and `typescript-svelte-plugin` if needed, or `liquidsoap-prettier` for Liquidsoap.

## Everyday shortcuts

Space is the leader key. Mini.clue displays available key sequences; `<leader>sk` searches the full mapping list.

| Shortcut | Action |
| --- | --- |
| `<leader><Space>` / `<leader>fr` | Find project files / search project text |
| `<leader>ff` / `<leader>fg` / `<C-p>` | Find files from current file's directory / recent files / Git-tracked files |
| `-` / `_` | Open file browser at current file / working directory |
| `<leader>gg` | Open LazyGit |
| `<leader>cf` | Format current file or selection |
| `gd` / `gr` / `K` | Definition / references / hover documentation |
| `<leader>cr` / `<leader>ca` | Rename symbol / code action |
| `<leader>cw` / `<leader>cx` / `<leader>cX` | Symbols / workspace diagnostics / buffer diagnostics |
| `[d` / `]d` | Previous / next diagnostic |
| `<Tab>` / `<S-Tab>` | Cycle buffers (normal mode) / completion (insert mode) |
| `<C-h/j/k/l>` | Navigate splits |
| `gc` / `gcc` | Toggle comments |
| `[s` / `]s` / `z=` | Previous / next misspelling / spelling suggestions |

## Configuration

The default theme is `"catppuccin-frappe"`. Supported alternative themes are listed in [`config/default.nix`](config/default.nix). Override the theme from a consuming flake without modifying this repository:

```nix
home.packages = [
  (inputs.nixvim.packages.${pkgs.stdenv.hostPlatform.system}.default.extend {
    theme = "catppuccin-latte";
  })
];
```

The `assistant` option can also be set in `extend` (`"none"`, `"copilot"`, `"codecompanion"`, `"both"`). Copilot requires sign-in; CodeCompanion uses Anthropic when enabled. Supply credentials through the environment or a secret manager, never Git.

| Location | Purpose |
| --- | --- |
| [`flake.nix`](flake.nix), [`flake.lock`](flake.lock) | Supported systems, package, dependencies and checks |
| [`config/`](config/) | Editor options, imports, mappings, highlights and filetype behavior |
| [`config/colors/`](config/colors/) | Base16 color palettes |
| [`config/plug/`](config/plug/) | Plugin modules grouped by purpose |
| [`tests/`](tests/) | Headless editor and workflow policy tests |

### Private editing

Neovim automatically uses a separate, plugin-free startup mode when any file passed on the command line has a recognized sensitive name: `.env`, `.env.*`, `*.env`, `*.env.*`, standard SSH private key names, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.agekey`, or `age/keys.txt` (including sensitive names along symlink chains; unresolved or looping links also select private mode). Open an arbitrary sensitive file explicitly in private mode:

```sh
nvim .env
NIXVIM_PRIVATE=1 nvim sensitive.yaml
SOPS_EDITOR='env NIXVIM_PRIVATE=1 nvim' sops edit secrets.yaml
```

For permanent SOPS integration, set `SOPS_EDITOR` to `env NIXVIM_PRIVATE=1 nvim` in your environment; SOPS uses arbitrary decrypted temporary filenames, so filename matching alone is not sufficient. Normal `EDITOR` and `VISUAL` can remain `nvim`.

Private mode disables persistent undo, swap, backup files, ShaDa (including registers and history), command/search history, system clipboard integration, modelines, project configuration and all third-party plugins before reading files. Normal in-memory undo remains available. The statusline shows `[Private]`. Direct reads, `:saveas`, writes and appends to recognized sensitive paths from an already running normal editor are refused; exit and open the file in a fresh private process instead. A buffer-only rename (`:file`) may still change its displayed name, but a subsequent disk write to the sensitive destination is refused. Normal files opened in normal processes retain their usual configuration and persistent undo.

Use private mode **before** reading, previewing, searching or entering secrets, especially for files with arbitrary names and decrypted text. Data already entered in a normal editor cannot be retroactively protected. This is not a sandbox: external commands, normal-process plugin previews, manually requested exports, terminal scrollback and OS-level backups/swap are outside its scope. It does not erase existing undo, session or history files from earlier editor versions.

### Obsidian (optional vault)

Obsidian note commands and checkbox mappings are enabled when the configured vault directory exists. The default is `~/Documents`; set the `NIXVIM_OBSIDIAN_VAULT` environment variable to an existing absolute or home-relative directory (for example, `~/Notes`) before starting Neovim to use a different vault. An empty value disables the integration. A missing directory is left untouched, and normal Markdown editing and spellchecking remain available.

### Refine (optional, macOS only)

Install [Refine](https://refine.sh/) separately (macOS 14+, Refine 1.35+), for example with `brew install --cask refine`, configure a local model and restart Neovim. The pinned [Refine.nvim](https://github.com/refine-sh/refine.nvim) plugin loads only if the macOS app is detected at startup. It is not loaded on Linux and does not automatically install the app, download models or launch Refine. Supported prose checks require Refine to be running; terminal focus requirements apply.

Use `<leader>Rc` to check a buffer or selection, `<leader>Rs` to show a suggestion, `<leader>Ra` to apply it, and `[r` / `]r` to navigate suggestions. Troubleshoot with `:RefineStatus` or `:checkhealth refine`.

## Maintenance

```sh
nix fmt
nix flake check --all-systems --no-build --no-update-lock-file
nix flake check --no-update-lock-file
python3 -B -m unittest discover -s tests -p 'test_*.py'

# Build and test the actual editor with isolated user state.
nvim_path=$(nix build .#default --no-update-lock-file --no-link --print-out-paths)
state=$(mktemp -d)
mkdir -p "$state/home"
unset NIXVIM_OBSIDIAN_VAULT
HOME="$state/home" XDG_CONFIG_HOME="$state/config" XDG_DATA_HOME="$state/data" \
  XDG_STATE_HOME="$state/state" XDG_CACHE_HOME="$state/cache" NIXVIM_EXPECT_OBSIDIAN=0 \
  "$nvim_path/bin/nvim" --headless -i NONE -n '+lua dofile("tests/obsidian.lua")' '+qa!'
mkdir -p "$state/home/Documents"
HOME="$state/home" XDG_CONFIG_HOME="$state/config" XDG_DATA_HOME="$state/data" \
  XDG_STATE_HOME="$state/state" XDG_CACHE_HOME="$state/cache" \
  "$nvim_path/bin/nvim" --headless -i NONE -n '+lua dofile("tests/smoke.lua")' '+qa!'
bash tests/privacy.sh "$nvim_path/bin/nvim"
```

Run the shell snippet in a POSIX-compatible shell, such as Bash. See [AGENTS.md](AGENTS.md) for change-specific validation and CI invariants.

The [validation workflow](.github/workflows/check.yml) builds and smoke-tests the editor natively on all three supported systems. The [daily update workflow](.github/workflows/update.yml) proposes lockfile updates and advances to the latest stable Refine release, never its main branch, prereleases or an older version. Before uploading a candidate patch or opening an update PR, the read-only preparation job scans the staged flake changes for secrets using Gitleaks and immutable default rules from the previous pinned lockfile. Resolver and scanner diagnostics are kept out of public logs and artifacts; a failed scan blocks publication. Only the exact validated PR commit can be fast-forwarded to main. The [hourly retry workflow](.github/workflows/retry-macos.yml) retries confirmed runner-capacity failures, not real build errors (up to three retries). [Dependabot](.github/dependabot.yml) checks GitHub Actions updates weekly.

## Credits and contributions

Based on [Elyth's Nixvim configuration](https://github.com/elythh/nixvim); thanks to [yavko](https://github.com/yavko) for the original logo and the [Nixvim](https://nix-community.github.io/nixvim/) contributors. This repository does not currently declare a license; upstream components retain their own licenses. For reuse, verify applicable permissions rather than assuming a public repository grants a license.

For contributions, open a focused issue or pull request and follow [AGENTS.md](AGENTS.md).
