-- Language servers and formatting. The servers themselves come from $PATH
-- (see default.nix and workstation.nix; project dev shells take precedence when launched through
-- direnv). Settings for individual servers live in 'after/lsp/<server>.lua'.
-- Troubleshoot with `:checkhealth vim.lsp`.
local now_if_args, later = Config.now_if_args, Config.later

now_if_args(function()
  -- Not listed: 'jdtls'. It is started by nvim-jdtls, enabling it here too would
  -- attach a second client.
  vim.lsp.enable({
    'rust_analyzer', -- Rust
    'zls', -- Zig
    'clangd', -- C
    'astro', -- Astro
    'vtsls', -- TypeScript / JavaScript
    'html', 'cssls', 'jsonls', -- vscode-langservers-extracted
    'tailwindcss',
    'eslint', -- only attaches in projects with an ESLint config
    'biome', -- only attaches in projects with a biome.json
    'nixd', 'lua_ls',
  })
end)

-- Formatting =================================================================
-- Format on save, toggled with `<Leader>lF`. Which formatter runs:
-- - Rust, Zig, Java: the language server (rustfmt, `zig fmt`, Eclipse style).
--   Java is not formatted on save, so unconfigured projects are not rewritten.
-- - C: clang-format, and only in projects that have a '.clang-format'.
-- - Web: Biome in projects with 'biome.json', otherwise Prettier. Astro needs
--   the project's own Prettier (with prettier-plugin-astro).
-- - Lua: stylua, Nix: nixfmt.
local biome_root = function(buf) return vim.fs.root(buf, { 'biome.json', 'biome.jsonc' }) end

local web_formatter = function(buf)
  return biome_root(buf) and { 'biome' } or { 'prettier' }
end

local astro_formatter = function(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  local local_prettier = vim.fs.find('node_modules/.bin/prettier', { upward = true, path = name })[1]
  return local_prettier and { 'prettier' } or {}
end

-- Filetypes where the language server must never be used as a fallback
local never_lsp = { c = true, cpp = true, astro = true }
local never_lsp_on_save = { java = true }

Config.format_opts = function(buf, on_save)
  local ft = vim.bo[buf].filetype
  local no_lsp = never_lsp[ft] or (on_save and never_lsp_on_save[ft])
  return { timeout_ms = 3000, lsp_format = no_lsp and 'never' or 'fallback' }
end

-- Format the buffer, or the selection in Visual mode
Config.format = function()
  local opts = Config.format_opts(0, false)
  if vim.fn.mode():find('^[vV\22]') then
    local l1, l2 = vim.fn.line('v'), vim.fn.line('.')
    if l1 > l2 then l1, l2 = l2, l1 end
    opts.range = { start = { l1, 0 }, ['end'] = { l2, #vim.fn.getline(l2) } }
    vim.cmd('normal! \27')
  end
  require('conform').format(opts)
end

Config.toggle_autoformat = function()
  vim.g.disable_autoformat = not vim.g.disable_autoformat
  vim.notify('Format on save: ' .. (vim.g.disable_autoformat and 'off' or 'on'))
end

later(function()
  require('conform').setup({
    formatters_by_ft = {
      c = { 'clang-format' },
      cpp = { 'clang-format' },
      lua = { 'stylua' },
      nix = { 'nixfmt' },
      javascript = web_formatter,
      javascriptreact = web_formatter,
      typescript = web_formatter,
      typescriptreact = web_formatter,
      css = web_formatter,
      html = web_formatter,
      json = web_formatter,
      jsonc = web_formatter,
      astro = astro_formatter,
    },
    formatters = {
      ['clang-format'] = {
        condition = function(_, ctx)
          return vim.fs.root(ctx.dirname, { '.clang-format', '_clang-format' }) ~= nil
        end,
      },
    },
    format_on_save = function(buf)
      if vim.g.disable_autoformat or vim.b[buf].disable_autoformat then return end
      return Config.format_opts(buf, true)
    end,
  })
end)
