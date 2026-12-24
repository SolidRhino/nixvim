{ config, lib, ... }:
{
  # Nvim 0.13 no longer guarantees the old netrw autocommand group exists.
  # mini.files 0.18 clears it during setup and VimEnter.
  globals.loaded_nvim_dir_plugin = 1;
  extraConfigLuaPre = ''
    vim.api.nvim_create_augroup("FileExplorer", { clear = false })
  '';

  plugins.mini.modules.files = {
    content = {
      filter.__raw = ''
        function(entry)
          return entry.name ~= '.git' and entry.name ~= '.direnv' and entry.name ~= '.envrc' and entry.name ~= '.gitlab' and entry.name ~= '.github'
        end'';
    };
    windows = {
      preview = true;
      width_preview = 100;
    };
  };
  keymaps = lib.mkIf (config.plugins.mini.enable && lib.hasAttr "files" config.plugins.mini.modules) [
    {
      mode = "n";
      key = "-";
      action = ":lua  MiniFiles.open(vim.api.nvim_buf_get_name(0))<CR>";
      options = {
        desc = "Open file explorer cwd";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "_";
      action = ":lua  MiniFiles.open()<CR>";
      options = {
        desc = "Open file explorer";
        silent = true;
      };
    }
  ];

}
