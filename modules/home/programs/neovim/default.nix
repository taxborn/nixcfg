{ pkgs, ... }:
{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    vimAlias = true;
    withPython3 = false;
    withRuby = false;
    plugins = with pkgs.vimPlugins; [
      conform-nvim
      friendly-snippets
      mini-nvim
      nvim-dap
      nvim-jdtls
      nvim-lspconfig
      (nvim-treesitter.withPlugins (
        p: with p; [
          astro
          bash
          c
          cpp
          css
          diff
          git_config
          gitcommit
          html
          java
          javascript
          json
          lua
          markdown
          markdown_inline
          nix
          rust
          toml
          tsx
          typescript
          vimdoc
          yaml
          zig
        ]
      ))
      nvim-treesitter-textobjects
      vim-tmux-navigator
    ];
    extraPackages = with pkgs; [
      nixd
      nixfmt
    ];
    initLua = builtins.readFile ./init.lua;
  };

  xdg.configFile = {
    "nvim/after" = {
      source = ./after;
      recursive = true;
    };
    "nvim/plugin" = {
      source = ./plugin;
      recursive = true;
    };
  };
}
