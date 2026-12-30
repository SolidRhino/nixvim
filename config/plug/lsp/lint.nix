{ lib, pkgs, ... }:
{
  plugins.lint = {
    enable = true;
    # Avoid the unreliable Codeberg Git endpoint without changing the source.
    # Keep the revision and recursive hash owned by nixpkgs; if upstream moves
    # to another fetcher, use its original package instead.
    package = pkgs.vimPlugins.nvim-lint.overrideAttrs (
      old:
      let
        inherit (old) src;
        origin = lib.removeSuffix "/" (src.url or "");
      in
      lib.optionalAttrs
        (
          origin == "https://codeberg.org/mfussenegger/nvim-lint"
          && builtins.match "[0-9a-f]{40}" (src.rev or "") != null
          && (src.outputHashMode or "") == "recursive"
        )
        {
          src = pkgs.fetchzip {
            inherit (src) name;
            url = "${origin}/archive/${src.rev}.tar.gz";
            hash = src.outputHash;
          };
        }
    );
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
