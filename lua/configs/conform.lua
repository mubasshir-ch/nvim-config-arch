local options = {
    formatters_by_ft = {
        lua = { "stylua" },
        css = { "prettier" },
        html = { "prettier" },
        python = { "ruff_organize_imports", "ruff_format" },
        tex = { "latexindent" },
        javascript = { "prettier" },
        javascriptreact = { "prettier" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        yaml = { "prettier" },
        c = { "clang_format" },
        cpp = { "clang_format" },
        markdown = { "prettier" },
    },
    format_on_save = {
        -- These options will be passed to conform.format()
        timeout_ms = 2500,
        lsp_format = "fallback",
        async = false,
    },
    formatters = {
        clang_format = {
            command = "clang-format",
        },
    },
    notify_on_error = true,
}

return options
