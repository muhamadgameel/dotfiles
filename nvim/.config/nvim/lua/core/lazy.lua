local lazypath = vim.fn.stdpath 'data' .. '/lazy/lazy.nvim'

if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = 'https://github.com/folke/lazy.nvim.git'
  local out = vim.fn.system { 'git', 'clone', '--filter=blob:none', '--branch=stable', lazyrepo, lazypath }
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { 'Failed to clone lazy.nvim:\n', 'ErrorMsg' },
      { out, 'WarningMsg' },
      { '\nPress any key to exit...' },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end

-- Set lazy nvim runtime path, where to find it
vim.opt.rtp:prepend(lazypath)

require('lazy').setup {
  spec = { { import = 'plugins' } },
  -- Lazy by default; plugins that must be present at startup opt out with lazy = false
  defaults = { lazy = true },
  install = { colorscheme = { 'kanagawa' } },
  change_detection = { notify = false },
  performance = {
    rtp = {
      disabled_plugins = {
        'netrwPlugin',
        'gzip',
        'tarPlugin',
        'zip',
        'tutor',
      },
    },
  },
  ui = {
    icons = {
      cmd = '⌘',
      config = '🛠',
      event = '📅',
      ft = '📂',
      init = '⚙',
      keys = '',
      plugin = '🔌',
      runtime = '💻',
      require = '🌙',
      source = '📄',
      start = '🚀',
      task = '📌',
      lazy = '💤 ',
    },
  },
}

-- Plugins that work on a file load on this event, once its text is on the screen.
-- Set up here, after lazy.nvim turned filetypes on, so that the colours come first.
vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = vim.api.nvim_create_augroup('FileShown', { clear = true }),
  once = true,
  callback = vim.schedule_wrap(function()
    vim.api.nvim_exec_autocmds('User', { pattern = 'FileShown' })
  end),
  desc = 'Load the plugins that work on a file',
})
