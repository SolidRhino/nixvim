let
  mkTextobjectMap = mode: key: module: method: query: {
    inherit mode key;
    action.__raw = ''function() require("nvim-treesitter-textobjects.${module}").${method}("${query}", "textobjects") end'';
    options.silent = true;
  };
in
{
  plugins.treesitter-textobjects = {
    enable = true;
    settings = {
      select.lookahead = true;
      move.set_jumps = true;
    };
  };

  keymaps = [
    (mkTextobjectMap [ "x" "o" ] "aa" "select" "select_textobject" "@parameter.outer")
    (mkTextobjectMap [ "x" "o" ] "ia" "select" "select_textobject" "@parameter.inner")
    (mkTextobjectMap [ "x" "o" ] "af" "select" "select_textobject" "@function.outer")
    (mkTextobjectMap [ "x" "o" ] "if" "select" "select_textobject" "@function.inner")
    (mkTextobjectMap [ "x" "o" ] "ac" "select" "select_textobject" "@class.outer")
    (mkTextobjectMap [ "x" "o" ] "ic" "select" "select_textobject" "@class.inner")
    (mkTextobjectMap [ "x" "o" ] "ii" "select" "select_textobject" "@conditional.inner")
    (mkTextobjectMap [ "x" "o" ] "ai" "select" "select_textobject" "@conditional.outer")
    (mkTextobjectMap [ "x" "o" ] "il" "select" "select_textobject" "@loop.inner")
    (mkTextobjectMap [ "x" "o" ] "al" "select" "select_textobject" "@loop.outer")
    (mkTextobjectMap [ "x" "o" ] "at" "select" "select_textobject" "@comment.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "]m" "move" "goto_next_start" "@function.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "]]" "move" "goto_next_start" "@class.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "]M" "move" "goto_next_end" "@function.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "][" "move" "goto_next_end" "@class.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "[m" "move" "goto_previous_start" "@function.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "[[" "move" "goto_previous_start" "@class.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "[M" "move" "goto_previous_end" "@function.outer")
    (mkTextobjectMap [ "n" "x" "o" ] "[]" "move" "goto_previous_end" "@class.outer")
    (mkTextobjectMap "n" "<leader>xa" "swap" "swap_next" "@parameter.inner")
    (mkTextobjectMap "n" "<leader>xA" "swap" "swap_previous" "@parameter.outer")

    # The upstream textobjects plugin removed LSP interop.
    # Preserve the existing peek shortcuts via the enabled Lspsaga plugin.
    {
      mode = "n";
      key = "<leader>df";
      action = "<cmd>Lspsaga peek_definition<CR>";
      options = {
        desc = "Peek definition";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "<leader>dF";
      action = "<cmd>Lspsaga peek_definition<CR>";
      options = {
        desc = "Peek definition";
        silent = true;
      };
    }
  ];
}
