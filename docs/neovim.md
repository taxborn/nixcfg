# neovim

A [mini.nvim](https://github.com/nvim-mini/mini.nvim) config (structure borrowed
from MiniMax) for the owner on every host, in `modules/home/programs/neovim/`.

```
default.nix              plugins, tree-sitter parsers, Nix tooling (all hosts)
workstation.nix          language servers, formatters, debuggers (workstations)
init.lua                 helpers
plugin/10_options.lua    options, diagnostics
plugin/20_keymaps.lua    <Leader> groups: b d e f g l o t
plugin/30_mini.lua       mini.nvim modules
plugin/40_plugins.lua    tree-sitter, nvim-dap
plugin/50_lsp.lua        servers to enable, formatting (conform)
after/lsp/*.lua          per-server settings
after/ftplugin/java.lua  jdtls via nvim-jdtls
```

## changing it

The colorscheme comes from catppuccin/nix (`autoEnable`), not from the Lua.

Plugins and parsers come from nixpkgs, so `flake.lock` pins them. There is no
`vim.pack` and nothing is downloaded at runtime. The installed config is in the
store: edit the files here and rebuild. The `<Leader>e` edit maps open this
checkout at `~/dev/nixcfg`.

A new tree-sitter language is added twice, in `default.nix` and in the list in
`plugin/40_plugins.lua`.

## servers

Servers get the same config and plugins, but only `nixd` and `nixfmt`. Opening a
Rust, Zig, C, Java or web file there may warn about a missing server (Tailwind
also does for Markdown) and otherwise
works. Tools are appended to `PATH`, so a direnv dev shell takes precedence.

## behaviour

- **Formatting** runs on save. `<Leader>lF` toggles it. Rust and Zig use the
  language server. C uses clang-format, only in projects with `.clang-format`.
  Web files use Biome when `biome.json` exists, else Prettier. Astro only uses
  the project's own Prettier. Java is manual (`<Leader>lf`).
- **Java.** `after/ftplugin/java.lua` starts `jdtls`, not `vim.lsp.enable`.
  Workspaces are in `stdpath('cache')/jdtls`.
- **Astro** needs a TypeScript SDK: the project's `node_modules/typescript`,
  else `$NVIM_TSDK`. That is `typescript_5`, because TypeScript 7 dropped
  `tsserverlibrary.js`.
- **Debugging** is under `<Leader>d`. codelldb for C, C++, Rust and Zig,
  java-debug (`$NVIM_JAVA_DEBUG_DIR`) for Java.
- **Undo** history is in `stdpath('state')`.
- **Health:** `:checkhealth vim.lsp`, `:checkhealth nvim-treesitter`.
