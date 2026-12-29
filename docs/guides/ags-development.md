# AGS v3 desktop shell

## Development

From the repository root:

```sh
nix develop .#ags
nvim packages/ags-shell/src/app.ts
```

In Neovim, trust the repository's `.nvim.lua` when prompted (review it first,
then use `:trust`). `:LspInfo` / `:checkhealth vim.lsp` should show `ts_ls` and
`ags_eslint` for a source file. After running the dev shell once, the editor
can also find the Nix-wrapped servers through the generated symlink. Reenter
the dev shell after changing the AGS/Astal inputs or updating flakes.

```sh
cd packages/ags-shell
tsc --noEmit
eslint src --max-warnings=0
node --experimental-strip-types --test tests/*.test.mjs
```

To run directly from the source tree in a Wayland session, enter `nix develop
.#ags` and run `ags-shell-dev`. In another development-shell terminal:

## Validation before deployment

run:

```sh
nix build .#checks.x86_64-linux.ags-types
nix build .#checks.x86_64-linux.ags-lint
nix build .#checks.x86_64-linux.ags-search
nix build .#checks.x86_64-linux.ags-clipboard
nix build .#ags-shell
nix flake check
nix run .#hyprland -- --mod ALT
```
