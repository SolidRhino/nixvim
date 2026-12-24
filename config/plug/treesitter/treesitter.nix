{ config, ... }:
{
  filetype.extension.liq = "liquidsoap";

  plugins.treesitter = {
    enable = true;
    highlight.enable = true;
    indent.enable = true;
    folding.enable = true;
    nixvimInjections = true;
    grammarPackages = config.plugins.treesitter.package.allGrammars;
  };
}
