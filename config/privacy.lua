do
  -- Private editing is a process boundary, not a buffer-local promise. Plugins,
  -- ShaDa, registers and session hooks can otherwise outlive a sensitive buffer.
  local function sensitive(path)
    local function matches(name)
      name = name:lower()
      local base = vim.fs.basename(name)
      return base == '.env'
        or base:match('^%.env%.') ~= nil
        or base:match('%.env$') ~= nil
        or base:match('%.env%.') ~= nil
        or base:match('%.pem$') ~= nil
        or base:match('%.key$') ~= nil
        or base:match('%.p12$') ~= nil
        or base:match('%.pfx$') ~= nil
        or base:match('%.agekey$') ~= nil
        or base == 'id_rsa'
        or base == 'id_dsa'
        or base == 'id_ecdsa'
        or base == 'id_ed25519'
        or base == 'id_ecdsa_sk'
        or base == 'id_ed25519_sk'
        or name:match('/age/keys%.txt$') ~= nil
    end

    -- Walk each component, not just realpath's final target. A sensitive name
    -- may be an intermediate link, or a link may point to a not-yet-made file.
    -- Resolve relative targets against their containing directory and preserve
    -- kernel-style traversal of '..' after following a link.
    if path == '' then
      return false
    end
    local absolute = path:sub(1, 1) == '/' and path or vim.uv.cwd() .. '/' .. path
    if matches(absolute) then
      return true
    end
    local prefix, pending = '/', absolute:gsub('^/+', '')
    local links = 0
    while pending ~= '' do
      local part, rest = pending:match('^([^/]+)/*(.*)$')
      pending = rest
      if part == '..' then
        prefix = vim.fs.dirname(prefix) or '/'
      elseif part ~= '.' then
        local candidate = prefix == '/' and '/' .. part or prefix .. '/' .. part
        if matches(candidate) or matches(candidate .. '/' .. pending) then
          return true
        end
        local info, _, code = vim.uv.fs_lstat(candidate)
        if info and info.type == 'link' then
          links = links + 1
          -- Bound cycles and excessively deep chains. Unreadable/uncertain
          -- link targets are private rather than silently treated as normal.
          local target = links <= 40 and vim.uv.fs_readlink(candidate)
          if not target or not vim.uv.fs_stat(candidate) then
            return true
          end
          if target:sub(1, 1) == '/' then
            prefix = '/'
            target = target:gsub('^/+', '')
          end
          pending = (target .. (pending ~= '' and '/' .. pending or '')):gsub('^/+', '')
        elseif not info and code ~= 'ENOENT' then
          return true
        else
          -- Ordinary new files have no lstat entry; continue matching their
          -- lexical path without treating every new buffer as sensitive.
          prefix = candidate
        end
      end
    end
    return false
  end

  local private = vim.env.NIXVIM_PRIVATE == '1'
  for _, path in ipairs(vim.fn.argv()) do
    if sensitive(path) then
      private = true
      break
    end
  end

  if private then
    -- This must run before plugins and before any file is read. Drop the normal
    -- wrapper's plugin search paths as well as the user's local runtime paths.
    vim.opt.runtimepath = { vim.env.VIMRUNTIME }
    vim.opt.packpath = {}
    vim.opt.loadplugins = false
    vim.opt.exrc = false
    vim.opt.modeline = false
    vim.opt.shadafile = 'NONE'
    vim.opt.shada = ''
    vim.opt.history = 0
    vim.opt.undofile = false
    vim.opt.swapfile = false
    vim.opt.backup = false
    vim.opt.writebackup = false
    vim.opt.clipboard = ''
    -- Retain simple, accessible editing without third-party plugin setup.
    vim.opt.number = true
    vim.opt.relativenumber = true
    vim.opt.cursorline = true
    vim.opt.cursorlineopt = 'both'
    vim.opt.termguicolors = true
    vim.opt.expandtab = true
    vim.opt.shiftwidth = 2
    vim.opt.tabstop = 2
    vim.opt.scrolloff = 8
    vim.o.statusline = '[Private] %f %m %= %l:%c'
    return
  end

  -- A normal editor may already have active plugins. Refuse direct reads of
  -- recognized paths instead of pretending that turning off one option makes
  -- that process private. Use a fresh private invocation instead.
  vim.api.nvim_create_autocmd({ 'BufReadPre', 'FileReadPre', 'BufNewFile' }, {
    group = vim.api.nvim_create_augroup('NixvimPrivateFiles', { clear = true }),
    callback = function(event)
      if not sensitive(event.match) then
        return
      end
      if event.event ~= 'FileReadPre' then
        local options = vim.bo[event.buf]
        options.undofile = false
        options.swapfile = false
        options.buflisted = false
        options.readonly = true
        options.modifiable = false
      end
      error('Sensitive file: open in a separate Neovim with NIXVIM_PRIVATE=1', 0)
    end,
  })

  -- A normal buffer may be written or appended to a sensitive destination
  -- without a read event. Refuse the disk write, leaving ordinary buffers
  -- usable. BufFilePre also guards saveas; a buffer-only rename may occur,
  -- but the subsequent disk write is still refused.
  vim.api.nvim_create_autocmd({ 'BufFilePre', 'BufWritePre', 'FileWritePre', 'FileAppendPre' }, {
    group = 'NixvimPrivateFiles',
    callback = function(event)
      if sensitive(event.match) then
        error('Sensitive file: open in a separate Neovim with NIXVIM_PRIVATE=1', 0)
      end
    end,
  })
end
