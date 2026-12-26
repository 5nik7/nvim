local platform = require("util.platform")
local M = {}

-- Kept for health reporting without enabling missing servers.
M.missing_servers = {}

local ts_modules = {
  ["angular-language-server"] = "@angular/language-server",
  ["svelte-language-server"] = "typescript-svelte-plugin",
  ["vue-language-server"] = "@vue/language-server",
}
local ts_paths = {}
local get_pkg_path

-- The extras request Mason paths while merging opts, before configure_servers runs.
-- Keep LazyVim's lookup intact for every other path and explicit caller option.
local function termux_pkg_path(pkg, path, opts)
  local module = ts_modules[pkg]
  if module and path == "/node_modules/" .. module and not opts then
    local location = get_pkg_path(pkg, path, { warn = false })
    ts_paths[location] = module
    return location
  end
  return get_pkg_path(pkg, path, opts)
end

function M.setup_termux_ts_plugins()
  if LazyVim.get_pkg_path ~= termux_pkg_path then
    get_pkg_path = LazyVim.get_pkg_path
    LazyVim.get_pkg_path = termux_pkg_path
  end
end

local function configure_ts_plugins(server)
  local tsserver = vim.tbl_get(server, "settings", "vtsls", "tsserver")
  if not (tsserver and tsserver.globalPlugins) then
    return
  end
  local prefix = vim.env.npm_config_prefix or vim.env.NPM_CONFIG_PREFIX or vim.env.PREFIX
  tsserver.globalPlugins = vim.tbl_filter(function(plugin)
    local module = ts_paths[plugin.location]
    if not module then
      return true
    end
    local dir = prefix and prefix ~= "" and vim.fs.joinpath(prefix, "lib", "node_modules", module)
    if dir and vim.fn.filereadable(vim.fs.joinpath(dir, "package.json")) == 1 then
      plugin.location = dir
      return true
    end
    return false
  end, tsserver.globalPlugins)
end

-- lspconfig builds these commands in functions. Svelte also checks the selected
-- project's node_modules before falling back to PATH.
local function framework_command(name, server, config)
  if name == "angularls" then
    return "ngserver"
  end
  if name == "svelte" and not platform.has("svelteserver") then
    local root_dir = server.root_dir or config.root_dir
    if type(root_dir) ~= "function" then
      return "svelteserver"
    end
    server.root_dir = function(bufnr, on_dir)
      root_dir(bufnr, function(dir)
        if dir and platform.has(vim.fs.joinpath(dir, "node_modules", ".bin", "svelteserver")) then
          on_dir(dir)
        end
      end)
    end
  end
end

function M.configure_servers(opts)
  local termux = platform.detect().termux
  if termux and LazyVim and LazyVim.get_pkg_path == termux_pkg_path then
    LazyVim.get_pkg_path = get_pkg_path
  end
  local mason_servers
  if not termux and LazyVim and LazyVim.has and LazyVim.has("mason-lspconfig.nvim") then
    mason_servers = require("mason-lspconfig.mappings").get_mason_map().lspconfig_to_package
  end
  for name, value in pairs(opts.servers or {}) do
    if name ~= "*" and value ~= false then
      local server = value == true and {} or value
      opts.servers[name] = server
      if termux then
        server.mason = false
        if name == "vtsls" then
          configure_ts_plugins(server)
        end
      end
      local native = server.mason == false or (mason_servers and not mason_servers[name])
      if server.enabled ~= false and native then
        local config = vim.lsp.config[name] or {}
        local cmd = server.cmd or config.cmd
        local executable = type(cmd) == "table" and cmd[1]
        if termux and not server.cmd and type(cmd) == "function" then
          executable = framework_command(name, server, config)
        end
        if executable and not platform.has(executable) then
          server.enabled = false
          M.missing_servers[name] = executable
        end
      end
    end
  end
end

function M.available_formatters(names, bufnr)
  local result = {}
  for key, value in pairs(names) do
    if type(key) ~= "number" then
      result[key] = value
    end
  end
  for _, name in ipairs(names) do
    if require("conform").get_formatter_info(name, bufnr).available then
      result[#result + 1] = name
    end
  end
  return result
end

function M.guard_formatters(opts)
  for ft, configured in pairs(opts.formatters_by_ft or {}) do
    opts.formatters_by_ft[ft] = function(bufnr)
      local names = type(configured) == "function" and configured(bufnr) or configured
      return M.available_formatters(names, bufnr)
    end
  end
end

function M.guard_linters(opts)
  local lint = require("lint")
  opts.linters = opts.linters or {}
  local seen = {}
  for _, names in pairs(opts.linters_by_ft or {}) do
    for _, name in ipairs(names) do
      if not seen[name] then
        seen[name] = true
        local base = lint.linters[name]
        if type(base) == "table" then
          local override = opts.linters[name] or {}
          local condition = override.condition or base.condition
          local command = override.cmd or base.cmd
          override.condition = function(ctx)
            if condition and not condition(ctx) then
              return false
            end
            local cmd = type(command) == "function" and command() or command
            return platform.has(cmd)
          end
          opts.linters[name] = override
        end
      end
    end
  end
end

function M.codelldb()
  local adapter = platform.tool("codelldb")
  if not adapter then
    return
  end
  local windows = platform.detect().windows
  local root = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", "codelldb", "extension", "lldb")
  local library = vim.fs.joinpath(root, windows and "bin" or "lib", windows and "liblldb.dll" or "liblldb.so")
  if vim.uv.fs_stat(library) then
    return adapter, library
  end
end

return M
