{ pkgs, ... }:
{
  # English is built into Neovim; bundle Dutch spell files for offline use.
  # Independent HTTPS mirrors serve identical files, verified by the pinned hashes.
  extraFiles = {
    "spell/nl.utf-8.spl".source = pkgs.fetchurl {
      urls = [
        "https://www.mirrorservice.org/pub/vim/runtime/spell/nl.utf-8.spl"
        "https://vim.mirror.garr.it/pub/vim/runtime/spell/nl.utf-8.spl"
        "https://ftp.cc.uoc.gr/pub/vim/runtime/spell/nl.utf-8.spl"
        "https://ftp.nluug.nl/pub/vim/runtime/spell/nl.utf-8.spl"
      ];
      sha256 = "d13e4789865e87d86b8a76e9188954693e0a70eeb04ecb14a4c37d1253b393ec";
    };
    "spell/nl.utf-8.sug".source = pkgs.fetchurl {
      urls = [
        "https://www.mirrorservice.org/pub/vim/runtime/spell/nl.utf-8.sug"
        "https://vim.mirror.garr.it/pub/vim/runtime/spell/nl.utf-8.sug"
        "https://ftp.cc.uoc.gr/pub/vim/runtime/spell/nl.utf-8.sug"
        "https://ftp.nluug.nl/pub/vim/runtime/spell/nl.utf-8.sug"
      ];
      sha256 = "3e01c43e27e8d15dda3009d01c5b804c28f9e9588b645ddcc29170511e859b32";
    };
  };

  autoCmd = [
    # Vertically center document when entering insert mode
    {
      event = "InsertEnter";
      command = "norm zz";
    }

    # Open help in a vertical split
    {
      event = "FileType";
      pattern = "help";
      command = "wincmd L";
    }

    # Close Telescope prompt in insert mode by clicking escape
    {
      event = [ "FileType" ];
      pattern = "TelescopePrompt";
      command = "inoremap <buffer><silent> <ESC> <ESC>:close!<CR>";
    }

    # Enable spellcheck for some filetypes
    {
      event = "FileType";
      pattern = [
        "tex"
        "latex"
        "markdown"
      ];
      command = "setlocal spell spelllang=nl,en";
    }
    # Hilight yank text
    {
      event = "TextYankPost";
      pattern = "*";
      command = "lua vim.highlight.on_yank{timeout=500}";
    }
    # Enter git buffer in insert mode
    {
      event = "FileType";
      pattern = [
        "gitcommit"
        "gitrebase"
      ];
      command = "startinsert | 1";
    }

  ];
}
