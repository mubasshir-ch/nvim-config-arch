# Neovim Config TODO

## 1. Real Issues & Missing Pieces

- [ ] **Install missing Treesitter parsers (`regex`, `bash`, `markdown_inline`)** in `lua/configs/treesitter.lua`
  - `:checkhealth noice` warns that `regex` and `bash` are missing (breaking cmdline highlighting for regex/shell commands), and `markdown_inline` is needed for LSP hover docs, `noice.nvim`, and Markdown rendering.
- [ ] **Resolve `hls` LSP warning** in `lua/plugins/nvim-lspconfig.lua`
  - `:checkhealth vim.lsp` warns `'haskell-language-server-wrapper' is not executable`. Remove `"hls"` from `servers` if you don't actively write Haskell, or install it via `ghcup`.
- [ ] **Add LSP `foldingRange` capability for `nvim-ufo`** in `lua/configs/lspconfig.lua`
  - `nvim-ufo` uses LSP folding by default and expects `capabilities.textDocument.foldingRange = { dynamicRegistration = false, lineFoldingOnly = true }` merged into `M.capabilities`.
- [ ] **Scope `<leader>ti` indent toggle to current buffer** in `lua/core/mappings.lua`
  - `<leader>ti` currently mutates global `vim.opt` (`shiftwidth`, `tabstop`, `softtabstop`, `expandtab`), which affects every buffer instead of only `vim.opt_local`.
- [ ] **Shell-escape `<F5>` runner paths** in `lua/core/mappings.lua`
  - `<F5>` interpolates `file` and `exe` directly into shell commands without `vim.fn.shellescape(...)`, which breaks on filenames or directories containing spaces.

## 2. Startup & Lazy-Loading Bottlenecks

- [ ] **Decouple `telescope.nvim` from `auto-session` startup** in `lua/plugins/auto-session.lua`
  - `auto-session` is `lazy = false` and lists `telescope.nvim` in `dependencies`, forcing Telescope to load on every launch even though `auto-session` already works with `vim.ui.select` (`snacks.picker`) or lazy Telescope loading.
- [ ] **Unnest `nvim-ts-autotag` and stop installing parsers on every launch** in `lua/plugins/nvim-treesitter.lua`
  - Keeping `nvim-ts-autotag` inside `dependencies` of a `lazy = false` plugin overrides its `BufReadPre`/`BufNewFile` trigger and forces it to load at startup; also `require("nvim-treesitter").install(...)` shouldn't run on every startup since `:TSInstallAll` already exists in `lua/core/autocmds.lua`.
- [ ] **Lazy-load `vim-tmux-navigator`** in `lua/plugins/vim-tmux-navigator.lua`
  - Remove `lazy = false` so it loads on its `cmd = { "TmuxNavigate*" }` commands when triggered from `lua/core/mappings.lua`.
- [ ] **Lazy-load `diffview.nvim` on command** in `lua/plugins/diffview.lua`
  - Replace `event = "BufRead"` with `cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory", "DiffviewToggleFiles", "DiffviewFocusFiles" }` so it doesn't load on normal file opens.

## 3. Codebase Cleanup & Consistency

- [ ] **Remove dead `nvim-notify` config** in `lua/plugins/noice.lua`
  - `nvim-notify` is disabled (`enabled = false`) with unused `opts`, and `notify = { timeout = 1000 }` is superseded by `snacks.notifier`.
- [ ] **Add named augroups to autocmds** in `lua/core/autocmds.lua` and `lua/configs/luasnip.lua`
  - The `FileType` treesitter start autocmd, `checktime` autocmd, and LuaSnip's `InsertLeave` unlink autocmd don't use named augroups, so re-sourcing would register duplicate handlers.
- [ ] **Standardize Lua indentation with `.stylua.toml`**
  - `.stylua.toml` specifies `indent_width = 2`, while roughly half of `lua/` uses 4 spaces and half uses 2 spaces; pick one width and format once so save-time `stylua` runs stay consistent.
- [ ] **Clean up leftover/boilerplate docs** (`LSP_OVERHAUL_PLAN.md`, `README.md`)
  - Remove or archive the completed `LSP_OVERHAUL_PLAN.md` and replace the generic NvChad `README.md` template if desired.

## 4. Optional Quality-of-Life Upgrades

- [ ] **Add `gitsigns.nvim` keymaps** in `lua/configs/gitsigns.lua`
  - Add an `on_attach` function with hunk navigation (`]h`/`[h`), preview, stage/reset hunk, and line blame keymaps.
- [ ] **Add `nvim-treesitter-textobjects` (`main` branch)** in `lua/plugins/nvim-treesitter.lua`
  - Enables `af`/`if`/`ac`/`ic` function and class textobjects as well as `{function}` / `{class}` context variables in `sidekick.nvim` prompts.
- [ ] **Optional: consolidate `telescope.nvim` onto `snacks.picker`**
  - You already use `snacks.picker` for `vim.ui.select`; migrating `<leader>f*` mappings from Telescope would further reduce plugin count and startup cost if you don't rely on Telescope-specific extensions.
