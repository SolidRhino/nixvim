let
  prettier = {
    __unkeyed-1 = "prettierd";
    __unkeyed-2 = "prettier";
    stop_after_first = true;
  };
in
{
  plugins.conform-nvim = {
    enable = true;
    autoInstall.enable = true;
    # This formatter is project-specific and is not provided by nixpkgs.
    autoInstall.overrides."liquidsoap-prettier" = null;
    settings = {
      default_format_opts.lsp_format = "fallback";
      format_on_save.timeout_ms = 2000;
      notify_on_error = true;
      formatters."liquidsoap-prettier".command = "liquidsoap-prettier";
      formatters_by_ft = {
        liquidsoap = [ "liquidsoap-prettier" ];
        html = prettier;
        css = prettier;
        javascript = prettier;
        javascriptreact = prettier;
        typescript = prettier;
        typescriptreact = prettier;
        python = [ "black" ];
        lua = [ "stylua" ];
        nix = [ "nixfmt" ];
        markdown = prettier;
        yaml = [ "yamlfmt" ];
        terragrunt = [ "hclfmt" ];
      };
    };
  };
  keymaps = [
    {
      mode = [
        "n"
        "x"
      ];
      key = "<leader>cf";
      action.__raw = ''
        function()
          require("conform").format({ async = true })
        end
      '';
      options = {
        silent = true;
        desc = "Format";
      };
    }
  ];
}
