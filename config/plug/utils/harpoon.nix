{ config, lib, ... }:
{
  plugins.harpoon = {
    enable = false;
    enableTelescope = true;
  };

  keymaps = lib.optionals config.plugins.harpoon.enable [
    {
      mode = "n";
      key = "<leader>ha";
      action.__raw = "function() require'harpoon':list():add() end";
      options.silent = true;
    }
    {
      mode = "n";
      key = "<C-e>";
      action.__raw = "function() require'harpoon'.ui:toggle_quick_menu(require'harpoon':list()) end";
      options.silent = true;
    }
    {
      mode = "n";
      key = "<leader>hj";
      action.__raw = "function() require'harpoon':list():select(1) end";
      options.silent = true;
    }
    {
      mode = "n";
      key = "<leader>hk";
      action.__raw = "function() require'harpoon':list():select(2) end";
      options.silent = true;
    }
    {
      mode = "n";
      key = "<leader>hl";
      action.__raw = "function() require'harpoon':list():select(3) end";
      options.silent = true;
    }
    {
      mode = "n";
      key = "<leader>hm";
      action.__raw = "function() require'harpoon':list():select(4) end";
      options.silent = true;
    }
  ];
}
