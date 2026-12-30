return {
  'folke/which-key.nvim',
  event = 'VeryLazy',
  opts = {
    preset = 'helix',
    delay = 300,
    spec = {
      { '<leader>b', group = 'buffer' },
      { '<leader>c', group = 'code' },
      { '<leader>cp', group = 'npm package' },
      { '<leader>g', group = 'git' },
      { '<leader>h', group = 'git hunk' },
      { '<leader>o', group = 'open/search' },
      { '<leader>og', group = 'git' },
      { '<leader>r', group = 'rename/replace/rust' },
      { '<leader>s', group = 'split/session' },
      { '<leader>t', group = 'toggle' },
      { '<leader>u', group = 'utils' },
      { 'gr', group = 'LSP goto/actions' },
      { ']', group = 'next' },
      { '[', group = 'prev' },
    },
  },
  config = function(_, opts)
    -- It looks for a missed mode change 20 times a second, for as long as Neovim is open.
    -- 4 times will do.
    local known = {}
    vim.uv.walk(function(handle)
      known[tostring(handle)] = true
    end)
    require('which-key').setup(opts)
    vim.schedule(function()
      vim.uv.walk(function(handle)
        if not known[tostring(handle)] and handle:get_type() == 'timer' and handle:get_repeat() == 50 then
          handle:set_repeat(250)
        end
      end)
    end)
  end,
}
