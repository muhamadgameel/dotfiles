-- Follows the desktop theme. quickshell (services/ThemeSync.qml) writes the
-- theme's name to a file and replaces it at each switch, so the watch is on the
-- directory. Without the file, as on macOS, the scheme is kanagawa.
local dir = (vim.env.XDG_STATE_HOME or vim.fn.expand '~/.local/state') .. '/quickshell'
local schemes = {
  ['catppuccin-mocha'] = 'catppuccin-mocha',
  ['catppuccin-macchiato'] = 'catppuccin-macchiato',
  ['catppuccin-latte'] = 'catppuccin-latte',
  ['tokyo-night'] = 'tokyonight-night',
  ['tokyo-night-storm'] = 'tokyonight-storm',
  gruvbox = 'gruvbox',
  nord = 'nord',
  everforest = 'everforest',
  ['rose-pine'] = 'rose-pine-main',
  kanagawa = 'kanagawa',
}
local current

local function follow()
  local file = io.open(dir .. '/theme-name')
  local name = file and file:read '*l'
  if file then
    file:close()
  end
  local scheme = schemes[name] or 'kanagawa'
  if scheme == current then
    return
  end
  -- Several schemes have a light variant and would keep it after latte.
  vim.o.background = scheme == 'catppuccin-latte' and 'light' or 'dark'
  if pcall(vim.cmd.colorscheme, scheme) then
    current = scheme
  end
end

local function watch()
  follow()
  local event = vim.uv.new_fs_event()
  if event then
    event:start(
      dir,
      {},
      vim.schedule_wrap(function(_, changed)
        if changed == 'theme-name' then
          follow()
        end
      end)
    )
  end
end

-- lazy.nvim loads a scheme's plugin when the scheme is first used.
return {
  {
    'rebelot/kanagawa.nvim',
    -- init runs before the other plugins load, so they start on the right colours.
    init = watch,
    opts = {
      dimInactive = true,
      overrides = function(colors)
        local theme = colors.theme
        return {
          Pmenu = { fg = theme.ui.shade0, bg = theme.ui.bg_p1 },
          PmenuSel = { fg = 'NONE', bg = theme.ui.bg_p2 },
          PmenuSbar = { bg = theme.ui.bg_m1 },
          PmenuThumb = { bg = theme.ui.bg_p2 },
        }
      end,
      background = { dark = 'wave', light = 'lotus' },
    },
  },
  { 'folke/tokyonight.nvim' },
  { 'catppuccin/nvim', name = 'catppuccin' },
  { 'ellisonleao/gruvbox.nvim' },
  { 'gbprod/nord.nvim' },
  { 'sainnhe/everforest' },
  { 'rose-pine/neovim', name = 'rose-pine' },
}
