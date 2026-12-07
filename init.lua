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

-- ========================
-- Bootstrap Lazy.nvim
-- ========================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
    local out = vim.fn.system({
        "git", "clone", "--filter=blob:none", "--branch=stable",
        "https://github.com/folke/lazy.nvim.git", lazypath
    })
    if vim.v.shell_error ~= 0 then
        error("Failed to clone lazy.nvim:\n" .. out)
    end
end
vim.opt.rtp:prepend(lazypath)

-- ========================
-- Plugins
-- ========================
require("lazy").setup({
    -- Core
    { "neovim/nvim-lspconfig" }, -- ships default configs (lsp/*.lua) for ts_ls, zls, ...
    { "hrsh7th/nvim-cmp" },
    { "hrsh7th/cmp-nvim-lsp" },
    { "hrsh7th/cmp-buffer" },
    { "hrsh7th/cmp-path" },
    -- `main` branch: full rewrite, requires Nvim 0.12+ and the tree-sitter CLI. Not lazy-loadable.
    { "nvim-treesitter/nvim-treesitter", lazy = false, build = ":TSUpdate" },
    { "mfussenegger/nvim-dap" },
    { "nvim-tree/nvim-tree.lua", dependencies = { "nvim-tree/nvim-web-devicons" } },
    { "ibhagwan/fzf-lua", dependencies = { "nvim-tree/nvim-web-devicons" } }, -- needs the `fzf` binary; uses `rg` for grep
    { "seblyng/roslyn.nvim" }, -- registers and enables the "roslyn" LSP config itself
    { "stevearc/conform.nvim" },
    {
        "folke/tokyonight.nvim",
        name = "tokyonight",
        priority = 1000,
        opts = {
            on_highlights = function(hl, c)
                hl.Comment = vim.tbl_extend("force", hl.Comment or {}, { italic = true })
                hl.Keyword = vim.tbl_extend("force", hl.Keyword or {}, { bold = true })
                hl["@attribute"] = { fg = "#BB9AF7" }
                hl["@variable.parameter"] = { fg = "#C0CAF5" } -- was @parameter (renamed upstream)
                hl["@property"] = { fg = "#7AA2F7" }
            end,
        },
    },
    { "ziglang/zig.vim" },
})

vim.cmd.colorscheme("tokyonight")

-- ========================
-- Autocompletion setup
-- ========================
local cmp = require("cmp")
cmp.setup({
    mapping = {
        ['<Tab>'] = cmp.mapping.select_next_item(),
        ['<S-Tab>'] = cmp.mapping.select_prev_item(),
        ['<CR>'] = cmp.mapping.confirm({ select = true }),
    },
    sources = cmp.config.sources(
        { { name = "nvim_lsp" }, { name = "path" } },
        { { name = "buffer" } }
    ),
})

-- ========================
-- Treesitter setup (nvim-treesitter `main` branch)
-- ========================
local ts_parsers = { "c_sharp", "lua", "json", "bash", "markdown", "dockerfile", "html", "css", "javascript", "typescript", "tsx", "zig" }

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
-- LSP setup (Nvim 0.12)
-- ========================

-- Shared by every server. Deep-merge so cmp's completion capabilities are kept
-- (a shallow tbl_extend replaced the whole textDocument table).
vim.lsp.config("*", {
    capabilities = vim.tbl_deep_extend(
        "force",
        require("cmp_nvim_lsp").default_capabilities(),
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
    ),
})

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
    end,
})

-- C#: roslyn.nvim defines and enables the "roslyn" config and finds the server on its own.
-- Install the server with:
--   dotnet tool install -g roslyn-language-server --prerelease
-- and make sure ~/.dotnet/tools is on PATH.

-- TypeScript / Zig: defaults come from nvim-lspconfig's lsp/ts_ls.lua and lsp/zls.lua.
vim.lsp.config("zls", { workspace_required = false })
vim.lsp.enable({ "ts_ls", "zls" })
