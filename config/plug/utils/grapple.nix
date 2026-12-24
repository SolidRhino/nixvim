{ pkgs, ... }:
{
  extraPlugins = [ pkgs.vimPlugins.grapple-nvim ];
  extraConfigLua = "require('grapple').setup({ scope = 'git_branch' })";
}
