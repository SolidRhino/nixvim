{ config, ... }:
let
  enabled = builtins.elem config.assistant [
    "copilot"
    "both"
  ];
in
{
  plugins.copilot-cmp.enable = enabled;
  plugins.copilot-lua = {
    enable = enabled;
    settings = {
      suggestion.enabled = false;
      panel.enabled = false;
    };
  };
}
