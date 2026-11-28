local servers = {
    "html",
    "cssls",
    "texlab",
    "ts_ls",
    "jsonls",
    "eslint",
    "tailwindcss",
    "lua_ls",
    "sqlls",
    "gopls",
    "hls",
    "rust_analyzer",
    "prismals",
    "basedpyright",
    "ruff",
    "clangd",
    "marksman",
    "copilot",
}

local M = {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
        {
            "mason-org/mason-lspconfig.nvim",
            opts = {
                ensure_installed = servers,
                automatic_enable = false,
            },
        },
    },
    config = function()
        local config = require "configs.lspconfig"

        dofile(vim.g.base46_cache .. "lsp")
        require("nvchad.lsp").diagnostic_config()
        vim.diagnostic.config { severity_sort = true }

        -- Set global defaults for all servers
        vim.lsp.config("*", {
            capabilities = config.capabilities,
        })

        -- Setup on_attach logic (keymaps, etc.) via autocommand
        vim.api.nvim_create_autocmd("LspAttach", {
            group = vim.api.nvim_create_augroup("UserLspAttach", { clear = true }),
            callback = function(args)
                local client = vim.lsp.get_client_by_id(args.data.client_id)
                if client then
                    config.on_attach(client, args.buf)
                end
            end,
        })

        vim.api.nvim_create_user_command("LspTypeMode", function()
            require("configs.lsp_modes").select(0)
        end, { desc = "Change LSP type checking mode" })

        vim.lsp.enable(servers)
    end,
}

return M
