{ pkgs, nvim }:
let
  latte = nvim.extend { theme = "catppuccin-latte"; };
  edge = nvim.extend { theme = "edge-dark"; };
  edgeColors = import ../config/colors/edge-dark.nix { };
in
assert nvim.config.theme == "catppuccin-frappe";
assert
  nvim.config.colorschemes.base16.colorscheme == import ../config/colors/catppuccin-frappe.nix { };
assert latte.config.theme == "catppuccin-latte";
assert
  latte.config.colorschemes.base16.colorscheme == import ../config/colors/catppuccin-latte.nix { };
# Edge Dark's base01 is a muted text shade, not a popup surface.
assert edge.config.highlight.NoiceCmdlinePopup.bg == edgeColors.base03;
assert edge.config.highlight.Pmenu.bg == edgeColors.base03;
assert edge.config.highlight.TelescopePromptNormal.bg == edgeColors.base03;
assert edge.config.plugins.bufferline.settings.highlights.buffer_selected.bg == edgeColors.base03;
assert edge.config.plugins.bufferline.settings.highlights.modified_selected.bg == edgeColors.base03;
pkgs.runCommand "nixvim-theme-override-check" { } ''
  touch "$out"
''
