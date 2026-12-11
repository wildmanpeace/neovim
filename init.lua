-- ========================
-- General settings
-- ========================
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.termguicolors = true
vim.g.mapleader = " "

-- Since Nvim 0.11 diagnostics are no longer shown inline by default.
vim.diagnostic.config({ virtual_text = true })

-- Folding: treesitter by default (LSP folding replaces it per window in LspAttach below).
-- Nvim 0.13 takes a Lua function directly as an "expr" option, no v:lua string needed.
vim.o.foldmethod = "expr"
vim.o.foldexpr = vim.treesitter.foldexpr
vim.o.foldlevelstart = 99 -- open files fully unfolded; zc/zM/za fold on demand

-- Briefly highlight yanked and (Nvim 0.13) pasted text. vim.hl.hl_op replaces vim.hl.on_yank.
vim.api.nvim_create_autocmd({ "TextYankPost", "TextPutPost" }, {
    group = vim.api.nvim_create_augroup("user_hl_op", { clear = true }),
    callback = function() vim.hl.hl_op({ higroup = "Visual", timeout = 200 }) end,
})

-- ========================
-- Machine detection
-- ========================
-- Flutter/Dart support only loads where a Flutter SDK exists (this config is shared
-- between machines). Looks on PATH first, then at ~/Programming/Flutter/flutter.
local flutter_bin = vim.fn.exepath("flutter")
if flutter_bin == "" then
    local sdk_flutter = vim.fn.expand("~/Programming/Flutter/flutter/bin/flutter")
    flutter_bin = vim.fn.executable(sdk_flutter) == 1 and sdk_flutter or ""
end
local has_flutter = flutter_bin ~= ""

-- ========================
-- Plugins (vim.pack, built into Nvim)
-- ========================
-- Installed under stdpath("data")/site/pack/core/opt at the revisions in nvim-pack-lock.json
-- (committed next to this file, so every machine gets the same versions). Missing plugins are
-- installed on startup. Update with :packupdate (review, then :write to apply); remove a
-- plugin by deleting it below, restarting, then :packdel <name>.
local gh = function(repo) return "https://github.com/" .. repo end

-- Build hook (lazy.nvim's `build = ":TSUpdate"`): refresh parsers when nvim-treesitter updates.
-- Registered before vim.pack.add() so it also sees installs from the lockfile.
vim.api.nvim_create_autocmd("PackChanged", {
    group = vim.api.nvim_create_augroup("user_pack_hooks", { clear = true }),
    callback = function(ev)
        if ev.data.spec.name == "nvim-treesitter" and ev.data.kind == "update" then
            if not ev.data.active then vim.cmd.packadd("nvim-treesitter") end
            vim.cmd("TSUpdate")
        end
    end,
})

vim.pack.add({
    gh("neovim/nvim-lspconfig"), -- ships default configs (lsp/*.lua) for tsc, zls, ...
    -- `main` branch: full rewrite, requires Nvim 0.12+ and the tree-sitter CLI.
    { src = gh("nvim-treesitter/nvim-treesitter"), version = "main" },
    gh("mfussenegger/nvim-dap"),
    gh("nvim-neotest/nvim-nio"), -- needed by nvim-dap-ui
    gh("rcarriga/nvim-dap-ui"),
    gh("nvim-tree/nvim-web-devicons"), -- icons for nvim-tree and fzf-lua
    gh("nvim-tree/nvim-tree.lua"),
    gh("ibhagwan/fzf-lua"), -- needs the `fzf` binary; uses `rg` for grep
    gh("seblyng/roslyn.nvim"), -- registers and enables the "roslyn" LSP config itself
    gh("stevearc/conform.nvim"),
    { src = gh("folke/tokyonight.nvim"), name = "tokyonight" },
    gh("ziglang/zig.vim"),
}, { confirm = false })

-- Installed on every machine (keeps the shared lockfile identical) but only put on the
-- runtimepath where Flutter exists; the no-op `load` skips loading elsewhere.
vim.pack.add({
    gh("nvim-lua/plenary.nvim"), -- needed by flutter-tools
    gh("nvim-flutter/flutter-tools.nvim"),
}, { confirm = false, load = not has_flutter and function() end or nil })

require("tokyonight").setup({
    on_highlights = function(hl, c)
        hl.Comment = vim.tbl_extend("force", hl.Comment or {}, { italic = true })
        hl.Keyword = vim.tbl_extend("force", hl.Keyword or {}, { bold = true })
        hl["@attribute"] = { fg = "#BB9AF7" }
        hl["@variable.parameter"] = { fg = "#C0CAF5" } -- was @parameter (renamed upstream)
        hl["@property"] = { fg = "#7AA2F7" }
    end,
})
vim.cmd.colorscheme("tokyonight")

-- ========================
-- Autocompletion (built-in 'autocomplete')
-- ========================
-- The menu pops up as you type, from the 'complete' sources in order:
--   o = omnifunc (vim.lsp.omnifunc once a server attaches), F = file paths ('completefunc' below),
--   . w b = words from this buffer, other windows, other listed buffers.
-- Nvim sets omnifunc to vim.lsp.omnifunc on attach (replacing runtime ftplugin ones). It also
-- covers trigger characters like "." and applies an accepted item's snippet/auto-import edits,
-- so no vim.lsp.completion.enable() call is needed.
vim.o.autocomplete = true
vim.o.complete = "o,F,.^10,w^5,b^5"
vim.o.completeopt = "menuone,noselect,popup,fuzzy"

-- File path source (replaces cmp-path). Only offers anything once the text before the cursor
-- looks like a path (contains "/"); otherwise it bows out so the other sources run alone.
-- Nvim 0.13 takes a Lua function directly as a "func" option.
vim.o.completefunc = function(findstart, base)
    local line = vim.api.nvim_get_current_line():sub(1, vim.fn.col(".") - 1)
    if findstart == 1 then
        local start, path = line:match("()([%w%._~%-/]*/[%w%._%-]*)$")
        return path and start - 1 or -3
    end
    return vim.iter(vim.fn.getcompletion(base, "file"))
        :map(function(p) return { word = p, menu = "[path]" } end)
        :totable()
end

-- Tab/S-Tab: move through the menu; else jump within an active snippet (the 0.11+ default
-- these keys had); else a literal Tab. CR: accept the selection, or the first item if none
-- is selected (as cmp's confirm{ select = true } did); a plain newline when no menu is open.
local function menu_or_snippet(key, menu_key, direction)
    return function()
        if vim.fn.pumvisible() == 1 then return menu_key end
        if vim.snippet.active({ direction = direction }) then
            return ("<Cmd>lua vim.snippet.jump(%d)<CR>"):format(direction)
        end
        return key
    end
end
vim.keymap.set({ "i", "s" }, "<Tab>", menu_or_snippet("<Tab>", "<C-n>", 1), { expr = true, desc = "Next completion / snippet field" })
vim.keymap.set({ "i", "s" }, "<S-Tab>", menu_or_snippet("<S-Tab>", "<C-p>", -1), { expr = true, desc = "Previous completion / snippet field" })
vim.keymap.set("i", "<CR>", function()
    if vim.fn.pumvisible() == 0 then return "<CR>" end
    return vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>"
end, { expr = true, desc = "Accept completion" })

-- ========================
-- Treesitter setup (nvim-treesitter `main` branch)
-- ========================
local ts_parsers = { "c_sharp", "lua", "json", "bash", "markdown", "dockerfile", "html", "css", "javascript", "typescript", "tsx", "zig", "dart" }

if vim.fn.executable("tree-sitter") == 1 then
    require("nvim-treesitter").install(ts_parsers) -- async; no-op for parsers already installed
else
    vim.notify("tree-sitter CLI not found: parsers cannot be installed (brew install tree-sitter-cli)", vim.log.levels.WARN)
end

-- Highlighting is built into Nvim; start it for every filetype the parsers above cover.
local ts_filetypes = vim.iter(ts_parsers)
    :map(function(lang) return vim.treesitter.language.get_filetypes(lang) end)
    :flatten()
    :totable()

vim.api.nvim_create_autocmd("FileType", {
    pattern = ts_filetypes,
    callback = function(args)
        -- pcall: the parser may still be installing (or the CLI is missing, warned above).
        pcall(vim.treesitter.start, args.buf)
    end,
})

-- ========================
-- nvim-tree setup
-- ========================
require("nvim-tree").setup()
vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle file tree" })

-- ========================
-- fzf-lua setup
-- ========================
require("fzf-lua").setup()
-- Route vim.ui.select (code actions, LSP choices, etc.) through fzf.
require("fzf-lua").register_ui_select()
vim.keymap.set("n", "<leader>ff", "<cmd>FzfLua files<CR>", { desc = "Find Files" })
vim.keymap.set("n", "<leader>fg", "<cmd>FzfLua live_grep<CR>", { desc = "Grep Files" })
vim.keymap.set("n", "<leader>fb", "<cmd>FzfLua buffers<CR>", { desc = "Find Buffers" })
vim.keymap.set("n", "<leader>fh", "<cmd>FzfLua helptags<CR>", { desc = "Find Help" })

-- ========================
-- conform setup
-- ========================
require("conform").setup({
    formatters_by_ft = {
        javascript = { "prettier" },
        javascriptreact = { "prettier" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        html = { "prettier" },
        css = { "prettier" },
    },
})

vim.keymap.set("n", "<leader>f", function()
    require("conform").format({ async = true, lsp_format = "fallback" })
end, { desc = "Format file" })

-- ========================
-- LSP setup (Nvim 0.13)
-- ========================

-- Shared by every server: the built-in client's own capabilities (which include its
-- completion support) plus the overrides below. Deep-merge so nothing else is replaced.
local lsp_capabilities = vim.tbl_deep_extend(
    "force",
    vim.lsp.protocol.make_client_capabilities(),
    {
        textDocument = {
            semanticTokens = {
                dynamicRegistration = false,
                tokenTypes = {},
                tokenModifiers = {},
                formats = { "relative" },
            },
        },
    }
)
vim.lsp.config("*", { capabilities = lsp_capabilities })

-- One set of buffer-local keymaps for whichever server attaches.
-- Nvim 0.11+ already provides K (hover), grn (rename), gra (code action),
-- grr (references), gri (implementation), grt (type definition).
vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("user_lsp_keymaps", { clear = true }),
    callback = function(args)
        local map = function(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = args.buf, silent = true, desc = desc })
        end
        map("gd", vim.lsp.buf.definition, "Go to Definition")
        map("<leader>rn", vim.lsp.buf.rename, "Rename")
        map("<leader>ca", vim.lsp.buf.code_action, "Code Action")
        -- grr (not gr): a bare `gr` map would make every built-in gr* key wait for timeoutlen.
        map("grr", "<cmd>FzfLua lsp_references<CR>", "References")
        map("<leader>gi", "<cmd>FzfLua lsp_implementations<CR>", "Go to Implementation")
        -- Not `ci`/`co`: those shadowed ciw, ci", ci( ... in every LSP buffer.
        map("<leader>ci", vim.lsp.buf.incoming_calls, "Incoming Calls")
        map("<leader>co", vim.lsp.buf.outgoing_calls, "Outgoing Calls")

        -- Prefer the server's folding ranges over treesitter's when it has them.
        -- vim.lsp.foldtext shows the server's collapsedText, highlighted (Nvim 0.13).
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        if client and client:supports_method("textDocument/foldingRange") then
            vim.iter(vim.fn.win_findbuf(args.buf)):each(function(win)
                vim.wo[win][0].foldexpr = vim.lsp.foldexpr
                vim.wo[win][0].foldtext = vim.lsp.foldtext
            end)
        end
    end,
})

-- Dart/Flutter: flutter-tools starts the Dart language server itself (not via vim.lsp.enable),
-- so it gets the shared capabilities here; the LspAttach keymaps above apply to it too.
if has_flutter then
    require("flutter-tools").setup({
        flutter_path = flutter_bin,
        lsp = { capabilities = lsp_capabilities },
    })
end

-- C#: roslyn.nvim defines and enables the "roslyn" config and finds the server on its own.
-- Install the server with:
--   dotnet tool install -g roslyn-language-server --prerelease
-- and make sure ~/.dotnet/tools is on PATH.

-- TypeScript: `tsc` is TypeScript 7's native language server (`tsc --lsp`); it uses the project's
-- node_modules TypeScript when that is 7+, else the global one (npm install -g typescript).
-- (ts_ls / typescript-language-server needs tsserver, which TypeScript 7 no longer ships.)
-- Zig: defaults come from nvim-lspconfig's lsp/zls.lua.
vim.lsp.config("zls", { workspace_required = false })
vim.lsp.enable({ "tsc", "zls" })

-- ========================
-- Debugging: nvim-dap + nvim-dap-ui + netcoredbg (C#)
-- ========================
-- netcoredbg: https://github.com/Samsung/netcoredbg/releases (osx-arm64 build),
-- unzipped to ~/.local/share/netcoredbg, or anywhere on PATH.
local dap, dapui = require("dap"), require("dapui")

local netcoredbg = vim.fn.exepath("netcoredbg") ~= "" and vim.fn.exepath("netcoredbg")
    or vim.fn.expand("~/.local/share/netcoredbg/netcoredbg")

dap.adapters.coreclr = {
    type = "executable",
    command = netcoredbg,
    args = { "--interpreter=vscode" },
    -- Run the app from its project folder (where appsettings.json lives), like `dotnet run` does.
    enrich_config = function(config, on_config)
        local project_dir = config.program and config.program:match("^(.*)/bin/")
        on_config(vim.tbl_extend("keep", config, { cwd = project_dir }))
    end,
}

-- Built DLLs (bin/Debug/<tfm>/<Project>.dll) for every .csproj under the cwd.
local skip_dirs = { [".git"] = true, bin = true, obj = true, node_modules = true }
local function find_debug_dlls()
    local root = vim.fn.getcwd()
    local per_project = vim.iter(vim.fs.dir(root, {
            depth = 6,
            skip = function(dir) return not skip_dirs[vim.fs.basename(dir)] end,
        }))
        :filter(function(path, type) return type == "file" and path:match("%.csproj$") end)
        :map(function(path)
            local dir = vim.fs.joinpath(root, vim.fs.dirname(path))
            local name = vim.fn.fnamemodify(path, ":t:r")
            return vim.fn.glob(dir .. "/bin/Debug/*/" .. name .. ".dll", false, true)
        end)
        :totable()
    return vim.iter(per_project):flatten():totable()
end

local function pick_dll()
    local dlls = find_debug_dlls()
    if #dlls == 1 then
        return dlls[1]
    end
    if #dlls == 0 then
        local path = vim.fn.input("No built DLLs found (run `dotnet build`). Path to DLL: ", vim.fn.getcwd() .. "/", "file")
        return path ~= "" and path or dap.ABORT
    end
    return coroutine.create(function(dap_run_co)
        vim.ui.select(dlls, {
            prompt = "DLL to debug",
            format_item = function(p) return vim.fn.fnamemodify(p, ":.") end,
        }, function(choice)
            coroutine.resume(dap_run_co, choice or dap.ABORT)
        end)
    end)
end

dap.configurations.cs = {
    {
        type = "coreclr",
        name = "Launch (pick built DLL)",
        request = "launch",
        program = pick_dll,
        -- Matches what launchSettings.json usually sets for `dotnet run`.
        env = { ASPNETCORE_ENVIRONMENT = "Development", DOTNET_ENVIRONMENT = "Development" },
    },
    {
        type = "coreclr",
        name = "Attach to process",
        request = "attach",
        processId = require("dap.utils").pick_process,
    },
}

dapui.setup()
-- Open the panels when a session starts, close them when it ends.
dap.listeners.before.attach.dapui_config = function() dapui.open() end
dap.listeners.before.launch.dapui_config = function() dapui.open() end
dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

vim.keymap.set("n", "<F5>", dap.continue, { desc = "Debug: Start / Continue" })
vim.keymap.set("n", "<F10>", dap.step_over, { desc = "Debug: Step Over" })
vim.keymap.set("n", "<F11>", dap.step_into, { desc = "Debug: Step Into" })
vim.keymap.set("n", "<F12>", dap.step_out, { desc = "Debug: Step Out" })
vim.keymap.set("n", "<leader>b", dap.toggle_breakpoint, { desc = "Debug: Toggle Breakpoint" })
vim.keymap.set("n", "<leader>B", function()
    dap.set_breakpoint(vim.fn.input("Breakpoint condition: "))
end, { desc = "Debug: Conditional Breakpoint" })
vim.keymap.set("n", "<leader>dq", dap.terminate, { desc = "Debug: Stop" })
vim.keymap.set("n", "<leader>du", dapui.toggle, { desc = "Debug: Toggle UI" })
vim.keymap.set({ "n", "v" }, "<leader>de", dapui.eval, { desc = "Debug: Evaluate expression" })
