{ config, lib, ... }:
let
  enabled = builtins.elem config.assistant [
    "codecompanion"
    "both"
  ];
in
{
  plugins.codecompanion = {
    enable = enabled;
    settings.interactions = {
      chat.adapter = "anthropic";
      inline.adapter = "anthropic";
    };
  };
  keymaps = lib.mkIf enabled [
    {
      key = "<leader>ac";
      action = "<cmd>CodeCompanionChat Toggle<CR>";
      mode = "n";
      options = {
        silent = true;
        desc = "Toggle CodeCompanion";
      };
    }
    {
      key = "<leader>af";
      action = "<cmd>CodeCompanionActions<CR>";
      mode = [
        "n"
        "x"
      ];
      options = {
        silent = true;
        desc = "CodeCompanion Actions";
      };
    }
  ];
}
