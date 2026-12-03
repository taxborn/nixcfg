-- Plugins outside of mini.nvim.
local now_if_args, later = Config.now_if_args, Config.later

-- Tree-sitter ================================================================
-- Parsers are built by Nix: a new language goes here and in default.nix.
now_if_args(function()
  local languages = {
    'rust', 'zig', 'c', 'cpp', 'java',
    'astro', 'html', 'css', 'javascript', 'typescript', 'tsx', 'json',
    'nix', 'lua', 'vimdoc', 'markdown', 'markdown_inline',
    'toml', 'yaml', 'bash', 'diff', 'git_config', 'gitcommit',
  }
  local filetypes = {}
  for _, lang in ipairs(languages) do
    vim.list_extend(filetypes, vim.treesitter.language.get_filetypes(lang))
  end
  -- JSON with comments is parsed by the json parser
  vim.treesitter.language.register('json', 'jsonc')
  table.insert(filetypes, 'jsonc')

  Config.new_autocmd('FileType', filetypes, function(ev)
    vim.treesitter.start(ev.buf)
  end, 'Start tree-sitter')
end)

-- Debugging ==================================================================
-- Mappings are in the `<Leader>d` group. Java is wired in after/ftplugin/java.lua.
later(function()
  local dap = require('dap')

  -- `codelldb` comes from workstation.nix
  dap.adapters.codelldb = {
    type = 'server',
    port = '${port}',
    executable = { command = 'codelldb', args = { '--port', '${port}' } },
  }
  local launch = {
    name = 'Launch executable',
    type = 'codelldb',
    request = 'launch',
    program = function()
      return vim.fn.input('Executable: ', vim.fn.getcwd() .. '/', 'file')
    end,
    cwd = '${workspaceFolder}',
  }
  for _, ft in ipairs({ 'c', 'cpp', 'rust', 'zig' }) do
    dap.configurations[ft] = { launch }
  end

  vim.fn.sign_define('DapBreakpoint', { text = '●', texthl = 'DiagnosticError' })
  vim.fn.sign_define('DapStopped', { text = '▶', texthl = 'DiagnosticOk', linehl = 'Visual' })
end)
