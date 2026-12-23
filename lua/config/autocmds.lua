-- show cursor line only in active window
vim.api.nvim_create_autocmd({ "InsertLeave", "WinEnter" }, {
  callback = function()
    if vim.w.auto_cursorline then
      vim.wo.cursorline = true
      vim.w.auto_cursorline = nil
    end
  end,
})
vim.api.nvim_create_autocmd({ "InsertEnter", "WinLeave" }, {
  callback = function()
    if vim.wo.cursorline then
      vim.w.auto_cursorline = true
      vim.wo.cursorline = false
    end
  end,
})

vim.api.nvim_create_user_command("DotsKeys", function()
  require("util.dots_keys").open()
end, { desc = "Browse effective keybindings for this Neovim buffer" })

-- Most Neovim launches have no role in the Codex draft editor.
local draft
if vim.env.TMUX and vim.env.TMUX_PANE and (vim.v.argv[#vim.v.argv] or ""):match("/editor/[^/]+%.md$") then
  draft = require("util.codex_editor").setup()
end

if vim.env.TERMUX_VERSION and vim.env.TERMUX_APP__PID and vim.system and vim.uv then
  require("util.termux_editor").setup(draft)
end
