-- Built-in Neovim behavior. See `:h 'xxx'` for any option.

-- stylua: ignore start
-- General ====================================================================
vim.g.mapleader = ' '

vim.o.mouse       = 'a'
vim.o.mousescroll = 'ver:25,hor:6'
vim.o.switchbuf   = 'usetab'
vim.o.undofile    = true      -- Persistent undo (stored in stdpath('state'))
vim.o.swapfile    = false
vim.o.confirm     = true      -- Ask instead of failing on unsaved changes
vim.o.autowrite   = true
vim.o.updatetime  = 300
vim.o.timeoutlen  = 300
vim.o.jumpoptions = 'view'
vim.o.shada       = "'100,<50,s10,:1000,/100,@100,h"

-- Over SSH the useful clipboard is on the other end: leave registers unhooked
-- so `"+y` goes through Neovim's OSC 52 fallback.
vim.o.clipboard = vim.env.SSH_TTY and '' or 'unnamedplus'

-- UI =========================================================================
vim.o.breakindent    = true
vim.o.breakindentopt = 'list:-1'
vim.o.cursorline     = true
vim.o.cursorlineopt  = 'screenline,number'
vim.o.linebreak      = true
vim.o.list           = true
vim.o.number         = true
vim.o.relativenumber = true
vim.o.pumborder      = 'single'
vim.o.pumheight      = 10
vim.o.pummaxwidth    = 100
vim.o.ruler          = false
vim.o.scrolloff      = 10
vim.o.sidescrolloff  = 8
vim.o.shortmess      = 'CFOSWaco'
vim.o.showmode       = false
vim.o.signcolumn     = 'yes'
vim.o.smoothscroll   = true
vim.o.splitbelow     = true
vim.o.splitkeep      = 'screen'
vim.o.splitright     = true
vim.o.winborder      = 'single'
vim.o.wrap           = false
vim.o.laststatus     = 3      -- Global statusline

vim.o.fillchars = 'eob: ,fold:╌'
vim.o.listchars = 'extends:…,nbsp:␣,precedes:…,tab:> '

-- Folds: tree-sitter based, nothing folded on open. Without a parser there are
-- simply no folds.
vim.o.foldmethod  = 'expr'
vim.o.foldexpr    = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldlevel   = 99
vim.o.foldtext    = ''

-- Editing ====================================================================
vim.o.autoindent    = true
vim.o.expandtab     = true
vim.o.formatoptions = 'rqnl1j'
vim.o.hlsearch      = false
vim.o.ignorecase    = true
vim.o.incsearch     = true
vim.o.infercase     = true
vim.o.shiftround    = true
vim.o.shiftwidth    = 2
vim.o.smartcase     = true
vim.o.smartindent   = true
vim.o.spelloptions  = 'camel'
vim.o.tabstop       = 2
vim.o.virtualedit   = 'block'
vim.o.iskeyword     = '@,48-57,_,192-255,-'
vim.o.grepprg       = 'rg --vimgrep'
vim.o.grepformat    = '%f:%l:%c:%m'

vim.o.complete        = '.,w,b,kspell'
vim.o.completeopt     = 'menuone,noselect,fuzzy,nosort'
vim.o.completetimeout = 100

vim.opt.diffopt:append('linematch:60')
-- stylua: ignore end

-- Autocommands ===============================================================

-- Do on `FileType` to override filetype plugins.
Config.new_autocmd('FileType', nil, function()
  vim.cmd('setlocal formatoptions-=c formatoptions-=o')
end, "Proper 'formatoptions'")

Config.new_autocmd({ 'FocusGained', 'TermClose', 'TermLeave' }, nil, function()
  if vim.o.buftype ~= 'nofile' then vim.cmd('checktime') end
end, 'Reload files changed outside')

Config.new_autocmd('FileType', { 'text', 'markdown', 'gitcommit', 'typst' }, function()
  vim.wo.wrap = true
  vim.wo.spell = true
end, 'Wrap and spell for prose')

-- Diagnostics ================================================================
Config.later(function()
  vim.diagnostic.config({
    signs = { priority = 9999, severity = { min = 'WARN', max = 'ERROR' } },
    underline = { severity = { min = 'HINT', max = 'ERROR' } },
    virtual_lines = false,
    virtual_text = { current_line = true, severity = { min = 'ERROR', max = 'ERROR' } },
    update_in_insert = false,
  })
end)
