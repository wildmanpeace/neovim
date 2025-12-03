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

-- ========================
-- Bootstrap Lazy.nvim
-- ========================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git", lazypath
    })
end
vim.opt.rtp:prepend(lazypath)

-- ========================
-- Plugins
-- ========================
require("lazy").setup({
    -- Core
    { "neovim/nvim-lspconfig" }, -- optional but still useful
    { "hrsh7th/nvim-cmp" },
    { "hrsh7th/cmp-nvim-lsp" },
    { "hrsh7th/cmp-buffer" },
    { "hrsh7th/cmp-path" },
    { "nvim-treesitter/nvim-treesitter", build = ":TSUpdate" },
    { "mfussenegger/nvim-dap" },
    { "nvim-tree/nvim-tree.lua", dependencies = { "nvim-tree/nvim-web-devicons" } },
    { "nvim-telescope/telescope.nvim", dependencies = { "nvim-lua/plenary.nvim" } },
    { "seblyng/roslyn.nvim" }, -- optional helper
    { "stevearc/conform.nvim" },
    { "folke/tokyonight.nvim", name = "tokyonight", priority = 1000},
    { 'nvim-flutter/flutter-tools.nvim', lazy = false,
        dependencies = {
            'nvim-lua/plenary.nvim',
            'stevearc/dressing.nvim', -- optional for vim.ui.select
        },
        config = true,
    },
    { 'ziglang/zig.vim' },
})

vim.cmd.colorscheme "tokyonight"

vim.cmd([[
    hi Comment gui=italic
    hi Keyword gui=bold
    hi @attribute ctermfg=176 guifg=#BB9AF7
    hi @parameter ctermfg=248 guifg=#C0CAF5
    hi @property ctermfg=110 guifg=#7AA2F7
]])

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
    sources = {
        { name = "nvim_lsp" }
    }
})

-- ========================
-- Treesitter setup
-- ========================
require("nvim-treesitter.configs").setup({
    ensure_installed = { "c_sharp", "lua", "json", "bash", "markdown", "dockerfile", "html", "css", "dart", "javascript", "typescript", "zig" },
    highlight = { enable = true },
})

-- ========================
-- nvim-tree setup
-- ========================
require("nvim-tree").setup()
vim.keymap.set("n", "<leader>e", ":NvimTreeToggle<CR>", { desc = "Toggle file tree" })

-- ========================
-- Telescope setup
-- ========================
require("telescope").setup()
vim.keymap.set("n", "<leader>ff", "<cmd>Telescope find_files<CR>", { desc = "Find Files" })
vim.keymap.set("n", "<leader>fg", "<cmd>Telescope live_grep<CR>", { desc = "Grep Files" })
vim.keymap.set("n", "<leader>fb", "<cmd>Telescope buffers<CR>", { desc = "Find Buffers" })
vim.keymap.set("n", "<leader>fh", "<cmd>Telescope help_tags<CR>", { desc = "Find Help" })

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

-- Keymap to format
vim.keymap.set("n", "<leader>f", function()
    require("conform").format({ async = true, lsp_fallback = true })
end, { desc = "Format file" })

-- ========================
-- LSP setup for Neovim 0.11
-- ========================
vim.lsp.config("roslyn", {
    cmd = {
        "/usr/local/share/dotnet/dotnet",
        vim.fn.expand("~/.local/share/roslyn-lsp/Microsoft.CodeAnalysis.LanguageServer.dll"),
        "--logLevel=Information",
        "--extensionLogDirectory=" .. vim.fs.dirname(vim.lsp.get_log_path()),
        "--stdio",
    },
    filetypes = { "cs" },
    root_markers = { "*.csproj", "*.sln", "global.json", "nuget.config", ".git" },
    capabilities = vim.tbl_extend(
        "force",
        require("cmp_nvim_lsp").default_capabilities(),
        {
            textDocument = {
                semanticTokens = {
                    dynamicRegistration = false,
                    tokenTypes = {},
                    tokenModifiers = {},
                    formats = {"relative"}
                }
            }
        }
    ),
    on_attach = function(client, bufnr)
        local opts = { buffer = bufnr, noremap = true, silent = true }
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
        vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        --vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        --vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
        vim.keymap.set("n", "gr", "<cmd>Telescope lsp_references<CR>", opts)
        vim.keymap.set("n", "ci", vim.lsp.buf.incoming_calls,opts)
        vim.keymap.set("n", "co", vim.lsp.buf.outgoing_calls,opts)
        vim.keymap.set("n", "<leader>gi", "<cmd>Telescope lsp_implementations<CR>", { desc = "Go to Implementation"})
    end,
})


vim.lsp.config("dartls", {
    cmd = { "/Users/alexanderwild/Programming/Flutter/flutter/bin/dart", "language-server", "--protocol=lsp" },
    filetypes = { "dart" },
    capabilities = vim.tbl_extend(
        "force",
        require("cmp_nvim_lsp").default_capabilities(),
        {
            textDocument = {
                semanticTokens = {
                    dynamicRegistration = false,
                    tokenTypes = {},
                    tokenModifiers = {},
                    formats = {"relative"}
                }
            }
        }
    ),   root_dir = require('lspconfig.util').root_pattern("pubspec.yaml"),
    on_attach = function(client, bufnr)
        local opts = { buffer = bufnr, noremap = true, silent = true }
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
        vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        --vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
        vim.keymap.set("n", "gr", "<cmd>Telescope lsp_references<CR>", opts)
        vim.keymap.set("n", "ci", vim.lsp.buf.incoming_calls,opts)
        vim.keymap.set("n", "co", vim.lsp.buf.outgoing_calls,opts)
        vim.keymap.set("n", "<leader>ca", "<cmd>Telescope lsp_code_actions<cr>", { desc = "Telescope Code Actions" })
        vim.keymap.set("n", "<leader>gi", "<cmd>Telescope lsp_implementations<CR>", { desc = "Go to Implementation"})
    end,

})

vim.lsp.config("tsserver", {
    cmd = { "typescript-language-server", "--stdio" },
    filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
    root_markers = { "package.json", "tsconfig.json", "jsconfig.json", ".git" },
    capabilities = vim.tbl_extend(
        "force",
        require("cmp_nvim_lsp").default_capabilities(),
        {
            textDocument = {
                semanticTokens = {
                    dynamicRegistration = false,
                    tokenTypes = {},
                    tokenModifiers = {},
                    formats = { "relative" }
                }
            }
        }
    ),
    on_attach = function(client, bufnr)
        local opts = { buffer = bufnr, noremap = true, silent = true }
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
        vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        vim.keymap.set("n", "gr", "<cmd>Telescope lsp_references<CR>", opts)
        vim.keymap.set("n", "ci", vim.lsp.buf.incoming_calls, opts)
        vim.keymap.set("n", "co", vim.lsp.buf.outgoing_calls, opts)
        vim.keymap.set("n", "<leader>gi", "<cmd>Telescope lsp_implementations<CR>", { desc = "Go to Implementation"})
    end,
})

vim.lsp.config("zls", {
    cmd = { 'zls' },
    filetypes = { 'zig', 'zir' },
    root_markers = { 'zls.json', 'build.zig', '.git' },
    workspace_required = false,
    capabilities = vim.tbl_extend(
        "force",
        require("cmp_nvim_lsp").default_capabilities(),
        {
            textDocument = {
            semanticTokens = {
            dynamicRegistration = false,
            tokenTypes = {},
            tokenModifiers = {},
            formats = { "relative" }
        }
    }
}),
    on_attach = function(client, bufnr)
        local opts = { buffer = bufnr, noremap = true, silent = true }
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
        vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
        vim.keymap.set("n", "gr", "<cmd>Telescope lsp_references<CR>", opts)
        vim.keymap.set("n", "ci", vim.lsp.buf.incoming_calls, opts)
        vim.keymap.set("n", "co", vim.lsp.buf.outgoing_calls, opts)
        vim.keymap.set("n", "<leader>gi", "<cmd>Telescope lsp_implementations<CR>", { desc = "Go to Implementation"})
    end,

})

-- Enable Roslyn globally (will attach to matching filetypes)
vim.lsp.enable("roslyn")
vim.lsp.enable("dartls")
vim.lsp.enable("tsserver")
vim.lsp.enable("zls")
