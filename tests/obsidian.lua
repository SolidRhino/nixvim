-- Run the wrapped editor only with an isolated HOME and XDG directories.
local function check()
  local configured = os.getenv("NIXVIM_OBSIDIAN_VAULT") or "~/Documents"
  local vault = configured ~= "" and vim.fs.normalize(configured, { expand_env = false }) or nil
  local expected = assert(vim.env.NIXVIM_EXPECT_OBSIDIAN, "Set NIXVIM_EXPECT_OBSIDIAN") == "1"
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  assert((vault ~= nil and vim.fn.isdirectory(vault) == 1) == expected, "Unexpected fixture directory state")
  assert((vim.fn.exists(":Obsidian") == 2) == expected, "Unexpected Obsidian command registration")
  assert(vim.fn.exists(":ObsidianBacklinks") == 0, "Legacy command registered")
  local note = (expected and vault or vim.env.HOME) .. "/obsidian-fixture.md"
  vim.cmd.edit(vim.fn.fnameescape(note))
  assert(vim.bo.filetype == "markdown" and vim.wo.spell, "Markdown behavior lost")
  assert(not not vim.b.obsidian_buffer == expected, "Unexpected note recognition")
  local checkbox = vim.fn.maparg("<leader>ch", "n", false, true)
  if expected then
    assert(Obsidian.opts.legacy_commands == false, "Legacy commands enabled")
    assert(tostring(Obsidian.workspace.path) == vim.uv.fs_realpath(vault), "Wrong vault selected")
    assert(tostring(Obsidian.workspace.root) == vim.uv.fs_realpath(vault), "Vault root widened beyond configured directory")
    assert(checkbox.buffer == 1 and checkbox.rhs:lower() == "<cmd>obsidian toggle_checkbox<cr>", "Missing modern checkbox mapping")
  else
    assert(checkbox.buffer ~= 1, "Obsidian mapping registered outside a vault")
    assert(vault == nil or vim.uv.fs_stat(vault) == nil, "Missing vault was created")
  end
  assert(vim.v.errmsg == "", "Runtime error: " .. vim.v.errmsg)
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
else
  print("Obsidian fixture passed")
  vim.cmd("qa!")
end
