local M = {}

M.base46 = {
    theme = "catppuccin",
}

M.ui = {
    cmp = {
        icons = true,
        lspkind_text = true,
        style = "flat_dark",
        match = true,
        format_colors = {
            lsp = true,
        },
    },
    statusline = {
        modules = {
            lsp = function()
                local bufnr = vim.api.nvim_win_get_buf(vim.g.statusline_winid or 0)
                local names = {}
                for _, client in ipairs(vim.lsp.get_clients { bufnr = bufnr }) do
                    if client.name ~= "copilot" then
                        table.insert(names, client.name)
                    end
                end
                if #names == 0 then
                    return ""
                end
                local label = (vim.o.columns > 100 and ("   LSP ~ " .. table.concat(names, ", ") .. " "))
                    or "   LSP "
                return "%#St_Lsp#" .. label
            end,
        },
    },
}

M.nvdash = {
    load_on_startup = true,
    header = {
        "                             ",
        "     ███╗   ██╗██╗   ██╗     ",
        "     ████╗  ██║██║   ██║     ",
        "     ██╔██╗ ██║██║   ██║     ",
        "     ██║╚██╗██║╚██╗ ██╔╝     ",
        "     ██║ ╚████║ ╚████╔╝      ",
        "     ╚═╝  ╚═══╝  ╚═══╝       ",
        "                             ",
        "                             ",
        "                             ",
        "     Powered By eovim      ",
        "                             ",
    },

    buttons = {
        { txt = "󰄉  Search Session", keys = "sr", cmd = "AutoSession search" },
        { txt = "  Find File", keys = "ff", cmd = "Telescope find_files" },
        { txt = "  Recent Files", keys = "fo", cmd = "Telescope oldfiles" },
        { txt = "󰈭  Find Word", keys = "fw", cmd = "Telescope live_grep" },
        { txt = "󱥚  Themes", keys = "th", cmd = ":lua require('nvchad.themes').open()" },
        { txt = "  Mappings", keys = "ch", cmd = "NvCheatsheet" },

        { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },

        {
            txt = function()
                local stats = require("lazy").stats()
                local ms = math.floor(stats.startuptime) .. " ms"
                return "  Loaded " .. stats.loaded .. "/" .. stats.count .. " plugins in " .. ms
            end,
            hl = "NvDashFooter",
            no_gap = true,
        },

        { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },
    },
}

return M
