# Nixvim

A personal, fully declarative Neovim configuration built with [Nixvim](https://github.com/nix-community/nixvim), [Nix Flakes](https://nixos.wiki/wiki/Flakes), and nixpkgs-unstable. One configuration for Apple Silicon macOS and Linux, with pinned dependencies, modern language tooling, and a keyboard-driven workflow.

[![Validate Nix Flake](https://github.com/SolidRhino/nixvim/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/SolidRhino/nixvim/actions/workflows/check.yml)

![Nixvim with Catppuccin Frappé, Telescope file search, and a live Nix configuration preview](docs/screenshots/nixvim.png)

## Features

- **Catppuccin Frappé** by default, with a choice of Base16 color schemes.
- **Readability:** clearer current-line and selection highlights, high-contrast comments and line numbers, and an absolute current line number alongside relative motions.
- **Completion:** Blink.cmp, LuaSnip, LSP, filesystem paths, buffer words, Git and optional Copilot.
- **Navigation:** Telescope, mini.files, Grapple, Bufferline and smart splits. Snacks Input handles text prompts (session-only history); Telescope handles selection.
- **Editing:** Treesitter, text objects, folding, persistent undo, native commenting and mini.surround.
- **Code intelligence:** native Neovim LSP, Trouble diagnostics, Conform formatting, nvim-lint and LazyGit.
- **Spelling:** Dutch and English dictionaries for Markdown and TeX, including offline Dutch spelling files.
- **AI (optional):** GitHub Copilot and CodeCompanion; disabled by default. Local grammar and fluency suggestions through Refine on macOS, if the app is installed.
- **Reproducible:** packages, plugins, and language servers are pinned in `flake.lock`. Updates are tested before automatic merging.

## Quick start

### Requirements

- Nix with flakes and the `nix-command` experimental feature enabled.
- A terminal capable of true color; a [Nerd Font](https://www.nerdfonts.com/) is recommended for the icons.

Supported platforms: `aarch64-darwin` (Apple Silicon), `x86_64-linux`, and `aarch64-linux`.

Try it without cloning or installing it into your profile:

```sh
nix run github:SolidRhino/nixvim -- .
```

Open a specific file:

```sh
nix run github:SolidRhino/nixvim -- path/to/file
```

### Clone and customize

```sh
git clone https://github.com/SolidRhino/nixvim.git
cd nixvim
nix run . -- flake.nix
```

Build the editor without installing it:

```sh
nix build .#default
./result/bin/nvim
```

Optionally install the flake into your user Nix profile:

```sh
nix profile install github:SolidRhino/nixvim
```

If you already have another Neovim package in your profile, use `nix run` instead to avoid a binary name conflict. To remove an installed profile entry, use `nix profile list` and `nix profile remove <name>`.

## Language support

| Language / ecosystem | Language server | Formatting and linting |
| --- | --- | --- |
| Nix | nixd | nixfmt, statix, deadnix |
| JavaScript, TypeScript, React | ts_ls | Prettierd / Prettier |
| Svelte | Svelte LSP, ts_ls | Prettierd / Prettier |
| HTML, CSS, Tailwind CSS | HTML, CSS, Tailwind CSS LSP | Prettierd / Prettier |
| PHP / Laravel / Blade | Intelephense | Composer-local Pint, Blade Formatter |
| Python | Pyright | Ruff |
| Go | gopls | LSP formatting |
| Lua | lua_ls | StyLua |
| Docker / Compose | Dockerfile and Compose language servers | Hadolint, yamllint |
| YAML / JSON | yamlls, jsonls, SchemaStore | yamlfmt, yamllint, Prettier |
| Shell | bashls | shfmt, ShellCheck |
| Markdown / TeX | Marksman (Markdown) | Prettier (Markdown), Dutch and English spelling |
| Terraform / HCL | terraformls | hclfmt / Terragrunt formatter |
| Liquidsoap | Treesitter highlighting | Project-provided liquidsoap-prettier |

Language servers are supplied as fallbacks on `PATH`, so tools provided by `direnv`, `devenv`, or a project shell can take precedence. Conform is the single formatting entry point and prefers project-local Prettier and Pint.

**Project-specific setup:**

- For Svelte, install the project's preferred Svelte Prettier plugin and, when needed, `typescript-svelte-plugin` for cross-file type information.
- For Laravel, install Pint with Composer in the project (usually `vendor/bin/pint`). The unrelated nixpkgs package named `pint` is not used.
- Intelephense is the only explicitly allowed unfree Nix package.

## Keybindings

The leader key is **Space**. Mini.clue displays available key sequences; use `<leader>sk` to search the complete mapping list.

| Shortcut | Action |
| --- | --- |
| `<leader><Space>` | Find project files |
| `<leader>fr` | Search project text |
| `<leader>ff` | Find files from the current file's directory |
| `<leader>fg` | Recently opened files |
| `<C-p>` | Find Git-tracked files |
| `-` / `_` | Open mini.files at the current file / working directory |
| `<leader>gg` | Open LazyGit |
| `<leader>cf` | Format current file or selected range |
| `gd` / `gr` | Go to definition / references |
| `K` | Hover documentation |
| `<leader>cr` / `<leader>ca` | Rename symbol / code action |
| `<leader>cw` | Document symbols / outline |
| `<leader>cx` / `<leader>cX` | Workspace / buffer diagnostics |
| `[d` / `]d` | Previous / next diagnostic |
| `<leader>df` / `<leader>dF` | Peek definition |
| `<leader>xa` / `<leader>xA` | Swap next / previous parameter |
| `<Tab>` / `<S-Tab>` | Cycle buffers (normal mode) / completion (insert mode) |
| `<C-h/j/k/l>` | Navigate between splits |
| `gc` / `gcc` | Native Neovim commenting |
| `[s` / `]s` | Previous / next misspelled word |
| `z=` | Spelling suggestions |
| `<leader>ch` | Toggle checkbox in an Obsidian note |

## Personalizing the editor

The main entry point is [`config/default.nix`](config/default.nix). Set the desired theme or enable an AI assistant inside its existing `config` block:

```nix
config = {
  theme = "catppuccin-frappe";
  assistant = "none";
  # "copilot", "codecompanion", and "both" are also available.
  # Keep the existing extraConfigLua settings here.
};
```

Copilot requires its own sign-in. CodeCompanion uses Anthropic when enabled; provide its API key through your environment (for example via your existing secret manager). Do not commit credentials.

### Refine (optional, macOS only)

[Refine.nvim](https://github.com/refine-sh/refine.nvim) is bundled as an optional plugin on macOS. It activates at Neovim startup only when the Refine app is installed (in Applications, your user Applications folder, or discoverable through Spotlight). Linux and Macs without Refine do not load the plugin or its mappings. There is no separate Nix profile, automatic app installation, or model download. The plugin source is pinned to a published stable release in `flake.lock`; the daily update workflow selects GitHub’s latest stable release, never `main` or prereleases.

Install Refine separately (macOS 14+, Refine 1.35+), for example with `brew install --cask refine`, set up a local model in the app, and restart Neovim. The plugin checks supported prose buffers while Refine is running; terminal focus requirements apply. Use `:RefineStatus` or `:checkhealth refine` for troubleshooting.

| Shortcut | Action |
| --- | --- |
| `<leader>Rc` | Check buffer or visual selection |
| `<leader>Rs` | Show suggestion |
| `<leader>Ra` | Apply suggestion |
| `[r` / `]r` | Previous / next suggestion |

Configuration layout:

```text
flake.nix              # Packages, supported systems and checks
flake.lock             # Pinned dependency versions
config/
  default.nix          # Imports, theme and assistant options
  sets.nix             # Editor behavior and platform clipboard
  keys.nix             # General keybindings
  autocommands.nix     # Filetype behavior and spelling
  colors/              # Base16 palettes
  plug/
    completion/        # Completion and AI
    lsp/               # Language servers, formatting and linting
    git/               # Git tools
    mini/              # mini.nvim modules
    treesitter/        # Parsers and text objects
    ui/                # Navigation and interface
    utils/             # Editing utilities
tests/smoke.lua        # Actual wrapped-editor runtime test
```

## Maintenance

Format the Nix configuration and evaluate every supported platform:

```sh
nix fmt
nix flake check --all-systems --no-build
nix flake check
```

Build and run the headless smoke test:

```sh
nix build .#default
./result/bin/nvim --headless -i NONE -n '+lua dofile("tests/smoke.lua")' '+qa!'
```

The daily [lockfile update workflow](.github/workflows/update.yml) opens a pull request when inputs change, including when a new stable Refine release is published. It runs the same native x86_64 Linux, ARM64 Linux and Apple Silicon macOS builds and Neovim runtime checks as ordinary PRs. Only the exact PR commit and tree with all three native build attestations are automatically published. Preparation runs with read-only permissions. An atomic, non-force fast-forward push advances main to the tested single commit and deletes the update branch only if it still points at that commit. GitHub detects the PR commit on main as an indirect merge; a changed base, changed head, or failed check leaves the PR for a fresh update or manual review. No untested squash or rebase is performed. Keep main protected against force-pushes and deletion: together with the single-parent check this makes a concurrent base change fail closed. If the server refuses an atomic push, automatic publication fails rather than falling back to separate pushes. The [hourly retry workflow](.github/workflows/retry-macos.yml) retries a macOS job only when GitHub explicitly reports that the runner was not acquired, both Linux builds passed, the target is still current, and at least an hour has passed. It makes at most three retries per run, and skips manual cancellations, real build failures and unknown errors. Ordinary main and same-repository PR checks also qualify; automated updates are merged only by the original update workflow.

Built with [Nixvim](https://nix-community.github.io/nixvim/) and the open-source Neovim ecosystem.
