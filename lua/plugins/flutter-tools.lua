return {
    "nvim-flutter/flutter-tools.nvim",
    ft = "dart",
    dependencies = {
        "nvim-lua/plenary.nvim",
    },
    opts = function()
        return {
            ui = {
                border = "rounded",
                notification_style = "native",
            },
            decorations = {
                statusline = {
                    app_version = true,
                    device = true,
                },
            },
            widget_guides = {
                enabled = true,
            },
            closing_tags = {
                highlight = "Comment",
                prefix = "// ",
                enabled = true,
            },
            debugger = {
                enabled = true,
                run_via_dap = true,
                exception_breakpoints = {},
            },
            lsp = {
                color = {
                    enabled = true,
                    background = false,
                    virtual_text = true,
                    virtual_text_str = "■",
                },
                capabilities = require("configs.lspconfig").capabilities,
                settings = {
                    showTodos = true,
                    completeFunctionCalls = true,
                    renameFilesWithClasses = "prompt",
                    enableSnippets = true,
                    updateImportsOnRename = true,
                },
            },
        }
    end,
    keys = {
        { "<leader>Fr", "<cmd>FlutterRun<cr>", ft = "dart", desc = "Flutter Run" },
        { "<leader>Fq", "<cmd>FlutterQuit<cr>", ft = "dart", desc = "Flutter Quit" },
        { "<leader>FR", "<cmd>FlutterRestart<cr>", ft = "dart", desc = "Flutter Restart" },
        { "<leader>Fl", "<cmd>FlutterReload<cr>", ft = "dart", desc = "Flutter Hot Reload" },
        { "<leader>Fd", "<cmd>FlutterDevices<cr>", ft = "dart", desc = "Flutter Devices" },
        { "<leader>Fe", "<cmd>FlutterEmulators<cr>", ft = "dart", desc = "Flutter Emulators" },
        { "<leader>Fo", "<cmd>FlutterOutlineToggle<cr>", ft = "dart", desc = "Flutter Outline" },
        { "<leader>Ft", "<cmd>FlutterDevTools<cr>", ft = "dart", desc = "Flutter DevTools" },
    },
}
