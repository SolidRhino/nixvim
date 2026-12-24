{
  plugins.obsidian = {
    enable = true;
    settings = {
      legacy_commands = false;
      workspaces = [
        {
          name = "default";
          path = "~/Documents";
        }
      ];
      callbacks.enter_note.__raw = ''
        function()
          vim.keymap.set("n", "<leader>ch", "<cmd>Obsidian toggle_checkbox<cr>", {
            buffer = true,
            desc = "Toggle Obsidian checkbox",
          })
        end
      '';
    };
  };
}
