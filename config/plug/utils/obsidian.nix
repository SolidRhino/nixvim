{ config, lib, ... }:
{
  plugins.obsidian = {
    enable = true;
    autoLoad = false;
    callSetup = false;
    settings = {
      legacy_commands = false;
      workspaces = [
        {
          name = "default";
          path.__raw = "vault_path";
          strict = true;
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
    luaConfig.content = ''
      -- Resolve the configured vault at startup, not during the Nix build.
      local configured_vault = os.getenv("NIXVIM_OBSIDIAN_VAULT") or "~/Documents"
      if configured_vault ~= "" then
        local vault_path = vim.fs.normalize(configured_vault, { expand_env = false })
        if vim.fn.isdirectory(vault_path) == 1 then
          vim.cmd("packadd! ${lib.getName config.plugins.obsidian.package}")
          require("obsidian").setup(${lib.nixvim.toLuaObject config.plugins.obsidian.settings})
        end
      end
    '';
  };
}
