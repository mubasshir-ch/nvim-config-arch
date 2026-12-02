local M = {}

local created_files = {}
local cleanup_registered = false

local function register_cleanup()
    if cleanup_registered then
        return
    end
    cleanup_registered = true
    vim.api.nvim_create_autocmd("VimLeavePre", {
        group = vim.api.nvim_create_augroup("LspModesCleanup", { clear = true }),
        callback = function()
            for path in pairs(created_files) do
                pcall(os.remove, path)
            end
        end,
    })
end

local function find_pyright_project_config(root_dir)
    if not root_dir or root_dir == "" then
        return nil
    end

    local pyrightconfig = vim.fs.joinpath(root_dir, "pyrightconfig.json")
    if vim.fn.filereadable(pyrightconfig) == 1 then
        return pyrightconfig, table.concat(vim.fn.readfile(pyrightconfig), "\n")
    end

    local pyproject = vim.fs.joinpath(root_dir, "pyproject.toml")
    if vim.fn.filereadable(pyproject) == 1 then
        local lines = vim.fn.readfile(pyproject)
        for _, line in ipairs(lines) do
            if line:match "^%s*%[tool%.basedpyright%]" or line:match "^%s*%[tool%.pyright%]" then
                return pyproject, table.concat(lines, "\n")
            end
        end
    end

    return nil
end

local function pyright_project_override(root_dir)
    local cfg_path, cfg_text = find_pyright_project_config(root_dir)
    if not cfg_path or not cfg_text then
        return nil
    end

    if cfg_path:match "pyrightconfig%.json$" and cfg_text:match '"typeCheckingMode"%s*:' then
        return "pyrightconfig.json pins typeCheckingMode and may override LSP runtime settings"
    end

    if cfg_path:match "pyproject%.toml$" then
        local in_section = false
        for _, line in ipairs(vim.split(cfg_text, "\n", { plain = true })) do
            if line:match "^%s*%[tool%.basedpyright%]" or line:match "^%s*%[tool%.pyright%]" then
                in_section = true
            elseif line:match "^%s*%[" then
                in_section = false
            elseif in_section and line:match "^%s*typeCheckingMode%s*=" then
                return "pyproject.toml pins typeCheckingMode and may override LSP runtime settings"
            end
        end
    end

    return nil
end

local function ts_project_override(root_dir)
    if not root_dir or root_dir == "" then
        return nil
    end
    for _, name in ipairs { "tsconfig.json", "jsconfig.json" } do
        if vim.fn.filereadable(vim.fs.joinpath(root_dir, name)) == 1 then
            return name .. " controls project compilerOptions and overrides implicitProjectConfiguration"
        end
    end
    return nil
end

local function set_nested(tbl, path, val)
    local cur = tbl
    for i = 1, #path - 1 do
        local k = path[i]
        if type(cur[k]) ~= "table" then
            cur[k] = {}
        end
        cur = cur[k]
    end
    cur[path[#path]] = val
end

local function get_nested(tbl, path)
    local cur = tbl
    for _, k in ipairs(path) do
        if type(cur) ~= "table" then
            return nil
        end
        cur = cur[k]
    end
    return cur
end

local function write_basedpyright_override(client, mode)
    local root_dir = client.config and client.config.root_dir
    local cfg_path, cfg_text = find_pyright_project_config(root_dir)
    if not cfg_path then
        set_nested(client.settings, { "basedpyright", "analysis", "configFilePath" }, nil)
        set_nested(client.settings, { "basedpyright", "analysis", "typeCheckingMode" }, mode)
        return
    end

    local dir = vim.fs.joinpath(vim.fn.stdpath "cache", "lsp_modes")
    vim.fn.mkdir(dir, "p")
    local override_file = vim.fs.joinpath(dir, string.format("basedpyright-%d-%d.json", vim.fn.getpid(), client.id))

    local extra_paths = { root_dir }
    local src_dir = vim.fs.joinpath(root_dir, "src")
    if vim.fn.isdirectory(src_dir) == 1 then
        table.insert(extra_paths, src_dir)
    end

    local override = {
        extends = cfg_path,
        include = { root_dir },
        extraPaths = extra_paths,
        typeCheckingMode = mode,
    }
    if
        vim.fn.isdirectory(vim.fs.joinpath(root_dir, ".venv")) == 1
        and not cfg_text:match "venvPath"
        and not cfg_text:match "pythonPath"
    then
        override.venvPath = root_dir
        override.venv = ".venv"
    end

    vim.fn.writefile({ vim.json.encode(override) }, override_file)
    created_files[override_file] = true
    register_cleanup()

    set_nested(client.settings, { "basedpyright", "analysis", "configFilePath" }, override_file)
    set_nested(client.settings, { "basedpyright", "analysis", "typeCheckingMode" }, mode)
end

local function pyright_spec(root_key)
    local is_based = root_key == "basedpyright"
    local modes = is_based and { "off", "basic", "standard", "strict", "recommended", "all" }
        or { "off", "basic", "standard", "strict" }
    local path = { root_key, "analysis", "typeCheckingMode" }

    return {
        modes = modes,
        pull = true,
        current = function(client)
            return get_nested(client.settings, path)
        end,
        apply = function(client, mode)
            if is_based then
                write_basedpyright_override(client, mode)
            else
                set_nested(client.settings, path, mode)
            end
        end,
        project_warning = (not is_based) and function(client)
            return pyright_project_override(client.config and client.config.root_dir)
        end or nil,
    }
end

M.servers = {
    basedpyright = pyright_spec "basedpyright",
    pyright = pyright_spec "python",
    ts_ls = {
        modes = { "off", "basic", "strict" },
        current = function(client)
            local implicit = get_nested(client.settings, { "typescript", "implicitProjectConfiguration" })
                or get_nested(client.settings, { "javascript", "implicitProjectConfiguration" })
            if not implicit or implicit.checkJs == false then
                return "off"
            end
            return implicit.strict and "strict" or "basic"
        end,
        apply = function(client, mode)
            local cfg = {
                checkJs = mode ~= "off",
                strict = mode == "strict",
            }
            set_nested(client.settings, { "javascript", "implicitProjectConfiguration" }, cfg)
            set_nested(client.settings, { "typescript", "implicitProjectConfiguration" }, vim.deepcopy(cfg))
        end,
        project_warning = function(client)
            return ts_project_override(client.config and client.config.root_dir)
        end,
    },
    lua_ls = {
        modes = { "off", "basic", "strict" },
        current = function(client)
            local enabled = get_nested(client.settings, { "Lua", "diagnostics", "enable" })
            if enabled == false then
                return "off"
            end
            local strict_shape = get_nested(client.settings, { "Lua", "type", "checkTableShape" })
            return strict_shape and "strict" or "basic"
        end,
        apply = function(client, mode)
            if mode == "off" then
                set_nested(client.settings, { "Lua", "diagnostics", "enable" }, false)
            else
                set_nested(client.settings, { "Lua", "diagnostics", "enable" }, true)
                local strict = mode == "strict"
                set_nested(client.settings, { "Lua", "type" }, {
                    checkTableShape = strict,
                    weakNilCheck = not strict,
                    weakUnionCheck = not strict,
                    castNumberToInteger = not strict,
                })
            end
        end,
    },
    rust_analyzer = {
        modes = { "check", "clippy" },
        current = function(client)
            return get_nested(client.settings, { "rust-analyzer", "check", "command" }) or "check"
        end,
        apply = function(client, mode)
            set_nested(client.settings, { "rust-analyzer", "check", "command" }, mode)
        end,
    },
    gopls = {
        modes = { "standard", "strict" },
        current = function(client)
            return get_nested(client.settings, { "gopls", "staticcheck" }) and "strict" or "standard"
        end,
        apply = function(client, mode)
            local strict = mode == "strict"
            set_nested(client.settings, { "gopls", "staticcheck" }, strict)
            set_nested(client.settings, { "gopls", "analyses" }, {
                unusedparams = strict,
                shadow = strict,
            })
        end,
    },
}

--- Check whether a server name supports type checking mode switching.
---@param name string
---@return boolean
function M.is_supported(name)
    return M.servers[name] ~= nil
end

--- Apply a type checking mode to an active LSP client.
---@param client vim.lsp.Client
---@param mode string
---@return boolean ok
---@return string? warning
function M.set(client, mode)
    local spec = M.servers[client.name]
    if not spec or not vim.tbl_contains(spec.modes, mode) then
        return false, ("Unsupported mode %q for %s"):format(tostring(mode), client.name)
    end

    client.settings = client.settings or {}
    spec.apply(client, mode)
    if client.config then
        client.config.settings = client.settings
    end

    local payload = spec.pull and { settings = vim.NIL } or { settings = client.settings }
    client:notify("workspace/didChangeConfiguration", payload)

    local warn = spec.project_warning and spec.project_warning(client) or nil
    return true, warn
end

local function pick_mode(client)
    local spec = M.servers[client.name]
    local current = spec.current and spec.current(client) or nil

    vim.ui.select(spec.modes, {
        prompt = ("Select %s type checking mode:"):format(client.name),
        format_item = function(mode)
            if mode == current then
                return mode .. " (current)"
            end
            return mode
        end,
    }, function(choice)
        if not choice then
            return
        end
        local ok, warn = M.set(client, choice)
        if ok then
            vim.notify(("%s type checking mode set to: %s"):format(client.name, choice))
            if warn then
                vim.notify(warn, vim.log.levels.WARN)
            end
        elseif warn then
            vim.notify(warn, vim.log.levels.ERROR)
        end
    end)
end

--- Prompt to select and update type checking mode for an attached LSP in bufnr.
---@param bufnr? integer
function M.select(bufnr)
    local clients = vim.tbl_filter(function(c)
        return M.is_supported(c.name)
    end, vim.lsp.get_clients { bufnr = bufnr or 0 })

    if #clients == 0 then
        vim.notify("No attached LSP supports type checking mode switching", vim.log.levels.INFO)
        return
    end

    if #clients == 1 then
        pick_mode(clients[1])
        return
    end

    vim.ui.select(clients, {
        prompt = "Select LSP server:",
        format_item = function(c)
            return c.name
        end,
    }, function(client)
        if client then
            pick_mode(client)
        end
    end)
end

return M
