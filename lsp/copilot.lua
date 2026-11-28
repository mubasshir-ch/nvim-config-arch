local cp_dir = vim.fs.normalize "/mnt/ssd/productivity/cp/home"

return {
    root_dir = function(bufnr, on_dir)
        if vim.bo[bufnr].buftype ~= "" then
            return
        end
        if vim.bo[bufnr].filetype == "" then
            return
        end
        local fname = vim.fs.normalize(vim.api.nvim_buf_get_name(bufnr))
        if fname == cp_dir or vim.startswith(fname, cp_dir .. "/") then
            return
        end
        on_dir(vim.fs.root(bufnr, { ".git" }) or (fname ~= "" and vim.fs.dirname(fname)) or vim.fn.getcwd())
    end,
}
