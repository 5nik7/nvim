-- Report the mode of a Codex Ctrl+G draft without publishing its path or text.
local M = {}

-- These are lualine's six section-A highlight groups, including Select,
-- virtual Replace, Ex, the hit-enter prompt and the two command prompts.
local modes = {
  insert = { "i", "ic", "ix" },
  visual = { "v", "vs", "V", "Vs", "\22", "\22s", "s", "S", "\19" },
  replace = { "R", "Rc", "Rx", "Rv", "Rvc", "Rvx", "r" },
  command = { "c", "cv", "ce", "rm", "r?" },
  terminal = { "t" },
}

function M.mode(code)
  for name, codes in pairs(modes) do
    if vim.tbl_contains(codes, code) then
      return name
    end
  end
  return "normal"
end

local function process(pid)
  local handle = io.open("/proc/" .. pid .. "/stat", "r")
  if not handle then
    return
  end
  local stat = handle:read(4096) or ""
  handle:close()
  return stat:match("^%d+ %((.*)%) %S (%d+) ")
end

local function draft_pid()
  local path = vim.v.argv[#vim.v.argv] or ""
  if not path:match("^/.*/editor/[^/]+%.md$") then
    return false
  end
  local dir = vim.fs.dirname(path)
  local homes = { (vim.env.HOME or "") .. "/.codex", (vim.uv.cwd() or "") .. "/.codex", vim.env.CODEX_HOME }
  for _, home in ipairs(homes) do
    local base = vim.uv.fs_realpath(home)
    if base and dir == base .. "/editor" then
      local parent = vim.uv.os_getppid()
      local name, grandparent = process(parent)
      if name == "codex" then
        return vim.uv.os_getpid()
      end
      -- The builtin TUI can run Lua in its own embedded Neovim child.
      -- In both cases publish the PID that Codex started directly.
      if name == "nvim" and vim.v.argv[2] == "--embed" and process(grandparent) == "codex" then
        return parent
      end
      return false
    end
  end
  return false
end

function M.setup()
  local pane = vim.env.TMUX_PANE or ""
  local editor = vim.system and vim.uv and vim.env.TMUX and pane:match("^%%%d+$") and draft_pid()
  if not editor then
    return
  end
  local group = vim.api.nvim_create_augroup("dots_codex_editor", { clear = true })
  local key = "@dots-codex-editor"
  local pid = tostring(editor)
  local job, last, closing

  -- Serialize asynchronous updates. Intermediate mode changes can be skipped
  -- as long as the latest one wins, even if tmux is temporarily busy.
  local function publish()
    if closing or job then
      return
    end
    local mode = M.mode(vim.api.nvim_get_mode().mode)
    if mode == last then
      return
    end
    -- The pane option already redraws the status. Only entry and exit need
    -- a new process inventory to establish or retire the editor PID.
    local argv = { "tmux", "set-option", "-p", "-t", pane, key, pid .. ":" .. mode }
    if not last then
      vim.list_extend(argv, { ";", "set-option", "-g", "@dots-status-revision", pid .. "1" })
    end
    last = mode
    local ok, result = pcall(
      vim.system,
      argv,
      { timeout = 300 },
      vim.schedule_wrap(function()
        job = nil
        publish()
      end)
    )
    if ok then
      job = result
    end
  end

  vim.api.nvim_create_autocmd("ModeChanged", { group = group, callback = publish })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      closing = true
      if job then
        pcall(job.wait, job)
      end
      local own = "#{m/r:^" .. pid .. ":,#{" .. key .. "}}"
      local clear = "set-option -pu -t "
        .. pane
        .. " "
        .. key
        .. " ; set-option -g @dots-status-revision "
        .. pid
        .. "0"
      -- Leave cleanup to tmux so editor exit cannot cancel a busy server's
      -- update. The PID guard protects an editor that has already replaced us.
      pcall(vim.fn.jobstart, { "tmux", "if-shell", "-F", "-t", pane, own, clear }, { detach = true })
    end,
  })
  -- LazyVim may load this after VimEnter.
  publish()
  return editor
end

return M
