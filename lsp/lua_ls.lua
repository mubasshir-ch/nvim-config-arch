local lua_lsp_settings = {
    Lua = {
        runtime = { version = "LuaJIT" },
        workspace = {
            checkThirdParty = false,
            library = {
                vim.fn.expand "$VIMRUNTIME/lua",
                vim.fn.stdpath "data" .. "/lazy/ui/nvchad_types",
                vim.fn.stdpath "data" .. "/lazy/lazy.nvim/lua/lazy",
                "${3rd}/luv/library",
            },
        },
    },
}

return {
    settings = lua_lsp_settings,
}
