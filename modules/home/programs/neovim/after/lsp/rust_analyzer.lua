-- rust-analyzer. On Nix the packaged binary already points at the std sources
-- (RUST_SRC_PATH); in a devshell with another toolchain use its `rust-src`.
return {
  settings = {
    ['rust-analyzer'] = {
      check = { command = 'clippy' },
    },
  },
}
