return {
  "vim-test/vim-test",
  dependencies = {
    "preservim/vimux",
  },
  config = function()
    vim.keymap.set("n", "<leader>tn", ":TestNearest<CR>", {}) -- test nearest
    vim.keymap.set("n", "<leader>tf", ":TestFile<CR>", {}) -- test file
    vim.keymap.set("n", "<leader>ts", ":TestSuite<CR>", {}) -- test suite
    vim.keymap.set("n", "<leader>tl", ":TestLast<CR>", {}) -- test last
    vim.keymap.set("n", "<leader>tv", ":TestVisit<CR>", {}) -- test visit
    vim.cmd("let test#strategy = 'vimux'")
  end,
}
