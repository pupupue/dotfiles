return {
  {
    "williamboman/mason.nvim",
    opts = {},
  },
  {
    "williamboman/mason-lspconfig.nvim",
    opts = {
      auto_install = true,
    },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        tsserver = {},
        html = {},
        lua_ls = {},
        cssls = {}, -- CSS
        tailwindcss = {}, -- Tailwind
        eslint = {}, -- ESLint as LSP (fixes on save)
        jsonls = {}, -- JSON / tsconfig / package.json
        prismals = {}, -- Prisma (if you use it)
      },
    },
  },
}
