local M = {}
local map = vim.keymap.set

local function accept_inline_word()
    vim.lsp.inline_completion.get {
        on_accept = function(item)
            local text = type(item.insert_text) == "string" and item.insert_text or item.insert_text.value
            if not text or text == "" then
                return nil
            end

            local prefix_len = 0
            if item.range then
                local start_row, start_col = item.range:to_extmark()
                local cursor_row, cursor_col = unpack(vim.api.nvim_win_get_cursor(0))
                if cursor_row - 1 == start_row and cursor_col > start_col then
                    prefix_len = cursor_col - start_col
                end
            end

            local rest = text:sub(prefix_len + 1)
            local chunk = rest:match "^%s*[%w_]+" or rest:match "^%s*[^%s%w_]+" or rest:match "^\n%s*"
            if not chunk then
                return item
            end

            item.insert_text = text:sub(1, prefix_len) .. chunk
            item.command = nil
            return item
        end,
    }
end

M.on_attach = function(client, bufnr)
    local function opts(desc)
        return { buffer = bufnr, desc = "LSP " .. desc }
    end

    if require("configs.lsp_modes").is_supported(client.name) then
        map("n", "<leader>tm", function()
            require("configs.lsp_modes").select(0)
        end, opts "Change type checking mode")
    end

    if client:supports_method("textDocument/inlineCompletion", bufnr) then
        vim.lsp.inline_completion.enable(true, { bufnr = bufnr })

        map("i", "<C-j>", function()
            if not vim.lsp.inline_completion.get() then
                return "<C-j>"
            end
        end, { expr = true, buffer = bufnr, desc = "Copilot Accept Suggestion" })

        map("i", "<C-l>", accept_inline_word, { buffer = bufnr, desc = "Copilot Accept Word" })

        map("i", "<C-k>", function()
            vim.lsp.inline_completion.get {
                on_accept = function()
                    return nil
                end,
            }
        end, { buffer = bufnr, desc = "Copilot Dismiss" })
    end

    map("n", "gD", vim.lsp.buf.declaration, opts "Go to declaration")
    map("n", "gd", vim.lsp.buf.definition, opts "Go to definition")
    map("n", "<leader>gv", function()
        vim.cmd "vsplit"
        vim.lsp.buf.definition()
    end, opts "Go to definition in vertical split")
    map("n", "gi", vim.lsp.buf.implementation, opts "Go to implementation")
    map("n", "<leader>sh", vim.lsp.buf.signature_help, opts "Show signature help")
    map("n", "<leader>wa", vim.lsp.buf.add_workspace_folder, opts "Add workspace folder")
    map("n", "<leader>wr", vim.lsp.buf.remove_workspace_folder, opts "Remove workspace folder")

    map("n", "<leader>wl", function()
        print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
    end, opts "List workspace folders")

    map("n", "<leader>D", vim.lsp.buf.type_definition, opts "Go to type definition")
    map("n", "<leader>ra", function()
        require("nvchad.lsp.renamer")()
    end, opts "NvRenamer")

    map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, opts "Code action")
    map("n", "<leader>li", "<cmd>checkhealth vim.lsp<cr>", opts "LSP status")
    map("n", "<leader>lr", "<cmd>lsp restart<cr>", opts "LSP restart")
end

M.capabilities = require("blink.cmp").get_lsp_capabilities()

return M
