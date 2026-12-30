local function toggle(scope, where)
  scope.disable_autoformat = not scope.disable_autoformat
  vim.notify(('Format on save%s: %s'):format(where, scope.disable_autoformat and 'off' or 'on'))
end

-- conform takes an empty table for no entry at all.
local function as_is()
  return {}
end

return {
  'stevearc/conform.nvim',
  event = { 'BufWritePre' },
  cmd = 'ConformInfo',
  keys = {
    {
      '<leader>F',
      function()
        require('conform').format { async = true, lsp_format = 'fallback' }
      end,
      mode = { 'n', 'x' },
      desc = 'Format buffer',
    },
    {
      '<leader>tf',
      function()
        toggle(vim.g, '')
      end,
      desc = 'Toggle format on save',
    },
    {
      '<leader>tF',
      function()
        toggle(vim.b, ' in this buffer')
      end,
      desc = 'Toggle format on save (buffer)',
    },
  },
  config = function()
    local conform = require 'conform'

    conform.setup {
      formatters_by_ft = {
        lua = { 'stylua' },
        javascript = { 'prettierd' },
        typescript = { 'prettierd' },
        javascriptreact = { 'prettierd' },
        typescriptreact = { 'prettierd' },
        json = { 'prettierd' },
        jsonc = { 'prettierd' },
        html = { 'prettierd' },
        css = { 'prettierd' },
        markdown = { 'prettierd' },
        yaml = { 'prettierd' },
        graphql = { 'prettierd' },
        toml = { 'taplo' },
        sh = { 'shfmt' },
        bash = { 'shfmt' },
        rust = { 'rustfmt' },
        go = { lsp_format = 'prefer' }, -- gopls, which applies gofumpt
        python = { 'ruff_organize_imports', 'ruff_format' },
        qml = { 'qmlformat' },
        ['_'] = { 'trim_whitespace', 'trim_newlines' },
        -- A space or a tab at the end of a line means something in these.
        diff = as_is,
        csv = as_is,
        tsv = as_is,
      },
      format_on_save = function(bufnr)
        if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
          return
        end
        -- ESLint's fixes come first, so that Prettier has the last word on the layout.
        if vim.lsp.get_clients({ bufnr = bufnr, name = 'eslint' })[1] then
          vim.cmd 'LspEslintFixAll'
        end
        return { timeout_ms = 500, lsp_format = 'fallback' }
      end,
    }

    -- /usr/bin/qmlformat is Qt 5: it ignores .qmlformat.ini and can't parse `?.`
    conform.formatters.qmlformat = {
      command = '/usr/lib/qt6/bin/qmlformat',
    }

    vim.api.nvim_create_autocmd('VimLeavePre', {
      group = vim.api.nvim_create_augroup('StopPrettierd', { clear = true }),
      callback = function()
        if vim.uv.fs_stat((vim.env.XDG_RUNTIME_DIR or vim.env.HOME) .. '/.prettierd') then
          vim.system({ 'prettierd', 'stop' }, { detach = true })
        end
      end,
      desc = 'Stop prettierd, which would keep its 80 MB until the next restart',
    })
  end,
}
