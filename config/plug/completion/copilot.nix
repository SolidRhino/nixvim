{ config, ... }:
let
  enabled = builtins.elem config.assistant [
    "copilot"
    "both"
  ];
in
{
  plugins.blink-cmp-copilot.enable = enabled;
  plugins.copilot-lua = {
    enable = enabled;
    settings = {
      suggestion.enabled = false;
      panel.enabled = false;
    };
  };
}
