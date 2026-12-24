{ pkgs, ... }:
{
  extraPlugins = [ pkgs.vimPlugins.yaml-companion-nvim ];
  extraConfigLua = "require('telescope').load_extension('yaml_schema')";
}
