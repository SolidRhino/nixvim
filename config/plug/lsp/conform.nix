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
    autoInstall.overrides = {
      "liquidsoap-prettier" = null;
      # Laravel Pint is project-local; nixpkgs' `pint` is a different program.
      pint = null;
    };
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
        svelte = prettier;
        json = prettier;
        jsonc = prettier;
        php = [ "pint" ];
        blade = [ "blade-formatter" ];
        sh = [ "shfmt" ];
        python = [ "ruff_format" ];
        lua = [ "stylua" ];
        nix = [ "nixfmt" ];
        markdown = prettier;
        yaml = [ "yamlfmt" ];
        hcl = [ "hcl" ];
        terragrunt = [ "terragrunt_hclfmt" ];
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
