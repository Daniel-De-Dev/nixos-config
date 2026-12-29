-- TODO: Review Harper 3.3 LSP configuration and set the preferred
-- English dialect (e.g. British English) using supported settings.
-- Test context-aware spelling and grammar for Typst, technical writing
-- and Git commit prefixes; add project dictionary/rule exceptions only
-- for verified false positives (avoid blanket disabling of checks).
---@type vim.lsp.Config
return {
  cmd = { 'harper-ls', '--stdio' },
  filetypes = {
    'asciidoc',
    'c',
    'cpp',
    'cs',
    'gitcommit',
    'go',
    'html',
    'java',
    'javascript',
    'lua',
    'markdown',
    'nix',
    'python',
    'ruby',
    'rust',
    'swift',
    'tex',
    'toml',
    'typescript',
    'typescriptreact',
    'haskell',
    'cmake',
    'typst',
    'php',
    'dart',
    'clojure',
    'sh',
  },
  root_markers = { '.harper-dictionary.txt', '.git' },
}
