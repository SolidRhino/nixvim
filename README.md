# Nixvim

A standalone declarative Neovim configuration for Apple Silicon macOS and Linux.

## Run and test

```sh
nix run . -- path/to/file
nix build .#default
nix flake check --all-systems --no-build
./result/bin/nvim --headless -i NONE -n '+lua dofile("tests/smoke.lua")' '+qa!'
```

The configuration is split by functionality under `config/plug`, with shared
settings and mappings in `config/sets.nix` and `config/keys.nix`. Nixvim and
nixpkgs versions are locked by `flake.lock`; the editor uses the same configuration
on each supported platform.

## Languages and tools

- Nix: nixd, nixfmt, statix, deadnix.
- Svelte/TypeScript: Svelte, TypeScript, HTML, CSS and Tailwind language servers;
  Prettier/Prettierd. Install the project's preferred Svelte Prettier plugin and,
  for cross-file Svelte type information, `typescript-svelte-plugin` as needed.
- PHP/Laravel: Intelephense (the only allowed unfree package), Blade highlighting
  and Blade Formatter; Conform looks for the project's `vendor/bin/pint`.
  Install Pint in the project using Composer, not the unrelated nixpkgs `pint`.
- Python: Pyright and Ruff; shell: Bash language server, ShellCheck and shfmt;
  Docker, Compose, YAML and JSON language servers and integration with SchemaStore.
- Existing Go, Lua, Markdown, Terraform and Liquidsoap support is retained.
  A project providing `liquidsoap-prettier` can use it for formatting.

Language server packages are fallbacks on `PATH`, so a devshell loaded by
`direnv`/`devenv` can supply project-specific versions. Autoformat uses Conform;
project-local Prettier and Pint are preferred by their formatter definitions.

Dutch and English spell checking is enabled in Markdown and TeX files; the Dutch
spell files are bundled using fixed-output downloads, so no download on first use
is required.

## Notable mappings

| Shortcut | Action |
| --- | --- |
| `<leader>cf` | Format (normal or selected range) |
| `<leader>cw` | Document symbols / outline |
| `<leader>cx` / `<leader>cX` | Workspace / buffer diagnostics |
| `[d` / `]d` | Previous / next diagnostic |
| `<leader>xa` / `<leader>xA` | Swap next / previous parameter |
| `<leader>df` / `<leader>dF` | Peek definition |
| `<Tab>` / `<S-Tab>` | Cycle buffers in normal mode, completion in insert mode |
| `gc` / `gcc` | Native Neovim commenting |

AI is opt-in. Set `assistant` in `config/default.nix` to `copilot`,
`codecompanion`, or `both`; its default is `none`. CodeCompanion uses Anthropic
when enabled and reads credentials from the environment, not this repository.

## Updates

The daily lockfile workflow opens a PR when inputs change and calls the same
Linux/Apple Silicon build and headless tests as ordinary pull requests. It merges
only the exact commit that passed the checks; a failed check leaves the PR open.
