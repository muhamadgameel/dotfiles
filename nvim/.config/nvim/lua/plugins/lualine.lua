return {
  'nvim-lualine/lualine.nvim',
  lazy = false,
  dependencies = { 'nvim-tree/nvim-web-devicons' },
  config = function()
    local lualine = require 'lualine'
    local lazy_status = require 'lazy.status'
    local never = 2 ^ 31

    lualine.setup {
      options = {
        -- By the events below: its timers wake the processor 85 times a second, for nothing.
        refresh = { statusline = never, refresh_time = never },
      },
      sections = {
        lualine_a = { { 'mode', icon = '' } },
        lualine_b = {
          { 'branch', icon = { '' } },
          {
            'diff',
            source = function()
              local signs = vim.b.gitsigns_status_dict
              return signs and { added = signs.added, modified = signs.changed, removed = signs.removed }
            end,
            symbols = { added = ' ', modified = ' ', removed = ' ' },
          },
        },
        lualine_c = { { 'diagnostics' } },

        lualine_x = {
          {
            lazy_status.updates,
            cond = lazy_status.has_updates,
            color = { fg = 'orange' },
          },
          { 'fileformat' },
        },
        lualine_y = { { 'filetype' } },
        lualine_z = { { 'progress' } },
      },
      extensions = {
        'oil',
        'quickfix',
        'man',
        'mason',
        'lazy',
      },
    }

    local waiting = false
    local function refresh()
      local mode = vim.api.nvim_get_mode().mode
      -- 'r' is a message or a question on screen, which lualine calls REPLACE. No event says when it ends.
      waiting = mode:sub(1, 1) == 'r'
      if waiting then
        vim.defer_fn(refresh, 100)
      end
      if mode ~= 'r' then
        lualine.refresh { force = true, scope = 'window', place = { 'statusline' } }
      end
    end
    vim.api.nvim_create_autocmd({
      'BufEnter',
      'BufWritePost',
      'CursorMoved',
      'CursorMovedI',
      'DiagnosticChanged',
      'FileType',
      'FocusGained',
      'ModeChanged',
      'User', -- gitsigns
      'WinEnter',
    }, {
      group = vim.api.nvim_create_augroup('StatuslineRefresh', { clear = true }),
      callback = function()
        if not waiting then
          waiting = true
          vim.schedule(refresh)
        end
      end,
      desc = 'Refresh the status line',
    })
  end,
}
