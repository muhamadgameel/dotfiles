-- Python files would start python three times to look for pynvim, which no plugin here needs
vim.g.loaded_python3_provider = 0
require 'core.options'
require 'core.keymaps'
require 'core.autocmd'
require 'core.lazy'
