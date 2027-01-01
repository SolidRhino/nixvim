{ lib, ... }:
let
  mapLsp = key: action: desc: {
    inherit key;
    mode = "n";
    lspBufAction = action;
    options = {
      inherit desc;
      silent = true;
    };
  };
  mapDiagnostic = key: count: desc: {
    inherit key;
    mode = "n";
    action.__raw = ''
      function()
        vim.diagnostic.jump({
          count = ${toString count},
          on_jump = function(_, bufnr)
            vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
          end,
        })
      end
    '';
    options.desc = desc;
  };
in
{
  plugins.lspconfig.enable = true;
  lsp = {
    inlayHints.enable = true;
    servers =
      lib.genAttrs
        [
          "bashls"
          "cssls"
          "docker_compose_language_service"
          "dockerls"
          "gopls"
          "html"
          "intelephense"
          "jsonls"
          "lua_ls"
          "marksman"
          "nixd"
          "pyright"
          "svelte"
          "tailwindcss"
          "terraformls"
          "ts_ls"
          "yamlls"
        ]
        (_: {
          enable = true;
          # Prefer versions supplied by direnv/devenv or project shells.
          packageFallback = true;
        })
      // {
        "*".config.capabilities.__raw = "require('blink.cmp').get_lsp_capabilities()";
      };

    keymaps = [
      (mapLsp "gd" "definition" "Goto definition")
      (mapLsp "gr" "references" "Goto references")
      (mapLsp "gD" "declaration" "Goto declaration")
      (mapLsp "gI" "implementation" "Goto implementation")
      (mapLsp "gT" "type_definition" "Goto type definition")
      (mapLsp "K" "hover" "Hover documentation")
      (mapLsp "<leader>cr" "rename" "Rename symbol")
      (mapLsp "<leader>ca" "code_action" "Code action")
    ];
  };
  keymaps = [
    (mapDiagnostic "[d" (-1) "Previous diagnostic")
    (mapDiagnostic "]d" 1 "Next diagnostic")
    {
      key = "<leader>cd";
      action.__raw = "vim.diagnostic.open_float";
      options.desc = "Line diagnostics";
    }
  ];
}
