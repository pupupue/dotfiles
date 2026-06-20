return {
  {
    "echasnovski/mini.diff",
    opts = {
      view = { style = "sign" },
    },
    keys = {
      -- Toggle overlay to see previous changes
      {
        "<leader>go",
        function()
          require("mini.diff").toggle_overlay()
        end,
        desc = "Toggle diff overlay",
      },

      -- Yank hunk range under cursor (previous version)
      {
        "<leader>ghy",
        function()
          return require("mini.diff").operator("yank") .. "gh"
        end,
        expr = true,
        remap = true,
        desc = "Yank hunk reference",
      },
    },
  },
}
