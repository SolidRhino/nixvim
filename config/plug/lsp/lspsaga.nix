{
  # Retain definition previews and breadcrumbs; use native LSP elsewhere.
  plugins.lspsaga = {
    enable = true;
    settings = {
      ui.border = "rounded";
      symbol_in_winbar.enable = true;
      lightbulb.enable = false;
      implement.enable = false;
    };
  };
}
