{
  config,
  lib,
  pkgs,
  ...
}:
{
  extraPlugins = with pkgs.vimPlugins; [
    blink-emoji-nvim
    blink-ripgrep-nvim
  ];
  extraPackages = [ pkgs.ripgrep ];

  plugins = {
    blink-cmp-git.enable = true;
    blink-cmp = {
      enable = true;
      setupLspCapabilities = false;
      settings = {
        keymap = {
          preset = "default";
          "<Tab>" = [
            "select_next"
            "snippet_forward"
            "fallback"
          ];
          "<S-Tab>" = [
            "select_prev"
            "snippet_backward"
            "fallback"
          ];
          "<C-j>" = [
            "select_next"
            "fallback"
          ];
          "<C-k>" = [
            "select_prev"
            "fallback"
          ];
          "<CR>" = [
            "accept"
            "fallback"
          ];
          "<S-CR>" = [
            "select_and_accept"
            "fallback"
          ];
        };
        snippets.preset = "luasnip";
        appearance.nerd_font_variant = "normal";
        completion = {
          list = {
            max_items = 30;
            selection = {
              preselect = false;
              auto_insert = false;
            };
          };
          menu.border = "solid";
          documentation = {
            auto_show = true;
            window.border = "solid";
          };
          ghost_text.enabled = true;
        };
        signature.enabled = true;
        sources = {
          default = [
            "lsp"
            "path"
            "snippets"
            "buffer"
            "emoji"
            "ripgrep"
          ]
          ++ lib.optional config.plugins.blink-cmp-copilot.enable "copilot";
          per_filetype.gitcommit = [
            "git"
            "buffer"
            "path"
          ];
          providers = {
            emoji = {
              module = "blink-emoji";
              name = "Emoji";
              score_offset = -5;
            };
            ripgrep = {
              module = "blink-ripgrep";
              name = "Ripgrep";
              min_keyword_length = 3;
              score_offset = -5;
            };
            git = {
              module = "blink-cmp-git";
              name = "Git";
            };
          }
          // lib.optionalAttrs config.plugins.blink-cmp-copilot.enable {
            copilot = {
              module = "blink-cmp-copilot";
              name = "Copilot";
              async = true;
              score_offset = 100;
            };
          };
        };
        cmdline = {
          enabled = true;
          completion.menu.auto_show = true;
        };
      };
    };
  };
}
