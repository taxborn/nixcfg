-- astro-ls needs a TypeScript SDK: the project's own if it has one, otherwise
-- $NVIM_TSDK (TypeScript <= 6, set by the Nix wrapper; TS 7 has no tsserverlibrary).
return {
  before_init = function(_, config)
    local ts = vim.tbl_get(config, 'init_options', 'typescript')
    if not ts or ts.tsdk then return end
    local tsdk = require('lspconfig.util').get_typescript_server_path(config.root_dir)
    ts.tsdk = tsdk ~= '' and tsdk or vim.env.NVIM_TSDK
  end,
}
