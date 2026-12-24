-- Run against the actual wrapped Neovim, not a clean configuration.
local function check()
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  assert(vim.o.timeoutlen == 500, "Expected a reasonable mapping timeout")
  assert(type(require("blink.cmp").get_lsp_capabilities) == "function", "Blink completion not loaded")
  assert(type(require("lint").try_lint) == "function", "Lint not loaded")
  assert(vim.fn.maparg("<leader>cf", "n") ~= "", "Missing format mapping")
  assert(require("conform").get_formatter_info("nixfmt").available, "Missing nixfmt")
  vim.cmd("enew")
  vim.bo.filetype = "markdown"
  assert(vim.wo.spell, "Markdown spelling was not enabled")
  assert(vim.bo.spelllang == "nl,en", "Dutch/English spelling was not configured")
  assert(vim.fn.spellbadword("fiets")[1] == "", "Dutch dictionary is unavailable")
  assert(vim.fn.spellbadword("hello")[1] == "", "English dictionary is unavailable")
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
