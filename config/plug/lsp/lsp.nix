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
in
{
  plugins.lspconfig.enable = true;
  lsp = {
    inlayHints.enable = true;
    servers = {
      "*".config.capabilities.__raw = "require('blink.cmp').get_lsp_capabilities()";
      html.enable = true;
      lua_ls.enable = true;
      nixd.enable = true;
      marksman.enable = true;
      pyright.enable = true;
      gopls.enable = true;
      terraformls.enable = true;
      yamlls.enable = true;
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
    {
      key = "[d";
      action.__raw = "function() vim.diagnostic.jump({ count = -1, float = true }) end";
      options.desc = "Previous diagnostic";
    }
    {
      key = "]d";
      action.__raw = "function() vim.diagnostic.jump({ count = 1, float = true }) end";
      options.desc = "Next diagnostic";
    }
    {
      key = "<leader>cd";
      action.__raw = "vim.diagnostic.open_float";
      options.desc = "Line diagnostics";
    }
  ];
}
