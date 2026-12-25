{ config, lib, ... }:
{
  # mini.files owns directory browsing. It clears the netrw FileExplorer
  # group (0.18+) and the built-in dir.lua group on Neovim 0.13 (0.19+).
  # The latter never exists when dir.lua is disabled, so create the empty
  # compatibility group before setup rather than letting :autocmd! set E216.
  globals.loaded_nvim_dir_plugin = 1;
  extraConfigLuaPre = ''
    vim.api.nvim_create_augroup("FileExplorer", { clear = false })
    if vim.fn.has("nvim-0.13") == 1 then
      vim.api.nvim_create_augroup("nvim.dir", { clear = false })
    end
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
