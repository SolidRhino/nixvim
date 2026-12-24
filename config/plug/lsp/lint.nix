{
  plugins.lint = {
    enable = true;
    autoInstall.enable = true;
    lintersByFt = {
      nix = [
        "statix"
        "deadnix"
      ];
      yaml = [ "yamllint" ];
      python = [ "ruff" ];
      sh = [ "shellcheck" ];
      dockerfile = [ "hadolint" ];
    };
  };
}
