-- jdtls is started by nvim-jdtls, not `vim.lsp.enable()`. Runs for each Java
-- buffer; `start_or_attach` reuses the client of the same project.
local ok, jdtls = pcall(require, 'jdtls')
if not ok then return end

-- Outer list = priority: build-tool roots (the topmost wins for multi-module
-- projects) before per-module files before '.git'.
local root = vim.fs.root(0, {
  { 'mvnw', 'gradlew', 'settings.gradle', 'settings.gradle.kts' },
  { 'pom.xml', 'build.gradle', 'build.gradle.kts' },
  '.git',
})
if not root then return end

-- One workspace (index) per project, outside of the project itself
local workspace = vim.fn.stdpath('cache') .. '/jdtls/' .. root:gsub('[/\\:]', '_')

-- Debugging needs the java-debug jar; NVIM_JAVA_DEBUG_DIR is set by the Nix
-- wrapper (see docs/neovim.md). Everything else works without it.
local bundles = {}
local debug_dir = vim.env.NVIM_JAVA_DEBUG_DIR
if debug_dir then
  vim.list_extend(bundles, vim.fn.glob(debug_dir .. '/com.microsoft.java.debug.plugin-*.jar', false, true))
end

local capabilities = vim.lsp.protocol.make_client_capabilities()
if _G.MiniCompletion then
  capabilities = vim.tbl_deep_extend('force', capabilities, MiniCompletion.get_lsp_capabilities())
end

jdtls.start_or_attach({
  cmd = { 'jdtls', '-data', workspace },
  root_dir = root,
  capabilities = capabilities,
  init_options = { bundles = bundles },
  on_attach = function(_, buf)
    if #bundles > 0 then
      jdtls.setup_dap({ hotcodereplace = 'auto' })
      require('jdtls.dap').setup_dap_main_class_configs()
    end
    local map = function(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { buffer = buf, desc = desc }) end
    map('<Leader>lo', jdtls.organize_imports, 'Organize imports')
    map('<Leader>lv', jdtls.extract_variable, 'Extract variable')
    map('<Leader>lm', jdtls.extract_method, 'Extract method')
  end,
})
