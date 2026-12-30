return {
  'akinsho/bufferline.nvim',
  lazy = false,
  dependencies = { 'nvim-tree/nvim-web-devicons' },
  opts = {
    options = {
      separator_style = 'slant',
      indicator = {
        style = 'underline',
      },
      hover = {
        enabled = true,
        delay = 200,
        reveal = { 'close' },
      },
      diagnostics = 'nvim_lsp',
      diagnostics_indicator = function(count, level, diagnostics_dict, context)
        local s = ' '
        for e, n in pairs(diagnostics_dict) do
          local sym = e == 'error' and ' ' or (e == 'warning' and ' ' or ' ')
          s = s .. n .. sym
        end
        return s
      end,
    },
  },
  config = function(_, opts)
    require('bufferline').setup(opts)

    -- Neovim asks for the tabs again whenever the completion menu changes, twice for each key
    -- typed. While typing, they are worked out again only after something in them changed.
    local ui, work_out, tabs, unsaved = require 'bufferline.ui', nvim_bufferline, nil, nil
    function _G.nvim_bufferline()
      if not tabs or unsaved ~= vim.bo.modified or vim.api.nvim_get_mode().mode:sub(1, 1) ~= 'i' then
        tabs, unsaved = work_out(), vim.bo.modified
      end
      return tabs
    end

    local function forget()
      tabs = nil
    end
    local refresh = ui.refresh -- after a click, the pointer and its own commands
    function ui.refresh()
      forget()
      refresh()
    end
    vim.api.nvim_create_autocmd({
      'BufAdd',
      'BufDelete',
      'BufEnter',
      'BufFilePost',
      'ColorScheme',
      'DiagnosticChanged',
      'InsertEnter',
      'VimResized',
      'WinEnter',
    }, {
      group = vim.api.nvim_create_augroup('TabsWhileTyping', { clear = true }),
      callback = forget,
      desc = 'Work the tabs out again',
    })
  end,
}
