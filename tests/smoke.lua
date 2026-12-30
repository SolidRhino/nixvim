-- Run against the actual wrapped Neovim, not a clean configuration.
-- Relative luminance uses sRGB. Test the effective, resolved highlights
-- after startup so a plugin's later highlight reset cannot hide a regression.
local function luminance(rgb)
  local function linear(channel)
    channel = channel / 255
    return channel <= 0.04045 and channel / 12.92 or ((channel + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * linear(math.floor(rgb / 65536) % 256)
    + 0.7152 * linear(math.floor(rgb / 256) % 256)
    + 0.0722 * linear(rgb % 256)
end

local function contrast(fg, bg)
  assert(type(fg) == "number" and type(bg) == "number", "Missing highlight colors")
  local a, b = luminance(fg), luminance(bg)
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

local function check_readability()
  local function hl(name)
    return vim.api.nvim_get_hl(0, { name = name, link = false })
  end
  assert(vim.wo.number and vim.wo.relativenumber, "Missing absolute/relative line numbers")
  assert(vim.wo.cursorline and vim.wo.cursorlineopt == "both", "Missing cursor line or number highlight")

  local normal, cursor = hl("Normal"), hl("CursorLine")
  assert(cursor.bg and cursor.bg ~= normal.bg and not cursor.fg, "Cursor line must preserve syntax colors")
  assert(contrast(normal.fg, cursor.bg) >= 4.5, "Cursor line text contrast is too low")
  for _, name in ipairs({ "LineNr", "LineNrAbove", "LineNrBelow" }) do
    assert(contrast(hl(name).fg, normal.bg) >= 4.5, name .. " contrast is too low")
  end
  local current = hl("CursorLineNr")
  assert(current.bold and current.bg ~= cursor.bg, "Current line number must stand out")
  assert(contrast(current.fg, current.bg) >= 4.5, "Current line number contrast is too low")
  for _, name in ipairs({ "Comment", "@comment" }) do
    local h = hl(name)
    assert(h.italic, name .. " lost its visual distinction")
    assert(contrast(h.fg, normal.bg) >= 4.5 and contrast(h.fg, cursor.bg) >= 4.5,
      name .. " contrast is too low")
  end

  for _, name in ipairs({ "Visual", "PmenuSel", "TelescopeSelection", "BlinkCmpMenuSelection" }) do
    local h = hl(name)
    assert(h.bg ~= normal.bg and contrast(h.fg, h.bg) >= 4.5, name .. " selection is hard to read")
  end
  assert(hl("Visual").bg ~= cursor.bg, "Visual selection must differ from the cursor line")
  assert(hl("TelescopeSelection").bold, "Telescope selection lacks a text cue")
  assert(hl("BlinkCmpMenuSelection").underline, "Blink selection lacks a text cue")
end

local function check()
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  check_readability()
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
