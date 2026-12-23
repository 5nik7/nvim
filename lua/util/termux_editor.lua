-- Termux drawer metadata follows the selected buffer, never its contents.
local M = {}
local key = "@dots-drawer-editor"

-- The builtin TUI can run this code in a detached --embed child. Only
-- the outer process owns the PTY and matches the drawer's foreground PID.
local function owner(pid)
  local base = "/proc/" .. pid
  local file = io.open(base .. "/stat", "r")
  if not file then
    return
  end
  local stat = file:read(4096) or ""
  file:close()
  local rest = stat:match("^%d+ %(nvim%) (.*)$")
  local tty = vim.uv.fs_readlink(base .. "/fd/0")
  if not rest or not tty or not tty:match("^/dev/pts/%d+$") then
    return
  end
  local fields = vim.split(rest, " ", { plain = true })
  if fields[3] == fields[6] and fields[5] ~= "0" and fields[20] then
    return fields[20], tty
  end
end

local function buffer_name(draft)
  if vim.bo.buftype ~= "" then
    return ""
  end
  local path = vim.api.nvim_buf_get_name(0)
  if path:sub(1, 1) ~= "/" or #path > 4096 or path:find("%c") then
    return ""
  end
  if vim.fn.list2str(vim.fn.str2list(path, 1), 1) ~= path then
    return ""
  end
  local info = vim.uv.fs_stat(path)
  if info and info.type ~= "file" then
    return ""
  end
  return draft and vim.fs.basename(path) or path
end

local function pane_command(pane, tty, prefix, path)
  -- Only fixed syntax, numeric identities and hex bytes reach tmux's parser.
  local hex = path:gsub(".", function(c)
    return string.format("%02x", c:byte())
  end)
  local same = "#{==:#{pane_tty}," .. tty .. "}"
  local set = "set-option -p -t " .. pane .. " " .. key .. " " .. prefix .. hex
  return { "tmux", "if-shell", "-F", "-t", pane, same, set }
end

local function plain_title(output)
  if output == "\t\n" then
    -- The renderer disabled automatic updates during this editor session.
    vim.o.title = false
    return
  end
  local title, restore = output:match("^([^\t\n]+)\t([^\t\n]*)\n$")
  if not title or title:find("%c") or restore:find("%c") then
    return
  end
  -- titlestring is a statusline format. Keep file names such as %{...} inert.
  vim.o.titleold = restore
  vim.o.titlelen = 0
  vim.o.titlestring = title:gsub("%%", "%%%%")
  vim.o.title = true
end

function M.setup(draft)
  if vim.env.SSH_TTY or vim.env.SSH_CLIENT or vim.env.SSH_CONNECTION then
    return
  end
  local pane = vim.env.TMUX and (vim.env.TMUX_PANE or "")
  local helper = (vim.env.DOTS or "") .. "/lib/dots/termux_editor.py"
  if pane then
    if not pane:match("^%%%d+$") then
      return
    end
  elseif vim.o.title or not vim.env.DOTS or not helper:match("^/") or vim.fn.filereadable(helper) ~= 1 then
    return
  end
  local pid = draft or (vim.v.argv[2] == "--embed" and vim.uv.os_getppid() or vim.uv.os_getpid())
  local start, tty = owner(pid)
  if not start then
    return
  end
  local prefix = pid .. ":" .. start .. (draft and ":d:" or ":f:")
  local group = vim.api.nvim_create_augroup("dots_termux_editor", { clear = true })
  local last, job, queued, closing
  local function context(path)
    return pane and path or (vim.uv.cwd() or "") .. "\0" .. path
  end

  -- A single outstanding job coalesces rapid switches and avoids sending
  -- stale titles. No work runs on typing, cursor movement or mode changes.
  local function publish()
    queued = false
    if closing or job or #vim.api.nvim_list_uis() == 0 then
      return
    end
    local path = buffer_name(draft)
    local current = context(path)
    if current == last or owner(pid) ~= start then
      return
    end
    local argv = pane and pane_command(pane, tty, prefix, path)
      or { "python3", "-B", "-S", helper, tostring(pid), start }
    local opts = pane and { timeout = 500 } or { timeout = 2500, stdin = path }
    local ok, result = pcall(
      vim.system,
      argv,
      opts,
      vim.schedule_wrap(function(done)
        job = nil
        if closing then
          return
        end
        if done.code == 0 then
          last = current
          if not pane and context(buffer_name(false)) == current and owner(pid) == start then
            plain_title(done.stdout)
          end
        end
        if queued then
          publish()
        end
      end)
    )
    if ok then
      job = result
    end
  end

  local function update()
    if not queued and not closing then
      queued = true
      if not job then
        vim.schedule(publish)
      end
    end
  end
  vim.api.nvim_create_autocmd({ "UIEnter", "BufEnter", "BufFilePost", "WinEnter", "DirChanged" }, {
    group = group,
    callback = update,
  })
  vim.api.nvim_create_autocmd("OptionSet", { group = group, pattern = "buftype", callback = update })
  vim.api.nvim_create_autocmd("VimResume", {
    group = group,
    callback = function()
      -- Another foreground editor may have published and cleared its own marker.
      last = nil
      update()
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      closing = true
      if not pane then
        return
      end
      if job then
        pcall(job.wait, job)
      end
      local own = "#{m/r:^" .. prefix .. ",#{" .. key .. "}}"
      local clear = "set-option -pu -t " .. pane .. " " .. key
      pcall(vim.fn.jobstart, { "tmux", "if-shell", "-F", "-t", pane, own, clear }, { detach = true })
    end,
  })
  update()
end

return M
