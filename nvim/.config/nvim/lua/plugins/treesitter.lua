-- these are included with neovim:
-- (c, lua, vim, vimdoc, query, markdown, markdown_inline)
local languages = {
  'jsdoc',
  'json',
  'json5',
  'javascript',
  'typescript',
  'tsx',
  'html',
  'css',
  'bash',
  'python',
  'cpp',
  'rust',
  'zig',
  'go',
  'toml',
  'yaml',
  'git_config',
  'gitcommit',
  'gitignore',
  'ruby',
  'regex',
  'sql',
  'svelte',
  'xml',
  'graphql',
  'dockerfile',
  'qmldir',
  'qmljs',
  'zsh',
  'hyprlang',
  'diff',
  'git_rebase',
  'printf',
  'gomod',
  'gosum',
  'gowork',
  'kotlin',
  'groovy',
}

return {
  'nvim-treesitter/nvim-treesitter',
  branch = 'main',
  lazy = false,
  build = ':TSUpdate',
  config = function()
    require('nvim-treesitter').install(languages)

    -- Compiling a language's queries takes up to 150 ms (TSX), once per session. So a file
    -- shows first in the colours of Vim's own syntax files, and these follow.
    local compiled, waiting = {}, {}
    local expression, waits = 'v:lua.vim.treesitter.foldexpr()', nil

    -- Not in options.lua: a fold expression compiles them too. A window that compares
    -- files or has another fold method of its own keeps it.
    local function fold(buf)
      for _, win in ipairs(vim.fn.win_findbuf(buf)) do
        if vim.treesitter.highlighter.active[buf] and vim.wo[win].foldmethod == 'manual' then
          vim.wo[win][0].foldexpr = expression
          vim.wo[win][0].foldmethod = 'expr'
        end
      end
    end

    local function start(buf, language)
      compiled[language] = true
      vim.treesitter.start(buf, language)
      fold(buf)
      -- indentation, where the parser ships indent rules; the rest keep Vim's own
      if vim.treesitter.query.get_files(language, 'indents')[1] then
        vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end
    end

    local group = vim.api.nvim_create_augroup('treesitter.setup', {})
    vim.api.nvim_create_autocmd('BufWinEnter', {
      group = group,
      callback = function(args)
        fold(args.buf)
      end,
    })
    -- A session would work its folds out before its first paint, 75 ms for TSX. Without a
    -- closed fold to bring back, they wait for the colours too.
    vim.api.nvim_create_autocmd('SessionLoadPre', {
      group = group,
      callback = function()
        local ok, session = pcall(vim.fn.readblob, vim.v.this_session)
        if waits or not ok or session:find('normal! zc', 1, true) then
          return
        end
        waits = vim.treesitter.foldexpr
        vim.treesitter.foldexpr = function()
          return '0'
        end
      end,
    })
    vim.api.nvim_create_autocmd('SessionLoadPost', {
      group = group,
      callback = function()
        if not waits then
          return
        end
        vim.treesitter.foldexpr, waits = waits, nil
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          if vim.wo[win].foldmethod == 'expr' and vim.wo[win].foldexpr == expression then
            vim.wo[win][0].foldmethod = 'manual'
            fold(vim.api.nvim_win_get_buf(win))
          end
        end
      end,
    })
    vim.api.nvim_create_autocmd('FileType', {
      group = group,
      callback = function(args)
        local buf = args.buf
        local language = vim.treesitter.language.get_lang(args.match) or args.match
        if not vim.treesitter.language.add(language) then
          return
        end
        if compiled[language] then
          return start(buf, language)
        end

        local again = waiting[buf]
        waiting[buf] = language
        if again then
          return
        end
        local iskeyword = vim.bo[buf].iskeyword
        vim.schedule(function()
          language, waiting[buf] = waiting[buf], nil
          if vim.api.nvim_buf_is_loaded(buf) then
            vim.cmd.redraw() -- the status line is ready by now
            vim.bo[buf].iskeyword = iskeyword -- Vim's TypeScript syntax adds $ and #
            start(buf, language)
            vim.cmd.redraw() -- before the plugins that load next
          end
        end)
      end,
    })
  end,
}
