-- Mappings. Two-key <Leader> scheme: first key is a group, second the action.
-- Lowercase second key is global, uppercase is local/alternative.

-- General ====================================================================
local nmap = function(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { desc = desc }) end

nmap('[p', '<Cmd>exe "iput! " . v:register<CR>', 'Paste Above')
nmap(']p', '<Cmd>exe "iput "  . v:register<CR>', 'Paste Below')

-- Window navigation shared with tmux panes (vim-tmux-navigator)
nmap('<C-h>', '<Cmd>TmuxNavigateLeft<CR>', 'Go to left window/pane')
nmap('<C-j>', '<Cmd>TmuxNavigateDown<CR>', 'Go to lower window/pane')
nmap('<C-k>', '<Cmd>TmuxNavigateUp<CR>', 'Go to upper window/pane')
nmap('<C-l>', '<Cmd>TmuxNavigateRight<CR>', 'Go to right window/pane')

-- Leader groups ==============================================================
Config.leader_group_clues = {
  { mode = 'n', keys = '<Leader>b', desc = '+Buffer' },
  { mode = 'n', keys = '<Leader>d', desc = '+Debug' },
  { mode = 'n', keys = '<Leader>e', desc = '+Explore/Edit' },
  { mode = 'n', keys = '<Leader>f', desc = '+Find' },
  { mode = 'n', keys = '<Leader>g', desc = '+Git' },
  { mode = 'n', keys = '<Leader>l', desc = '+Language' },
  { mode = 'n', keys = '<Leader>o', desc = '+Other' },
  { mode = 'n', keys = '<Leader>t', desc = '+Terminal' },

  { mode = 'x', keys = '<Leader>g', desc = '+Git' },
  { mode = 'x', keys = '<Leader>l', desc = '+Language' },
}

-- stylua: ignore start
local nmap_leader = function(suffix, rhs, desc)
  vim.keymap.set('n', '<Leader>' .. suffix, rhs, { desc = desc })
end
local xmap_leader = function(suffix, rhs, desc)
  vim.keymap.set('x', '<Leader>' .. suffix, rhs, { desc = desc })
end

-- b is for 'Buffer'
nmap_leader('ba', '<Cmd>b#<CR>',                                 'Alternate')
nmap_leader('bd', '<Cmd>lua MiniBufremove.delete()<CR>',         'Delete')
nmap_leader('bD', '<Cmd>lua MiniBufremove.delete(0, true)<CR>',  'Delete!')
nmap_leader('bs', function() vim.api.nvim_win_set_buf(0, vim.api.nvim_create_buf(true, true)) end, 'Scratch')
nmap_leader('bw', '<Cmd>lua MiniBufremove.wipeout()<CR>',        'Wipeout')
nmap_leader('bW', '<Cmd>lua MiniBufremove.wipeout(0, true)<CR>', 'Wipeout!')

-- d is for 'Debug' (nvim-dap)
nmap_leader('db', '<Cmd>lua require("dap").toggle_breakpoint()<CR>',  'Toggle breakpoint')
nmap_leader('dB', function()
  vim.ui.input({ prompt = 'Condition: ' }, function(c)
    if c then require('dap').set_breakpoint(c) end
  end)
end,                                                                  'Conditional breakpoint')
nmap_leader('dc', '<Cmd>lua require("dap").continue()<CR>',           'Continue / start')
nmap_leader('dC', '<Cmd>lua require("dap").run_to_cursor()<CR>',      'Run to cursor')
nmap_leader('di', '<Cmd>lua require("dap").step_into()<CR>',          'Step into')
nmap_leader('do', '<Cmd>lua require("dap").step_over()<CR>',          'Step over')
nmap_leader('dO', '<Cmd>lua require("dap").step_out()<CR>',           'Step out')
nmap_leader('dl', '<Cmd>lua require("dap").run_last()<CR>',           'Run last')
nmap_leader('dr', '<Cmd>lua require("dap").repl.toggle()<CR>',        'REPL')
nmap_leader('ds', '<Cmd>lua require("dap.ui.widgets").centered_float(require("dap.ui.widgets").scopes)<CR>', 'Scopes')
nmap_leader('df', '<Cmd>lua require("dap.ui.widgets").centered_float(require("dap.ui.widgets").frames)<CR>', 'Frames')
nmap_leader('dt', '<Cmd>lua require("dap").terminate()<CR>',          'Terminate')

-- e is for 'Explore' and 'Edit'
-- The installed config is read-only, so edit the copy in the repository.
local edit_config = function(path)
  return string.format('<Cmd>edit %s/%s<CR>', Config.source_dir, path)
end
nmap_leader('ed', '<Cmd>lua MiniFiles.open()<CR>',          'Directory')
nmap_leader('ef', '<Cmd>lua MiniFiles.open(vim.api.nvim_buf_get_name(0))<CR>', 'File directory')
nmap_leader('ei', edit_config('init.lua'),                   'init.lua')
nmap_leader('ek', edit_config('plugin/20_keymaps.lua'),     'Keymaps config')
nmap_leader('el', edit_config('plugin/50_lsp.lua'),         'LSP config')
nmap_leader('em', edit_config('plugin/30_mini.lua'),        'MINI config')
nmap_leader('en', '<Cmd>lua MiniNotify.show_history()<CR>', 'Notifications')
nmap_leader('eo', edit_config('plugin/10_options.lua'),     'Options config')
nmap_leader('ep', edit_config('plugin/40_plugins.lua'),     'Plugins config')
nmap_leader('eq', function()
  vim.cmd(vim.fn.getqflist({ winid = true }).winid ~= 0 and 'cclose' or 'copen')
end,                                                        'Quickfix list')

-- f is for 'Fuzzy Find' (mini.pick)
nmap_leader('f/', '<Cmd>Pick history scope="/"<CR>',            '"/" history')
nmap_leader('f:', '<Cmd>Pick history scope=":"<CR>',            '":" history')
nmap_leader('fb', '<Cmd>Pick buffers<CR>',                      'Buffers')
nmap_leader('fc', '<Cmd>Pick git_commits<CR>',                  'Commits (all)')
nmap_leader('fC', '<Cmd>Pick git_commits path="%"<CR>',         'Commits (buf)')
nmap_leader('fd', '<Cmd>Pick diagnostic scope="all"<CR>',       'Diagnostic workspace')
nmap_leader('fD', '<Cmd>Pick diagnostic scope="current"<CR>',   'Diagnostic buffer')
nmap_leader('ff', '<Cmd>Pick files<CR>',                        'Files')
nmap_leader('fg', '<Cmd>Pick grep_live<CR>',                    'Grep live')
nmap_leader('fG', '<Cmd>Pick grep pattern="<cword>"<CR>',       'Grep current word')
nmap_leader('fh', '<Cmd>Pick help<CR>',                         'Help tags')
nmap_leader('fl', '<Cmd>Pick buf_lines scope="all"<CR>',        'Lines (all)')
nmap_leader('fL', '<Cmd>Pick buf_lines scope="current"<CR>',    'Lines (buf)')
nmap_leader('fm', '<Cmd>Pick git_hunks<CR>',                    'Modified hunks (all)')
nmap_leader('fr', '<Cmd>Pick resume<CR>',                       'Resume')
nmap_leader('fR', '<Cmd>Pick lsp scope="references"<CR>',       'References (LSP)')
nmap_leader('fs', '<Cmd>Pick lsp scope="workspace_symbol_live"<CR>', 'Symbols workspace (live)')
nmap_leader('fS', '<Cmd>Pick lsp scope="document_symbol"<CR>',  'Symbols document')

-- g is for 'Git'
local git_log = [[Git log --pretty=format:\%h\ \%as\ │\ \%s --topo-order]]
nmap_leader('ga', '<Cmd>Git diff --cached<CR>',             'Added diff')
nmap_leader('gc', '<Cmd>Git commit<CR>',                    'Commit')
nmap_leader('gC', '<Cmd>Git commit --amend<CR>',            'Commit amend')
nmap_leader('gd', '<Cmd>Git diff<CR>',                      'Diff')
nmap_leader('gD', '<Cmd>Git diff -- %<CR>',                 'Diff buffer')
nmap_leader('gl', '<Cmd>' .. git_log .. '<CR>',             'Log')
nmap_leader('gL', '<Cmd>' .. git_log .. ' --follow -- %<CR>', 'Log buffer')
nmap_leader('go', '<Cmd>lua MiniDiff.toggle_overlay()<CR>', 'Toggle overlay')
nmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>',  'Show at cursor')
xmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>',  'Show at selection')

-- l is for 'Language'. Neovim's defaults still work too: `gra` code action,
-- `grn` rename, `grr` references, `gri` implementation, `grt` type, `K` hover.
nmap_leader('la', '<Cmd>lua vim.lsp.buf.code_action()<CR>',     'Actions')
nmap_leader('ld', '<Cmd>lua vim.diagnostic.open_float()<CR>',   'Diagnostic popup')
nmap_leader('lf', function() Config.format() end,               'Format')
nmap_leader('lF', function() Config.toggle_autoformat() end,    'Toggle format on save')
nmap_leader('lh', '<Cmd>lua vim.lsp.buf.hover()<CR>',           'Hover')
nmap_leader('lH', function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
end,                                                            'Toggle inlay hints')
nmap_leader('li', '<Cmd>lua vim.lsp.buf.implementation()<CR>',  'Implementation')
nmap_leader('ll', '<Cmd>lua vim.lsp.codelens.run()<CR>',        'Lens')
nmap_leader('lr', '<Cmd>lua vim.lsp.buf.rename()<CR>',          'Rename')
nmap_leader('lR', '<Cmd>lua vim.lsp.buf.references()<CR>',      'References')
nmap_leader('ls', '<Cmd>lua vim.lsp.buf.definition()<CR>',      'Source definition')
nmap_leader('lt', '<Cmd>lua vim.lsp.buf.type_definition()<CR>', 'Type definition')
xmap_leader('lf', function() Config.format() end,               'Format selection')

-- o is for 'Other'
nmap_leader('oz', '<Cmd>lua MiniMisc.zoom()<CR>',          'Zoom toggle')
nmap_leader('ot', '<Cmd>lua MiniTrailspace.trim()<CR>',    'Trim trailspace')

-- t is for 'Terminal'
nmap_leader('tT', '<Cmd>horizontal term<CR>', 'Terminal (horizontal)')
nmap_leader('tt', '<Cmd>vertical term<CR>',   'Terminal (vertical)')
-- stylua: ignore end
