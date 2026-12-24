{ config, lib, ... }:
let
  grammars = config.plugins.treesitter.package.builtGrammars;
  languages = [
    "bash"
    "c"
    "cpp"
    "comment"
    "css"
    "dockerfile"
    "gitcommit"
    "gitignore"
    "go"
    "hcl"
    "html"
    "javascript"
    "json"
    "lua"
    "luadoc"
    "make"
    "markdown"
    "markdown_inline"
    "nix"
    "php"
    "php_only"
    "python"
    "query"
    "regex"
    "rust"
    "sql"
    "svelte"
    "terraform"
    "toml"
    "tsx"
    "typescript"
    "vim"
    "vimdoc"
    "xml"
    "yaml"
  ];
  # These parsers may not be present in older nixpkgs revisions.
  optionalLanguages = builtins.filter (name: builtins.hasAttr name grammars) [
    "blade"
    "liquidsoap"
  ];
in
{
  filetype = {
    extension.liq = "liquidsoap";
    pattern.".*%.blade%.php" = "blade";
  };
  plugins.treesitter = {
    enable = true;
    highlight.enable = true;
    indent.enable = true;
    folding.enable = true;
    nixvimInjections = true;
    grammarPackages = lib.attrVals (languages ++ optionalLanguages) grammars;
  };
}
