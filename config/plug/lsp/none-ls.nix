{
  plugins.none-ls = {
    enable = true;
    enableLspFormat = false;
    sources = {
      code_actions.statix.enable = true;
      diagnostics = {
        statix.enable = true;
        yamllint.enable = true;
      };
    };
  };
}
