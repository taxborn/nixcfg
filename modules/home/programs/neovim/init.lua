-- mini.nvim based config. Plugins come from Nix (see default.nix).
-- Layout and behaviour: docs/neovim.md

-- Must be set before the plugin is sourced.
vim.g.tmux_navigator_no_mappings = 1

_G.Config = {}
Config.source_dir = vim.fn.expand('~/dev/nixcfg/modules/home/programs/neovim')

local gr = vim.api.nvim_create_augroup('custom-config', {})
Config.new_autocmd = function(event, pattern, callback, desc)
  vim.api.nvim_create_autocmd(event, { group = gr, pattern = pattern, callback = callback, desc = desc })
end

-- Loading helpers: `now` runs immediately, `later` after the first draw,
-- `now_if_args` is `now` only when started like `nvim path/to/file`.
local misc = require('mini.misc')
Config.now = function(f) misc.safely('now', f) end
Config.later = function(f) misc.safely('later', f) end
Config.now_if_args = vim.fn.argc(-1) > 0 and Config.now or Config.later
