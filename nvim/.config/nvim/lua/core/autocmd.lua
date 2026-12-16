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
    vim.keymap.set('n', 'q', '<cmd>close<cr>', { buffer = ev.buf, silent = true })
  end,
  desc = 'Close special buffers with q',
})
