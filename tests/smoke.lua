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
  -- Check actual resolved popup text, outlines, modified indicators, and
  -- statusline text; transparent backgrounds inherit Normal's background.
  for _, name in ipairs({
    "NoiceCmdlinePopup", "BufferLineBufferSelected",
    "BufferLineModified", "BufferLineModifiedVisible", "BufferLineModifiedSelected",
    "lualine_a_mode", "lualine_b_branch", "lualine_y_filename",
  }) do
    local h = hl(name)
    assert(contrast(h.fg, h.bg or normal.bg) >= 4.5, name .. " text contrast is too low")
  end
  for _, name in ipairs({ "Pmenu", "TelescopePromptNormal" }) do
    local h = hl(name)
    assert(contrast(h.fg or normal.fg, h.bg or normal.bg) >= 4.5, name .. " text contrast is too low")
  end
  for _, name in ipairs({
    "NoiceCmdlinePopupBorder", "NoiceCmdlinePopupBorderSearch", "TelescopePromptBorder",
  }) do
    local h = hl(name)
    assert(contrast(h.fg, h.bg or normal.bg) >= 3, name .. " border contrast is too low")
  end
end

-- Move a multi-line selection to both file boundaries and back again.
local function check_visual_line_moves()
  local original = vim.api.nvim_get_current_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "one", "two", "three", "four", "five" })
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  vim.api.nvim_feedkeys("Vjj", "nx", false)
  local function move(key, expected, first, last)
    vim.v.errmsg = ""
    vim.api.nvim_feedkeys(key, "mx", false)
    assert(vim.v.errmsg == "", key .. " failed: " .. vim.v.errmsg)
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), expected),
      key .. " did not preserve the selected lines in order")
    assert(vim.fn.mode() == "V", key .. " lost the linewise selection")
    local anchor, cursor = vim.fn.line("v"), vim.fn.line(".")
    assert(math.min(anchor, cursor) == first and math.max(anchor, cursor) == last,
      key .. " selected the wrong lines")
  end
  move("K", { "two", "three", "four", "one", "five" }, 1, 3)
  move("K", { "two", "three", "four", "one", "five" }, 1, 3)
  move("J", { "one", "two", "three", "four", "five" }, 2, 4)
  move("J", { "one", "five", "two", "three", "four" }, 3, 5)
  move("J", { "one", "five", "two", "three", "four" }, 3, 5)
  move("K", { "one", "two", "three", "four", "five" }, 2, 4)
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  vim.api.nvim_set_current_buf(original)
  vim.api.nvim_buf_delete(buf, { force = true })
end

-- Each mapping must change only its own window-local number option.
local function check_line_number_toggle(key, number, relativenumber)
  assert(vim.wo.number and vim.wo.relativenumber, "Expected combined numbering before " .. key)
  local function toggle()
    vim.api.nvim_feedkeys(vim.g.mapleader .. key, "mx", false)
  end
  toggle()
  assert(vim.wo.number == number and vim.wo.relativenumber == relativenumber,
    key .. " changed the wrong numbering option")
  toggle()
  assert(vim.wo.number and vim.wo.relativenumber, key .. " did not restore combined numbering")
end

-- Exercise the user's actual mappings with all four diagnostic severities.
local function check_diagnostic_navigation()
  local original = vim.api.nvim_get_current_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "start", "error", "info", "warning", "hint", "end" })
  local ns = vim.api.nvim_create_namespace("nixvim-smoke-diagnostics")
  local severity = vim.diagnostic.severity
  vim.diagnostic.set(ns, buf, {
    { lnum = 1, col = 0, severity = severity.ERROR, message = "error fixture" },
    { lnum = 2, col = 0, severity = severity.INFO, message = "info fixture" },
    { lnum = 3, col = 0, severity = severity.WARN, message = "warning fixture" },
    { lnum = 4, col = 0, severity = severity.HINT, message = "hint fixture" },
  })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  local function jump(key, row, message)
    local win = vim.api.nvim_get_current_win()
    vim.api.nvim_feedkeys(key, "mx", false)
    assert(vim.api.nvim_win_get_cursor(win)[1] == row, key .. " skipped " .. message)
    local popup
    assert(vim.wait(1000, function()
      for _, candidate in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_get_config(candidate).relative ~= "" then
          local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(candidate), 0, -1, false)
          if table.concat(lines, " "):find(message, 1, true) then
            popup = candidate
            return true
          end
        end
      end
      return false
    end, 10), key .. " did not show a diagnostic popup for " .. message)
    assert(vim.api.nvim_get_current_win() == win, "Diagnostic popup stole focus")
    vim.api.nvim_win_close(popup, true)
  end
  for _, item in ipairs({ { 2, "error fixture" }, { 3, "info fixture" }, { 4, "warning fixture" }, { 5, "hint fixture" } }) do
    jump("]d", item[1], item[2])
  end
  for _, item in ipairs({ { 4, "warning fixture" }, { 3, "info fixture" }, { 2, "error fixture" }, { 5, "hint fixture" } }) do
    jump("[d", item[1], item[2])
  end
  vim.diagnostic.reset(ns, buf)
  vim.api.nvim_set_current_buf(original)
  vim.api.nvim_buf_delete(buf, { force = true })
end

local function check()
  assert(vim.v.errmsg == "", "Startup error: " .. vim.v.errmsg)
  check_readability()
  check_diagnostic_navigation()
  check_line_number_toggle("ul", false, true)
  check_line_number_toggle("uL", true, false)
  check_visual_line_moves()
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
  -- Snacks registers Input on UIEnter, which a headless editor will not
  -- receive. Run the same plugin's initialization hook without a real UI.
  if vim.ui.input ~= Snacks.input.input then
    vim.api.nvim_exec_autocmds("UIEnter", { group = "snacks" })
  end
  assert(vim.ui.input == Snacks.input.input, "Snacks does not own vim.ui.input")
  assert(not Snacks.config.picker.enabled and not Snacks.config.notifier.enabled, "Unrelated Snacks modules enabled")
  assert(not Snacks.config.statuscolumn.enabled, "Snacks replaced the existing statuscolumn")
  local parent = vim.api.nvim_get_current_win()
  local history_path = vim.fn.stdpath("data") .. "/snacks/input.history"
  local history_existed = vim.fn.filereadable(history_path) == 1
  local called, response = false, nil
  local prompt = vim.ui.input({ prompt = "Test input:", default = "fixture" }, function(value)
    called, response = true, value
  end)
  assert(prompt:valid() and vim.bo[prompt.buf].filetype == "snacks_input", "Input prompt not opened")
  assert(vim.api.nvim_win_get_config(prompt.win).relative == "win", "Input is not window-relative")
  assert(prompt:text() == "fixture", "Input default was lost")
  prompt:execute("confirm")
  assert(vim.wait(1000, function() return called end, 10), "Input confirmation callback missing")
  assert(response == "fixture" and vim.api.nvim_get_current_win() == parent, "Input did not return to caller")
  called, response = false, nil
  prompt = vim.ui.input({ prompt = "Cancel input:" }, function(value)
    called, response = true, value
  end)
  prompt:execute("cancel")
  assert(vim.wait(1000, function() return called end, 10) and response == nil, "Input cancellation callback failed")
  local input_history = require("snacks.picker.util.history").stores.input
  assert(input_history and input_history.path == nil, "Input history is not session-local")
  assert(input_history:get(1) == "fixture", "Input history was not retained for the session")
  -- ExitPre invokes this same method; it must never create a history file.
  input_history:close()
  assert(history_existed or vim.fn.filereadable(history_path) == 0, "Input history was written to disk")

  -- Keep Telescope's actual picker and callback for vim.ui.select.
  local item, index
  vim.ui.select({ "choice" }, { prompt = "Test selection:" }, function(value, number)
    item, index = value, number
  end)
  local picker_prompt = vim.api.nvim_get_current_buf()
  assert(vim.bo[picker_prompt].filetype == "TelescopePrompt", "Selection did not open Telescope")
  local action_state = require("telescope.actions.state")
  assert(vim.wait(1000, function() return action_state.get_selected_entry() ~= nil end, 10), "Telescope did not select a result")
  require("telescope.actions").select_default(picker_prompt)
  assert(vim.wait(1000, function() return item ~= nil end, 10), "Selection callback missing")
  assert(item == "choice" and index == 1, "Telescope returned a wrong choice")
  assert(vim.api.nvim_get_current_win() == parent, "Selection did not return to caller")
  called, item, index = false, nil, nil
  vim.ui.select({ "cancelled choice" }, { prompt = "Cancel selection:" }, function(value, number)
    called, item, index = true, value, number
  end)
  picker_prompt = vim.api.nvim_get_current_buf()
  assert(vim.bo[picker_prompt].filetype == "TelescopePrompt", "Selection cancellation did not open Telescope")
  require("telescope.actions").close(picker_prompt)
  assert(vim.wait(1000, function() return called end, 10), "Selection cancellation callback missing")
  assert(item == nil and index == nil and vim.api.nvim_get_current_win() == parent, "Selection cancellation returned a choice")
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
