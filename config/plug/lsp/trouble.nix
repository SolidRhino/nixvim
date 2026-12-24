{
  plugins.trouble.enable = true;
  keymaps = [
    {
      key = "<leader>cw";
      action = "<cmd>Trouble symbols toggle<CR>";
      options.desc = "Document outline";
    }
    {
      key = "<leader>cx";
      action = "<cmd>Trouble diagnostics toggle<CR>";
      options.desc = "Workspace diagnostics";
    }
    {
      key = "<leader>cX";
      action = "<cmd>Trouble diagnostics toggle filter.buf=0<CR>";
      options.desc = "Buffer diagnostics";
    }
  ];
}
