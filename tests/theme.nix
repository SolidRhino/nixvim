{ pkgs, nvim }:
let
  latte = nvim.extend { theme = "catppuccin-latte"; };
in
assert nvim.config.theme == "catppuccin-frappe";
assert
  nvim.config.colorschemes.base16.colorscheme == import ../config/colors/catppuccin-frappe.nix { };
assert latte.config.theme == "catppuccin-latte";
assert
  latte.config.colorschemes.base16.colorscheme == import ../config/colors/catppuccin-latte.nix { };
pkgs.runCommand "nixvim-theme-override-check" { } ''
  touch "$out"
''
