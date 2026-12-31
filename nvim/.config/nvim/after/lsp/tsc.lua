-- TypeScript 7's own server. mason brings it, because the system's `tsc` is still
-- version 6, which has none.
return {
  cmd = { vim.fn.stdpath 'data' .. '/mason/bin/tsc', '--lsp', '--stdio' },
  -- lspconfig's own runs each `tsc` it finds to read its version, the project's too
  root_dir = function(bufnr, on_dir)
    local locks = { 'package-lock.json', 'yarn.lock', 'pnpm-lock.yaml', 'bun.lockb', 'bun.lock' }
    on_dir(vim.fs.root(bufnr, { locks, '.git' }) or vim.fn.getcwd())
  end,
  handlers = {
    -- The server shows a whole type, however long
    ['textDocument/inlayHint'] = function(err, result, ctx)
      for _, hint in ipairs(result or {}) do
        local label = hint.label
        if type(label) == 'table' then
          label = table.concat(vim.tbl_map(function(part)
            return part.value
          end, label))
        end
        hint.label = vim.fn.strcharlen(label) > 30 and vim.fn.strcharpart(label, 0, 29) .. '…' or label
      end
      return vim.lsp.handlers['textDocument/inlayHint'](err, result, ctx)
    end,
  },
  settings = {
    ['js/ts'] = {
      preferences = {
        -- Respect tsconfig path aliases in auto-imports instead of ../../../
        importModuleSpecifier = 'non-relative',
        preferTypeOnlyAutoImports = true,
      },
      inlayHints = { variableTypes = { enabled = false } }, -- Noisy; the rest carry the value
      referencesCodeLens = { enabled = false },
      implementationsCodeLens = { enabled = false },
    },
  },
}
