-- Verify the actual wrapped editor without starting yaml-language-server or
-- downloading schemas. Only the LSP transport is replaced by a local fixture.
local function check()
  assert(#vim.api.nvim_get_runtime_file("lua/yaml-companion/init.lua", true) == 0,
    "The incompatible YAML Companion plugin is still installed")
  assert(vim.lsp.is_enabled("yamlls"), "Native YAML language server is not enabled")
  local yaml = vim.lsp.config.yamlls.settings.yaml
  assert(type(yaml.schemas) == "table" and next(yaml.schemas), "SchemaStore catalog is missing")
  assert(yaml.schemaStore.enable == false and yaml.schemaStore.url == "",
    "Built-in catalog must not replace the pinned SchemaStore catalog")

  local opened, starts, notified_settings = false, 0, nil
  vim.lsp.config("yamlls", {
    cmd = function(dispatchers)
      starts = starts + 1
      local closing, request_id = false, 0
      return {
        request = function(method, _, callback)
          request_id = request_id + 1
          if method == "initialize" then
            callback(nil, { capabilities = { textDocumentSync = 1 } })
          elseif method == "shutdown" then
            callback(nil, nil)
          end
          return true, request_id
        end,
        notify = function(method, params)
          if method == "workspace/didChangeConfiguration" then
            notified_settings = vim.deepcopy(params.settings)
          elseif method == "textDocument/didOpen" then
            opened = params.textDocument.languageId == "yaml"
          elseif method == "exit" then
            closing = true
            dispatchers.on_exit(0, 0)
          end
          return true
        end,
        is_closing = function() return closing end,
        terminate = function() closing = true end,
      }
    end,
  })
  vim.cmd.enew()
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. ".yaml")
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "name: fixture" })
  vim.bo[buf].filetype = "yaml"
  assert(vim.wait(1000, function() return opened end, 10), "YAML document did not reach native LSP")
  local clients = vim.lsp.get_clients({ bufnr = buf })
  assert(starts == 1 and #clients == 1 and clients[1].name == "yamlls",
    "Expected exactly one native YAML language server")
  assert(vim.wait(1000, function() return notified_settings ~= nil end, 10),
    "YAML server did not receive workspace configuration")
  assert(vim.deep_equal(notified_settings.yaml, yaml),
    "YAML server did not receive the configured SchemaStore settings")
  assert(vim.v.errmsg == "", "YAML runtime error: " .. vim.v.errmsg)
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
else
  print("Nixvim YAML smoke test passed")
  vim.cmd("qa!")
end
