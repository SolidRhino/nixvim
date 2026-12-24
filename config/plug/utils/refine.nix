{ lib, pkgs, ... }:
{
  config = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    extraPlugins = [
      {
        plugin = pkgs.vimUtils.buildVimPlugin {
          pname = "refine.nvim";
          version = "1.2.0";
          src = pkgs.fetchFromGitHub {
            owner = "refine-sh";
            repo = "refine.nvim";
            rev = "00f86496aabc98d4cc4c5bf60f3e47869438aa78";
            hash = "sha256-W/UlmiEVxa4CbWfQuW+xWg0WF2B9CFtNGlrFOx1UeoY=";
          };
          meta = {
            homepage = "https://github.com/refine-sh/refine.nvim";
            license = lib.licenses.mit;
            platforms = lib.platforms.darwin;
          };
        };
        optional = true;
      }
    ];

    extraConfigLua = ''
      -- Detect the app at runtime, never during the pure Nix build.
      local function refine_app_exists(path)
        return vim.fn.executable(path .. "/Contents/MacOS/Refine") == 1
      end

      local function refine_installed()
        if refine_app_exists("/Applications/Refine.app")
          or refine_app_exists(vim.fn.expand("~/Applications/Refine.app")) then
          return true
        end

        -- Ask Spotlight for nonstandard installation locations, without launching the app.
        local ok, result = pcall(function()
          return vim.system({
            "/usr/bin/mdfind", "kMDItemCFBundleIdentifier == 'com.runjuu.refine'",
          }, { text = true, timeout = 300 }):wait()
        end)
        if ok and result.code == 0 then
          for _, path in ipairs(vim.split(result.stdout or "", "\n", { trimempty = true })) do
            if refine_app_exists(path) then
              return true
            end
          end
        end
        return false
      end

      if refine_installed() then
        -- Add the optional package before Neovim sources its startup plugins.
        vim.cmd("packadd! refine.nvim")
        vim.keymap.set({ "n", "x" }, "<leader>Rc", "<Plug>(RefineCheck)", { desc = "Refine check" })
        vim.keymap.set("n", "<leader>Rs", "<Plug>(RefineShow)", { desc = "Refine show suggestion" })
        vim.keymap.set("n", "<leader>Ra", "<Plug>(RefineApply)", { desc = "Refine apply suggestion" })
        vim.keymap.set("n", "]r", "<Plug>(RefineNext)", { desc = "Refine next suggestion" })
        vim.keymap.set("n", "[r", "<Plug>(RefinePrevious)", { desc = "Refine previous suggestion" })
      end
    '';
  };
}
