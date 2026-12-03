-- Prefer the project's TypeScript over the one bundled with vtsls
return {
  settings = {
    vtsls = { autoUseWorkspaceTsdk = true },
  },
}
