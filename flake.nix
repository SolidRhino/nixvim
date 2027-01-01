{
  description = "Elyth's NeoVim configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    refine = {
      url = "github:refine-sh/refine.nvim/v1.2.0";
      flake = false;
    };
    pre-commit-hooks = {
      url = "github:cachix/pre-commit-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixvim,
      flake-parts,
      pre-commit-hooks,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-linux"
        "x86_64-linux"
        "aarch64-darwin"
      ];

      perSystem =
        {
          system,
          pkgs,
          self',
          ...
        }:
        let
          # The published release tag in the lock file is the package version.
          lock = builtins.fromJSON (builtins.readFile ./flake.lock);
          refineVersion =
            pkgs.lib.removePrefix "v"
              lock.nodes.${lock.nodes.${lock.root}.inputs.refine}.original.ref;
          nixvim' = nixvim.legacyPackages.${system};
          nvim = nixvim'.makeNixvimWithModule {
            inherit pkgs;
            module = {
              imports = [ ./config ];
              _module.args = {
                refineSource = inputs.refine;
                inherit refineVersion;
              };
            };
          };
        in
        {
          # Only Intelephense is unfree; keep other unfree packages disallowed.
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: inputs.nixpkgs.lib.getName pkg == "intelephense";
          };

          checks = {
            theme-override = import ./tests/theme.nix { inherit pkgs nvim; };
            update-privacy = pkgs.runCommand "update-privacy" { nativeBuildInputs = [ pkgs.git ]; } ''
              bash ${./tests/update-privacy.sh} ${self'.packages.privacy-scan}/bin/privacy-scan
              touch "$out"
            '';
            pre-commit-check = pre-commit-hooks.lib.${system}.run {
              src = ./.;
              hooks = {
                statix.enable = true;
                nixfmt.enable = true;
                deadnix = {
                  enable = true;
                  settings = {
                    edit = true;
                  };
                };
              };
            };
          };

          formatter = pkgs.nixfmt;

          packages.default = nvim;

          # CI builds this from the trusted base before resolving an update.
          packages.privacy-scan = pkgs.writeShellApplication {
            name = "privacy-scan";
            runtimeInputs = [
              pkgs.git
              pkgs.gitleaks
            ];
            text = ''
              if [[ "$#" != 1 || "$1" != staged ]]; then
                echo "Usage: privacy-scan staged" >&2
                exit 2
              fi
              git diff --cached --no-ext-diff --no-textconv >/dev/null
              exec gitleaks git --staged --redact=100 --no-banner \
                --config "${pkgs.writeText "gitleaks-default.toml" ''
                  [extend]
                  useDefault = true
                ''}" \
                --ignore-gitleaks-allow --gitleaks-ignore-path=/dev/null
            '';
          };

          devShells = {
            default = with pkgs; mkShell { inherit (self'.checks.pre-commit-check) shellHook; };
          };
        };
    };
}
