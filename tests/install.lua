-- Lazy may report build failures without a failing process exit code.
-- Neovim 0.12+ reports E151 for doc/ folders without help files; that is not an install failure.
local function harmless(plugin, task)
  return task.name == "docs" and #vim.fn.globpath(plugin.dir .. "/doc", "**/*.txt", false, true) == 0
end

for name, plugin in pairs(require("lazy.core.config").plugins) do
  for _, task in ipairs(plugin._.tasks or {}) do
    if task:has_errors() and not harmless(plugin, task) then
      io.stderr:write(name .. ": " .. task:output() .. "\n")
      vim.cmd("cquit 1")
    end
  end
end
