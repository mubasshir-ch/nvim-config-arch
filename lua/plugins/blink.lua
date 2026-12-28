return {
    {
        "saghen/blink.cmp",
        version = "1.*",
        event = { "InsertEnter", "CmdLineEnter" },
        dependencies = {
            "rafamadriz/friendly-snippets",
            "L3MON4D3/LuaSnip",
            {
                "windwp/nvim-autopairs",
                opts = {
                    fast_wrap = {},
                    disable_filetype = { "TelescopePrompt", "vim" },
                },
            },
        },
        opts_extend = { "sources.default" },
        opts = function()
            dofile(vim.g.base46_cache .. "blink")
            return {
                snippets = { preset = "luasnip" },
                cmdline = { enabled = true },
                appearance = { nerd_font_variant = "normal" },
                fuzzy = { implementation = "prefer_rust" },
                sources = { default = { "lsp", "snippets", "buffer", "path" } },
                keymap = {
                    preset = "default",
                    ["<CR>"] = { "accept", "fallback" },
                    ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
                    ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
                },
                completion = {
                    documentation = {
                        auto_show = true,
                        auto_show_delay_ms = 200,
                        window = { border = "single" },
                    },
                    menu = require("nvchad.blink").menu,
                },
            }
        end,
    },
}
