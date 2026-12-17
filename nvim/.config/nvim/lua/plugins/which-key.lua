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
}
