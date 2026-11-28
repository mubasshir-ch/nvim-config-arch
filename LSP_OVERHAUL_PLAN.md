# Neovim LSP Overhaul Plan (Neovim `v0.12.6`)

> **Status**: Approved & In Execution

## 1. Diagnosis of Current Issues

### 1.1 Missing Python Formatter (and Other Formatters)
- `basedpyright` is a type checker / language server only — it does **not** provide document formatting.
- `lua/configs/conform.lua` configures `black`, `stylua`, `prettier`, `clang_format`, and `latexindent`, but only `clang-format` and `latexindent` are currently installed in `$PATH` / Mason.
- `black`, `ruff`, `stylua`, and `prettier` are missing because `mason-lspconfig.nvim` in `lua/plugins/nvim-lspconfig.lua` only installs LSP servers, not standalone formatters.

### 1.2 Suspected Duplicate LSP Clients
Three concrete factors contribute to duplicate or noisy LSP behavior:
1. **Double `FileType` trigger on startup**: `lua/plugins/nvim-lspconfig.lua` lazy-loads on `event = "User FilePost"`. When `NvFilePost` in `lua/core/autocmds.lua` fires `User FilePost`, `vim.lsp.enable()` attaches LSPs to open buffers, and `vim.schedule` manually re-fires `FileType`. For servers with async `root_dir` resolution (`ts_ls`, `tailwindcss`, `marksman`) or during `auto-session` restore, that second `FileType` can race before the first client finishes registering.
2. **Earlier `automatic_enable = true` & Mason `copilot-language-server`**: `mason-lspconfig` previously had `automatic_enable = true` alongside the manual `vim.lsp.enable()` loop, and Mason still has `copilot-language-server` installed in `bin/`.
3. **Noisy `tailwindcss` + hidden statusline**: `tailwindcss` currently attaches to `markdown` and falls back to `.git` in any git repository (even non-Tailwind projects), while NvChad's statusline (`nvchad/stl/utils.lua`) only displays the **first** attached LSP client, hiding what else is running.

### 1.3 `basedpyright` Type-Checking Mode Toggle Bugs & Generalization
Live testing against the current setup showed three issues in `lsp/basedpyright.lua` and `lua/configs/lspconfig.lua`:
1. **`pyproject.toml` / `pyrightconfig.json` precedence**: When a project defines `typeCheckingMode` in `pyproject.toml` (`[tool.basedpyright]` / `[tool.pyright]`) or `pyrightconfig.json`, `basedpyright` always lets the project config file override LSP runtime settings.
2. **Wrong notification & stale client capture**:
   - The inline `<leader>tp` script sends `{ settings = client.settings }` and duplicates `python.analysis`, whereas `basedpyright` expects `client:notify("workspace/didChangeConfiguration", { settings = nil })` to trigger a `workspace/configuration` pull.
   - Capturing `client` inside `on_attach` breaks after `:lsp restart` (stale client reference), and mutating global `vim.lsp.config("basedpyright", ...)` leaks state across unrelated workspaces.
   - `lsp/basedpyright.lua` currently defaults to `"standard"` (not `"basic"`) and uses a startup-only `vim.uv.cwd()` regex parser for `pyproject.toml`.
3. **Generalizing across LSPs**: The LSP protocol has no universal type-checking mode capability, so a small declarative registry (`lua/configs/lsp_modes.lua`) mapping supported servers to their mode presets and config updaters provides one unified command/keymap for the current buffer.

### 1.4 Neovim 0.11 → 0.12 Modernization Gaps
- **Manual `dofile()` loop** in `lua/plugins/nvim-lspconfig.lua`: Neovim 0.11+/0.12 automatically loads `lsp/<server>.lua` from `runtimepath` and accepts a list directly in `vim.lsp.enable(servers)`.
- **Duplicate diagnostic config** in `lua/plugins/nvim-lspconfig.lua`: `require("nvchad.lsp").diagnostic_config()` already sets the same diagnostic signs.
- **Missing `augroup` on `LspAttach`** in `lua/plugins/nvim-lspconfig.lua`.
- **Disabled semantic tokens** in `lua/configs/lspconfig.lua`: `semanticTokensProvider = nil` in `M.on_init` is an old workaround no longer needed with `base46` and Neovim 0.12.
- **`gr` keymap collision** in `lua/configs/lspconfig.lua`: `gr` collides with Neovim's built-in `grn`/`gra`/`grr`/`gri`/`grt` LSP mappings, causing a 400ms `timeoutlen` delay.
- **Disabled `"syntax"` and `"ftplugin"`** in `lua/configs/lazy.lua`: breaks standard filetype plugins and VimTeX syntax (since `tex`/`plaintex`/`bib` are excluded from treesitter).
- **Missing `cmd` trigger** in `lua/plugins/mason.lua`: `:Mason` is unavailable before opening a file.

---

## 2. Clarification: `copilot-language-server` & `sidekick.nvim`

- `sidekick.nvim` does **not** launch `copilot-language-server` itself; its NES module attaches to any running Neovim LSP client whose name matches `"copilot"` (`sidekick/config.lua` `M.is_copilot`).
- `zbirenbaum/copilot.lua` runs its own bundled `copilot/js/language-server.js` (at `~/.local/share/nvim/lazy/copilot.lua/copilot/js/language-server.js`) and registers that client as `"copilot"`, which `sidekick.nvim` NES uses automatically.
- Because `"copilot"` is intentionally excluded from `servers` in `lua/plugins/nvim-lspconfig.lua` (enabling both would cause two `"copilot"` clients to collide), Mason's `copilot-language-server` binary (`~/.local/share/nvim/mason/bin/copilot-language-server`) is unused. Leaving it installed while `automatic_enable = false` is harmless; uninstalling it from Mason is purely optional to keep `:Mason` tidy.

---

## 3. Execution Plan

### Phase 1: Core Neovim 0.12 LSP Architecture & Eliminating Duplicate Clients
1. **Update `lua/plugins/nvim-lspconfig.lua`**:
   - Change lazy-load trigger from `event = "User FilePost"` to `event = { "BufReadPre", "BufNewFile" }` so `vim.lsp.enable(servers)` runs *before* the first buffer's `FileType` event fires.
   - Remove the manual `for _, lsp in ipairs(servers)` + `dofile()` loop and replace it with `vim.lsp.enable(servers)`.
   - Deduplicate diagnostic setup: call `require("nvchad.lsp").diagnostic_config()` once (plus `vim.diagnostic.config { severity_sort = true }`).
   - Wrap the `LspAttach` autocmd in `vim.api.nvim_create_augroup("UserLspAttach", { clear = true })`.
   - Remove `on_init = config.on_init` from `vim.lsp.config("*", ...)` once semantic tokens are re-enabled.
2. **Update `lua/core/autocmds.lua`**:
   - Remove the scheduled `vim.api.nvim_exec_autocmds("FileType", {})` replay inside `NvFilePost` (keeping `editorconfig` if needed), preventing the startup double-`FileType` race.
3. **Update `lua/plugins/mason.lua`**:
   - Add `cmd = { "Mason", "MasonInstall", "MasonUpdate", "MasonUninstall", "MasonLog" }` so `:Mason` is always available before opening a file.
   - Optionally uninstall unused `copilot-language-server` from Mason (see Open Decisions).

### Phase 2: Per-Server `lsp/*.lua` Cleanups
1. **Simplify `lsp/basedpyright.lua`**:
   - Remove the startup `vim.uv.cwd()` `pyproject.toml` regex parser.
   - Set default `basedpyright.analysis.typeCheckingMode = "basic"` and `reportMissingTypeStubs = false` (drop the redundant `python.analysis` block so `basedpyright` natively resolves `pyproject.toml` / `pyrightconfig.json` per workspace).
2. **Create `lsp/tailwindcss.lua`**:
   - Exclude `'markdown'` and `'astro-markdown'` from `filetypes`.
   - Require a Tailwind project marker (`tailwind.config.*`, `postcss.config.*`, or `tailwindcss` in `package.json`) instead of falling back to `.git`.
3. **Polish `lsp/lua_ls.lua`**:
   - Add `workspace = { checkThirdParty = false }` while preserving existing Neovim/NvChad/lazy library paths.
4. *(If approved in Open Decisions)* **Create `lsp/ruff.lua`** and add `"ruff"` to `servers`:
   - Disable `ruff`'s hover (`client.server_capabilities.hoverProvider = false` in `on_attach`) so `basedpyright` handles hover while `ruff` provides fast linting, quick-fix code actions, and import organization.

### Phase 3: Generic Multi-LSP Type-Checking / Strictness Mode Switcher
1. **Create `lua/configs/lsp_modes.lua`** (declarative registry):
   - Queries live attached clients via `vim.lsp.get_clients { bufnr = 0 }` (never captures a stale `client` reference).
   - Supported servers:
     - **`basedpyright`** (and `pyright`): `off`, `basic`, `standard`, `strict`, `recommended`, `all` — updates `client.settings.basedpyright.analysis.typeCheckingMode`, notifies `workspace/didChangeConfiguration` with `{ settings = nil }`, and warns if `pyproject.toml` / `pyrightconfig.json` pins `typeCheckingMode`.
     - **`ts_ls`**: `off` (`checkJs = false`), `basic` (`checkJs = true, strict = false`), `strict` (`checkJs = true, strict = true`) via `implicitProjectConfiguration` (warns if `tsconfig.json` / `jsconfig.json` controls the project).
     - **`lua_ls`**: `off` (`diagnostics.enable = false`), `basic` (default), `strict` (`checkTableShape = true`, `weakNilCheck = false`, `weakUnionCheck = false`, `castNumberToInteger = false`).
     - **`rust_analyzer`**: `check` (`cargo check`) vs `clippy` (`cargo clippy`).
     - **`gopls`**: `standard` vs `strict` (`staticcheck = true`, `unusedparams = true`, `shadow = true`).
   - Marks the active mode in the `vim.ui.select` picker (e.g., `basic (current)`), and prompts for server selection first if multiple supported LSPs are attached to the buffer.
   - Exposes a `:LspTypeMode` user command and a buffer-local keymap on `LspAttach` when a supported client is attached.

### Phase 4: Formatters (`conform.nvim` + `mason-tool-installer.nvim`)
1. **Add `WhoIsSethDaniel/mason-tool-installer.nvim`** in `lua/plugins/mason.lua`:
   - Auto-install non-LSP tools: `ensure_installed = { "ruff", "stylua", "prettier" }` (or `"black"` depending on Decision 1).
2. **Update `lua/configs/conform.lua`**:
   - Python: `python = { "ruff_organize_imports", "ruff_format" }` (or `{ "black" }`).
   - Add missing filetypes matching configured LSPs: `javascriptreact`, `typescriptreact`, `json`, `jsonc`, `yaml` (`prettier`), and `c` (`clang_format`).

### Phase 5: Keymaps, Semantic Tokens, Built-in Plugins & `:lsp` Polish
1. **Update `lua/configs/lspconfig.lua`**:
   - Remove `M.on_init` (re-enables LSP semantic tokens).
   - Remove the inline `basedpyright` `<leader>tp` block (replaced by `lua/configs/lsp_modes.lua`).
   - Remove the colliding `gr` mapping so Neovim 0.12 built-in `grr`, `grn`, `gra`, `gri`, `grt`, and `gO` work without the 400ms lag.
   - Keep existing custom mappings (`gd`, `gD`, `<leader>gv`, `gi`, `<leader>D`, `<leader>ra`, `<leader>ca`, `<leader>sh`, `<leader>wa`/`<leader>wr`/`<leader>wl`).
   - Add Neovim 0.12 `:lsp` shortcuts (e.g., `<leader>li` for `:lsp status` / `:checkhealth vim.lsp`, `<leader>lr` for `:lsp restart`).
2. **Update `lua/configs/lazy.lua`**:
   - Re-enable `"syntax"` and `"ftplugin"` in `performance.rtp.disabled_plugins`.
3. *(Optional — Decision 3)* **Update `lua/configs/nvconfig.lua`**:
   - Customize statusline `lsp` module to display all attached LSP clients (excluding `copilot`) so duplicate or multi-server setups are immediately visible.
4. **Update `TODO.md`** to mark completed items.

### Phase 6: Verification
- Run headless Neovim checks (`nvim --headless ... +qa!`):
  - Confirm `.lua`, `.py`, `.md`, `.ts` buffers each attach **exactly 1** instance of their expected LSP (no duplicates, no `tailwindcss` on Markdown or non-Tailwind repos).
  - Confirm `basedpyright` defaults to `basic` and `:LspTypeMode` dynamically switches `off` ↔ `basic` ↔ `strict` (and warns when `pyproject.toml` pins `typeCheckingMode`).
  - Confirm `conform.nvim` finds installed formatters and formats a Python file cleanly.
  - Run `:checkhealth vim.lsp vim.deprecated conform mason` and verify zero errors or 0.12 deprecation warnings.

---

## 4. Finalized Decisions

1. **Copilot**: Drop `zbirenbaum/copilot.lua` (`lua/plugins/copilot.lua`), enable Mason's `copilot-language-server` (`"copilot"` in `servers`), add `lsp/copilot.lua` (skip `cpp` and non-file buffers), and configure Neovim 0.12's native `vim.lsp.inline_completion` (`<C-j>` accept, `<C-l>` accept-word via `on_accept`, `<C-k>` dismiss).
2. **Python formatter & linter**: Switch to **`ruff`** (`ruff_organize_imports` + `ruff_format` in `conform.nvim`, plus `ruff` LSP alongside `basedpyright` with `ruff` hover disabled).
3. **Type-mode keymap & `gr`**: Rename to `<leader>tm` + `:LspTypeMode`; drop colliding `gr` map in favor of Neovim 0.12's built-in `grr`; add `<leader>li` (`:lsp status`) and `<leader>lr` (`:lsp restart`).
4. **Statusline LSP list**: Show all attached LSP names (filtering out `copilot`) in `lua/configs/nvconfig.lua` instead of NvChad's first-client-only display.
