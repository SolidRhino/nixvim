{ pkgs, ... }:
{
  plugins.snacks = {
    enable = true;
    # Dressing retained input history only for the current session. Snacks
    # currently always persists it, so keep input history in memory only.
    # Exact replacements deliberately fail if a dependency update changes
    # these internals; remove the patch when upstream provides this option.
    package = pkgs.vimPlugins.snacks-nvim.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace lua/snacks/picker/util/history.lua \
          --replace-fail $'---@field path string\n' $'---@field path string?\n' \
          --replace-fail '  self.path = vim.fn.stdpath("data") .. "/snacks/" .. name .. ".history"' \
            '  self.path = name ~= "input" and (vim.fn.stdpath("data") .. "/snacks/" .. name .. ".history") or nil'
        substituteInPlace lua/snacks/picker/util/kv.lua \
          --replace-fail $'---@field path string\n' $'---@field path string?\n' \
          --replace-fail $'---@param path string\n' $'---@param path string?\n' \
          --replace-fail '  local fd = io.open(path, "rb")' '  local fd = path and io.open(path, "rb")' \
          --replace-fail $'function M:close()\n' $'function M:close()\n  if not self.path then\n    return\n  end\n'
      '';
    });
    settings = {
      # Telescope's ui-select extension remains responsible for vim.ui.select.
      input = {
        enabled = true;
        icon_pos = false;
        win = {
          relative = "win";
          # Center the one-line prompt (including its border) in the parent window.
          row.__raw = "function(win) return math.max(0, math.floor((win:parent_size().height - 1) / 2) - 1) end";
          width = 40;
          border = "rounded";
          title_pos = "left";
        };
      };
    };
  };
}
