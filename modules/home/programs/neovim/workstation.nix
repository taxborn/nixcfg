{ pkgs, ... }:
{
  programs.neovim = {
    extraPackages = with pkgs; [
      astro-language-server
      biome
      clang-tools
      clippy
      jdk
      jdt-language-server
      lua-language-server
      prettier
      rust-analyzer
      rustfmt
      stylua
      tailwindcss-language-server
      vscode-extensions.vadimcn.vscode-lldb.adapter
      vscode-langservers-extracted
      vtsls
      zig
      zls
    ];
    extraWrapperArgs = [
      "--set"
      "NVIM_JAVA_DEBUG_DIR"
      "${pkgs.vscode-extensions.vscjava.vscode-java-debug}/share/vscode/extensions/vscjava.vscode-java-debug/server"
      "--set"
      "NVIM_TSDK"
      "${pkgs.typescript_5}/lib/node_modules/typescript/lib"
    ];
  };
}
