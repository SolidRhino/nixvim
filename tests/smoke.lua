-- Run against the actual wrapped Neovim, not a clean configuration.
local function check()
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  assert(vim.o.timeoutlen == 500, "Expected a reasonable mapping timeout")
  assert(type(require("blink.cmp").get_lsp_capabilities) == "function", "Blink completion not loaded")
  assert(type(require("lint").try_lint) == "function", "Lint not loaded")
  assert(vim.fn.maparg("<leader>cf", "n") ~= "", "Missing format mapping")
  assert(require("conform").get_formatter_info("nixfmt").available, "Missing nixfmt")
  -- Trace handled keymap deletion errors while reproducing the runtime failure.
  for _, name in ipairs({ "nvim_del_keymap", "nvim_buf_del_keymap" }) do
    local original = vim.api[name]
    vim.api[name] = function(...)
      local ok, err = pcall(original, ...)
      if not ok then
        io.stderr:write(name .. ": " .. vim.inspect({ ... }) .. ": " .. tostring(err) .. "\n" .. debug.traceback() .. "\n")
        error(err, 0)
      end
    end
  end
  vim.cmd("enew")
  vim.bo.filetype = "markdown"
  assert(vim.wo.spell, "Markdown spelling was not enabled")
  assert(vim.bo.spelllang == "nl,en", "Dutch/English spelling was not configured")
  assert(vim.fn.spellbadword("fiets")[1] == "", "Dutch dictionary is unavailable")
  assert(vim.fn.spellbadword("hello")[1] == "", "English dictionary is unavailable")
  assert(Obsidian and Obsidian.opts.legacy_commands == false, "Legacy Obsidian commands are still enabled")
  assert(vim.fn.exists(":ObsidianBacklinks") == 0, "Legacy Obsidian command still registered")
  assert(vim.fn.exists(":Obsidian") == 2, "Modern Obsidian command missing")
  io.stderr:write("Before note: " .. vim.v.errmsg .. "\n")
  -- Enter a new, unsaved note in the configured vault. Never write user files.
  local note = vim.fn.expand("~/Documents/") .. vim.fs.basename(vim.fn.tempname()) .. ".md"
  vim.cmd("edit " .. vim.fn.fnameescape(note))
  io.stderr:write("After note: " .. vim.v.errmsg .. "\n")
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
