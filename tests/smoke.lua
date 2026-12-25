-- Run against the actual wrapped Neovim, not a clean configuration.
local function check()
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  -- mini.files must still own intentional directory edits on both 0.12 and
  -- 0.13; merely clearing the startup error would miss a broken explorer.
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, "p")
  vim.cmd.edit(vim.fn.fnameescape(directory))
  assert(vim.wait(1000, function()
    return MiniFiles.get_explorer_state() ~= nil
  end, 10), "MiniFiles did not open a directory")
  MiniFiles.close()
  vim.fn.delete(directory, "d")
  assert(vim.v.errmsg == "", "Directory browsing error: " .. vim.v.errmsg)
  assert(vim.o.timeoutlen == 500, "Expected a reasonable mapping timeout")
  assert(type(require("blink.cmp").get_lsp_capabilities) == "function", "Blink completion not loaded")
  assert(type(require("lint").try_lint) == "function", "Lint not loaded")
  assert(vim.fn.maparg("<leader>cf", "n") ~= "", "Missing format mapping")
  assert(require("conform").get_formatter_info("nixfmt").available, "Missing nixfmt")
  -- Open a real Markdown buffer in the configured vault (no file is written).
  -- Do not set 'filetype' on an unnamed buffer and then reuse it with :edit:
  -- Markdown's undo_ftplugin can silently unmap already-removed mappings (E31).
  local note = vim.fn.expand("~/Documents/") .. vim.fs.basename(vim.fn.tempname()) .. ".md"
  vim.cmd("edit " .. vim.fn.fnameescape(note))
  assert(vim.bo.filetype == "markdown", "Markdown filetype not detected")
  assert(vim.wo.spell, "Markdown spelling was not enabled")
  assert(vim.bo.spelllang == "nl,en", "Dutch/English spelling was not configured")
  assert(vim.fn.spellbadword("fiets")[1] == "", "Dutch dictionary is unavailable")
  assert(vim.fn.spellbadword("hello")[1] == "", "English dictionary is unavailable")
  assert(Obsidian and Obsidian.opts.legacy_commands == false, "Legacy Obsidian commands are still enabled")
  assert(vim.fn.exists(":ObsidianBacklinks") == 0, "Legacy Obsidian command still registered")
  assert(vim.fn.exists(":Obsidian") == 2, "Modern Obsidian command missing")
  assert(vim.b.obsidian_buffer, "Obsidian note not recognized")
  local checkbox = vim.fn.maparg("<leader>ch", "n", false, true)
  assert(checkbox.buffer == 1 and checkbox.rhs:lower() == "<cmd>obsidian toggle_checkbox<cr>", "Missing modern checkbox mapping")

  -- CI exercises both app detection branches, without installing or starting Refine.
  local expected = vim.env.NIXVIM_EXPECT_REFINE
  if expected then
    local enabled = expected == "1"
    assert((vim.fn.exists(":RefineCheck") == 2) == enabled, "Unexpected Refine command registration")
    assert((vim.fn.maparg("<leader>Rc", "n") ~= "") == enabled, "Unexpected Refine mapping")
    assert((package.loaded["refine.commands"] ~= nil) == enabled, "Unexpected Refine plugin activation")
    assert(vim.fn.maparg("<leader>rs", "n") ~= "", "Spectre mapping was overwritten")
  end
  assert(vim.v.errmsg == "", "Runtime error: " .. vim.v.errmsg)
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
else
  print("Nixvim smoke test passed")
  vim.cmd("qa!")
end
