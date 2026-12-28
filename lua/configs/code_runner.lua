local M = {}

local config_path = debug.getinfo(1, "S").source:sub(2)
local state_dir = vim.fn.stdpath "state"
local state_file = vim.fs.joinpath(state_dir, "code_runner.json")

local function load_state()
    if vim.fn.filereadable(state_file) ~= 1 then
        return {}
    end
    local lines = vim.fn.readfile(state_file)
    if #lines == 0 then
        return {}
    end
    local ok, data = pcall(vim.json.decode, table.concat(lines, "\n"))
    if ok and type(data) == "table" then
        return data
    end
    return {}
end

local function save_state(state)
    vim.fn.mkdir(state_dir, "p")
    vim.fn.writefile({ vim.json.encode(state) }, state_file)
end

local function build_ctx()
    local raw_file = vim.fn.expand "%"
    local raw_exe = vim.fn.expand "%:r"
    if raw_exe ~= "" and not raw_exe:match "^/" and not raw_exe:match "^%./" then
        raw_exe = "./" .. raw_exe
    end
    return {
        file = vim.fn.shellescape(raw_file),
        exe = vim.fn.shellescape(raw_exe),
        dir = vim.fn.shellescape(vim.fn.expand "%:p:h"),
        raw_file = raw_file,
        raw_exe = raw_exe,
        name = vim.fn.expand "%:t:r",
    }
end

local function resolve_cmd(cmd, ctx)
    if type(cmd) == "function" then
        return cmd(ctx)
    end
    return (cmd:gsub("{(%w+)}", function(k)
        return ctx[k] or ("{" .. k .. "}")
    end))
end

M.runners = {
    cpp = {
        {
            name = "C++23 Debug + ASan/UBSan (in.txt -> out.txt)",
            cmd = "clear && g++ --std=c++23 -DLOCAL -Wall -Wextra -Wshadow -O2 -lm -g -fsanitize=address,undefined -o {exe} {file} && {exe} <in.txt | tee out.txt",
        },
        {
            name = "C++23 Debug + ASan/UBSan (interactive)",
            cmd = "clear && g++ --std=c++23 -DLOCAL -Wall -Wextra -Wshadow -O2 -lm -g -fsanitize=address,undefined -o {exe} {file} && {exe}",
        },
        {
            name = "C++23 Release -O2 (in.txt -> out.txt)",
            cmd = "clear && g++ --std=c++23 -Wall -Wextra -O2 -lm -o {exe} {file} && {exe} <in.txt | tee out.txt",
        },
        {
            name = "C++23 Release -O2 (interactive)",
            cmd = "clear && g++ --std=c++23 -Wall -Wextra -O2 -lm -o {exe} {file} && {exe}",
        },
    },
    rust = {
        {
            name = "rustc (in.txt -> out.txt)",
            cmd = "clear && rustc -o {exe} {file} && {exe} <in.txt | tee out.txt",
        },
        {
            name = "rustc (interactive)",
            cmd = "clear && rustc -o {exe} {file} && {exe}",
        },
        {
            name = "rustc -O (in.txt -> out.txt)",
            cmd = "clear && rustc -O -o {exe} {file} && {exe} <in.txt | tee out.txt",
        },
        {
            name = "cargo run",
            cmd = "clear && cargo run",
        },
        {
            name = "cargo watch -x run",
            cmd = "clear && cargo watch -x run",
        },
    },
    python = {
        {
            name = "python3 (interactive)",
            cmd = "clear && python3 {file}",
        },
        {
            name = "python3 (in.txt -> out.txt)",
            cmd = "clear && python3 {file} <in.txt | tee out.txt",
        },
    },
    javascript = {
        {
            name = "npm run dev",
            cmd = "clear && npm run dev",
        },
    },
    typescript = {
        {
            name = "npm run dev",
            cmd = "clear && npm run dev",
        },
    },
    javascriptreact = {
        {
            name = "npm run dev",
            cmd = "clear && npm run dev",
        },
    },
    typescriptreact = {
        {
            name = "npm run dev",
            cmd = "clear && npm run dev",
        },
    },
}

local function execute(runner, ctx)
    local cmd = resolve_cmd(runner.cmd, ctx)
    require("nvchad.term").runner {
        id = runner.term_id or "horizontalTerm",
        pos = runner.pos or "sp",
        cmd = function()
            return cmd
        end,
    }
end

local function find_runner(runners, name)
    if not name then
        return nil
    end
    for _, runner in ipairs(runners) do
        if runner.name == name then
            return runner
        end
    end
    return nil
end

local function open_config(ft)
    vim.cmd.edit(vim.fn.fnameescape(config_path))
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local runners_start, runners_end, ft_line
    for i, line in ipairs(lines) do
        if not runners_start then
            if line:match "^M%.runners%s*=%s*{" then
                runners_start = i
            end
        elseif line:match "^}" then
            runners_end = i
            break
        end
    end
    if runners_start and ft ~= "" then
        local esc = vim.pesc(ft)
        local pat1 = "^%s*" .. esc .. "%s*=%s*{"
        local pat2 = "^%s*%[%s*['\"]" .. esc .. "['\"]%s*%]%s*=%s*{"
        for i = runners_start + 1, (runners_end or #lines) do
            if lines[i]:match(pat1) or lines[i]:match(pat2) then
                ft_line = i
                local indent = lines[i]:match "^(%s*)"
                local close_pat = "^" .. indent .. "},?%s*$"
                for j = i + 1, (runners_end or #lines) - 1 do
                    if lines[j]:match(close_pat) then
                        ft_line = j
                        break
                    end
                end
                break
            end
        end
    end
    vim.api.nvim_win_set_cursor(0, { ft_line or runners_end or 1, 0 })
    vim.cmd "normal! zz"
end

function M.select_and_run()
    local ft = vim.bo.filetype
    local ctx = build_ctx()
    local items = vim.list_extend({}, M.runners[ft] or {})
    table.insert(items, { name = "Add / edit runner config...", is_config = true })

    local state = load_state()
    local current = state[ft]

    vim.ui.select(items, {
        prompt = ("Select runner (%s):"):format(ft ~= "" and ft or "<none>"),
        format_item = function(r)
            if not r.is_config and r.name == current then
                return r.name .. " (default)"
            end
            return r.name
        end,
    }, function(choice)
        if not choice then
            return
        end
        if choice.is_config then
            open_config(ft)
            return
        end
        state[ft] = choice.name
        save_state(state)
        execute(choice, ctx)
    end)
end

function M.run()
    local ft = vim.bo.filetype
    local ctx = build_ctx()
    local runners = M.runners[ft]
    local runner = runners and find_runner(runners, load_state()[ft]) or nil
    if runner then
        execute(runner, ctx)
    else
        M.select_and_run()
    end
end

return M
