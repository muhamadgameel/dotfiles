-- Highlight yanked and pasted text
vim.api.nvim_create_autocmd({ 'TextYankPost', 'TextPutPost' }, {
  group = vim.api.nvim_create_augroup('highlight-yank', { clear = true }),
  callback = function()
    vim.hl.hl_op { timeout = 200 }
  end,
  desc = 'Highlight yanked and pasted text',
})

-- Enable spell checking for markdown and text files
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('SpellCheck', { clear = true }),
  pattern = { 'markdown', 'text' },
  callback = function()
    vim.opt_local.spell = true
  end,
  desc = 'Enable spell check',
})

-- Where names are kebab-case, a dash is part of the word. Elsewhere it is a
-- minus, and `price-1` is two words.
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('KebabWords', { clear = true }),
  pattern = { 'css', 'scss', 'sass', 'less', 'html', 'sh', 'bash', 'zsh' },
  callback = function()
    vim.opt_local.iskeyword:append '-'
  end,
  desc = 'A dash is part of a word',
})

-- An undo file would keep a secret after it is gone from the file. A command edited with
-- Ctrl+X Ctrl+E lies under /tmp.
vim.api.nvim_create_autocmd({ 'BufReadPre', 'BufWritePre' }, {
  group = vim.api.nvim_create_augroup('NoUndoFile', { clear = true }),
  pattern = {
    '.env',
    '.env.*',
    '*.env',
    '*.pem',
    '*.key',
    '.netrc',
    '.npmrc',
    '.pgpass',
    '*credentials*',
    '*secret*',
    '*/.ssh/*',
    '*/.aws/*',
    '/tmp/*',
    '/dev/shm/*',
    '/run/user/*',
  },
  callback = function()
    vim.opt_local.undofile = false
  end,
  desc = 'Keep no undo history of secrets on disk',
})

-- Restore cursor position when reopening a file
vim.api.nvim_create_autocmd('BufReadPost', {
  group = vim.api.nvim_create_augroup('RestoreCursorPosition', { clear = true }),
  callback = function(args)
    -- 'filetype' isn't set yet here. A commit or rebase message is a new one
    -- each time, and a diff starts at the top.
    local ft = vim.filetype.match { buf = args.buf } or ''
    if vim.wo.diff or ft:find 'commit' or ft == 'gitrebase' then
      return
    end
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local line_count = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= line_count then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
  desc = 'Restore cursor to last position on file open',
})

-- Close special buffers with q
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('CloseWithQ', { clear = true }),
  pattern = { 'help', 'man', 'qf', 'checkhealth', 'query' },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set('n', 'q', '<cmd>close<cr>', { buf = ev.buf, silent = true })
  end,
  desc = 'Close special buffers with q',
})
