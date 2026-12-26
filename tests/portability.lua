-- No plugins or personal configuration required: nvim --headless -u NONE -i NONE -l tests/portability.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local platform = require("util.platform")
local tools = require("util.tools")
local original = {
  has = vim.fn.has,
  executable = vim.fn.executable,
  exepath = vim.fn.exepath,
  resolve = vim.fn.resolve,
  uname = vim.uv.os_uname,
}
local available, windows, wsl = {}, false, false
vim.env.TERMUX_VERSION, vim.env.PREFIX, vim.env.CC = nil, nil, nil
-- Install partial test doubles without redefining the upstream API types.
rawset(vim.fn, "has", function(name)
  if name == "win32" then
    return windows and 1 or 0
  end
  if name == "wsl" then
    return wsl and 1 or 0
  end
  return original.has(name)
end)
rawset(vim.fn, "executable", function(cmd)
  return available[cmd] and 1 or 0
end)
rawset(vim.fn, "exepath", function(cmd)
  return available[cmd] and ("/tools with spaces/" .. cmd) or ""
end)
rawset(vim.fn, "resolve", function(path)
  return path
end)
rawset(vim.uv, "os_uname", function()
  return { sysname = windows and "Windows_NT" or "Linux" }
end)

local count = 0
local function check(value, message)
  assert(value, message)
  count = count + 1
end

check(platform.detect().name == "Linux", "Linux detection")
check(platform.clipboard() == nil and platform.shell() == nil, "Linux defaults preserved")
vim.env.TERMUX_VERSION = "test"
check(platform.detect().termux, "Termux environment detection")
check(platform.clipboard() == nil, "missing Termux API")
available["termux-clipboard-set"] = true
check(platform.clipboard() == nil, "partial Termux API")
available["termux-clipboard-get"] = true
check(platform.clipboard().copy["+"][1] == "termux-clipboard-set", "Termux clipboard")
vim.env.TERMUX_VERSION = nil
vim.env.PREFIX = "/data/user/0/com.termux/files/usr"
check(platform.detect().termux, "Termux prefix detection")
vim.env.PREFIX = nil
wsl = true
check(platform.detect().wsl and platform.clipboard() == nil, "WSL without provider")
available["win32yank.exe"] = true
check(platform.clipboard().paste["+"][1] == "/tools with spaces/win32yank.exe", "WSL argv preserves spaces")
check(platform.clipboard().paste["+"][3] == "--lf", "WSL newline conversion")
wsl, windows = false, true
check(platform.detect().windows and platform.shell() == nil, "Windows default shell fallback")
available.powershell = true
check(platform.shell() == "powershell", "Windows PowerShell fallback")
available.pwsh = true
check(platform.shell() == "pwsh", "PowerShell Core preference")
windows = false

local lazyvim = { terminal = {
  setup = function()
    error("Unix shell must not be changed")
  end,
} }
rawset(_G, "LazyVim", lazyvim)
vim.g.clipboard = { name = "custom" }
dofile("lua/config/options.lua")
check(vim.g.clipboard.name == "custom", "explicit clipboard survives options")
vim.g.clipboard = false
dofile("lua/config/options.lua")
check(vim.g.clipboard == false, "explicit default-provider setting preserved")
windows = true
available.pwsh = nil
lazyvim.terminal.setup = function()
  vim.o.shellcmdflag = "-Command $PSStyle.OutputRendering='plaintext';Write-Output"
end
dofile("lua/config/options.lua")
check(not vim.o.shellcmdflag:find("PSStyle", 1, true), "Windows PowerShell 5.1 flags avoid PSStyle")
windows = false

available = { cc = true, ["tree-sitter"] = true, tar = true, curl = true }
check(platform.can_build_parsers(), "parser prerequisites present")
available.cc = nil
check(not platform.can_build_parsers(), "parser compiler absent")

vim.env.TERMUX_VERSION = "test"
vim.lsp.config("test_missing", { cmd = { "absent-server" } })
vim.lsp.config("test_present", { cmd = { "present-server" } })
available["present-server"] = true
local opts = { servers = { test_missing = {}, test_present = {}, disabled = false, ["*"] = {} } }
tools.configure_servers(opts)
check(opts.servers.test_missing.enabled == false, "missing native LSP skipped")
check(opts.servers.test_present.enabled ~= false and opts.servers.test_present.mason == false, "native LSP retained")
check(opts.servers["*"].mason == nil and opts.servers.disabled == false, "wildcards and explicit disable preserved")
vim.env.TERMUX_VERSION = nil
opts = { servers = { test_missing = {} } }
tools.configure_servers(opts)
check(
  opts.servers.test_missing.enabled == nil and opts.servers.test_missing.mason == nil,
  "desktop Mason installation retained"
)

local formatter_available = { jq = true }
package.loaded.conform = {
  get_formatter_info = function(name)
    return { available = formatter_available[name] == true }
  end,
}
opts = dofile("lua/plugins/formatting.lua")[1].opts
tools.guard_formatters(opts)
check(vim.deep_equal(opts.formatters_by_ft.json(0), { "jq", stop_after_first = true }), "JSON jq fallback")
check(vim.deep_equal(opts.formatters_by_ft.jsonc(0), { stop_after_first = true }), "JSONC excludes jq")
formatter_available.prettier = true
check(opts.formatters_by_ft.jsonc(0)[1] == "prettier", "JSONC prettier fallback")
formatter_available.prettierd = true
check(opts.formatters_by_ft.json(0)[1] == "prettierd", "formatter precedence")

local project_config = false
package.loaded.lint = { linters = { example = { cmd = "linter" } } }
opts = {
  linters_by_ft = { lua = { "example" } },
  linters = { example = {
    condition = function(_)
      return project_config
    end,
  } },
}
tools.guard_linters(opts)
check(not opts.linters.example.condition({}), "linter project condition preserved")
project_config = true
check(not opts.linters.example.condition({}), "missing linter skipped")
available.linter = true
check(opts.linters.example.condition({}), "available linter with project config")

-- Importing specs on a fresh install must not require Catppuccin.
package.preload["catppuccin.palettes"] = function()
  error("eager palette import")
end
check(type(dofile("lua/plugins/catppuccin.lua")) == "table", "theme discovery before installation")

-- Snacks previews every listed colorscheme, including the first result on open.
local schemes = dofile("lua/plugins/snacks.lua")[1].opts.picker.sources.colorschemes
local function listed(name)
  return schemes.transform({ text = name }) ~= false
end
local snapshot
local legacy = require("util.dots_theme_legacy")
local read = legacy.read
legacy.read = function()
  return snapshot
end
check(not listed("dots-pywal16"), "picker skips Dots Pywal without a snapshot")
snapshot = { data = { theme = "catppuccin" } }
check(not listed("dots-pywal16") and listed("habamax"), "picker filters only the unavailable Dots scheme")
snapshot.data.theme = "pywal16"
check(listed("dots-pywal16"), "picker offers Dots Pywal for its selected snapshot")
legacy.read = read
local filereadable = vim.fn.filereadable
local export_path
rawset(vim.fn, "filereadable", function(path)
  return path == export_path and 1 or 0
end)
check(not listed("pywal16"), "picker skips native Pywal without a wal export")
local previous_export = vim.env.PYWAL_CACHE_FILE
vim.env.PYWAL_CACHE_FILE = "/test/wal export.vim"
export_path = vim.env.PYWAL_CACHE_FILE
check(listed("pywal16"), "picker offers native Pywal for a readable export")
vim.env.PYWAL_CACHE_FILE = previous_export
rawset(vim.fn, "filereadable", filereadable)

---@type snacks.Config
local dashboard_opts = dofile("lua/plugins/dashboard.lua")[1].opts
local dashboard = dashboard_opts.dashboard.formats.file
local parts = dashboard({ file = [[C:\Users\Test User\project\main.lua]] }, { width = 120 })
check(parts[#parts][1] == "main.lua", "Windows dashboard filename")

local function portability_specs()
  local specs = {}
  for _, spec in ipairs(dofile("lua/config/portability.lua")) do
    specs[spec[1]] = spec
  end
  return specs
end

vim.env.TERMUX_VERSION = "test"
local specs = portability_specs()
check(specs["mason-org/mason.nvim"].enabled == false, "Termux disables Mason dependency")
check(specs["mason-org/mason-lspconfig.nvim"].enabled == false, "Termux disables Mason LSP dependency")
local lsp = specs["neovim/nvim-lspconfig"]
local warned = {}
local function mason_path(pkg, path, options)
  if not options or options.warn ~= false then
    warned[#warned + 1] = pkg
  end
  return "/mason/packages/" .. pkg .. path
end
lazyvim.get_pkg_path = mason_path
lsp.init()
lsp.init()
local plugins = {
  {
    name = "@angular/language-server",
    location = lazyvim.get_pkg_path("angular-language-server", "/node_modules/@angular/language-server"),
  },
  {
    name = "typescript-svelte-plugin",
    location = lazyvim.get_pkg_path("svelte-language-server", "/node_modules/typescript-svelte-plugin"),
  },
  {
    name = "@vue/typescript-plugin",
    location = lazyvim.get_pkg_path("vue-language-server", "/node_modules/@vue/language-server"),
    languages = { "vue" },
  },
  { name = "custom", location = "/custom/plugin" },
}
lazyvim.get_pkg_path("other", "/node_modules/other")
lazyvim.get_pkg_path("vue-language-server", "/other")
check(
  vim.deep_equal(warned, { "other", "vue-language-server" }),
  "only framework lookups skip Mason warnings on Termux"
)
local vue = vim.fs.joinpath(vim.fn.stdpath("data"), "npm prefix", "lib", "node_modules", "@vue/language-server")
local prefix = vim.env.npm_config_prefix
vim.env.npm_config_prefix = vim.fs.joinpath(vim.fn.stdpath("data"), "npm prefix")
rawset(vim.fn, "filereadable", function(path)
  return path == vim.fs.joinpath(vue, "package.json") and 1 or 0
end)
local tsserver = { globalPlugins = plugins }
lsp.opts(nil, { servers = { vtsls = { settings = { vtsls = { tsserver = tsserver } } } } })
rawset(vim.fn, "filereadable", filereadable)
vim.env.npm_config_prefix = prefix
check(
  #tsserver.globalPlugins == 2 and tsserver.globalPlugins[2].name == "custom",
  "skip only missing framework plugins"
)
local plugin = tsserver.globalPlugins[1]
check(plugin.location == vue and plugin.languages[1] == "vue", "use native npm location and retain Vue options")
check(lazyvim.get_pkg_path == mason_path, "restore LazyVim lookup after merging server options")

-- These lspconfig launchers construct their command at runtime.
local function launch()
  error("must not start a server during setup")
end
local project = "/sample project"
vim.lsp.config("angularls", { cmd = launch })
vim.lsp.config("svelte", {
  cmd = launch,
  root_dir = function(_, on_dir)
    on_dir(project)
  end,
})
local servers = { angularls = {}, svelte = {} }
lsp.opts(nil, { servers = servers })
check(servers.angularls.enabled == false and tools.missing_servers.angularls == "ngserver", "skip missing ngserver")
local selected
local function select_project(dir)
  selected = dir
end
servers.svelte.root_dir(1, select_project)
check(selected == nil, "skip missing svelteserver")
available[vim.fs.joinpath(project, "node_modules", ".bin", "svelteserver")] = true
servers.svelte.root_dir(1, select_project)
check(selected == project, "preserve project-local svelteserver")
available.ngserver, available.svelteserver = true, true
servers = { angularls = {}, svelte = {} }
lsp.opts(nil, { servers = servers })
check(servers.angularls.enabled ~= false and not servers.svelte.root_dir, "retain native framework launchers")

opts = { ensure_installed = { "lua", "python" } }
specs["nvim-treesitter/nvim-treesitter"].opts(nil, opts)
check(#opts.ensure_installed == 0, "missing parser prerequisites override extra install lists")
check(specs["mfussenegger/nvim-jdtls"].cond() == false, "Java skipped without native launcher")
local jdk_bin = vim.fs.joinpath(vim.fn.stdpath("data"), "jdtls", "jdk", "bin")
available.jdtls = true
available[vim.fs.joinpath(jdk_bin, "java")] = true
check(not specs["mfussenegger/nvim-jdtls"].cond(), "Termux ignores desktop JDK")
check(specs["mrcjkb/rustaceanvim"].cond() == false, "Rust skipped without analyzer")
opts = { adapters = { ["rustaceanvim.neotest"] = {}, ["neotest-python"] = {} } }
specs["nvim-neotest/neotest"].opts(nil, opts)
check(
  opts.adapters["rustaceanvim.neotest"] == nil and opts.adapters["neotest-python"] ~= nil,
  "missing Rust adapter does not remove Python tests"
)
vim.env.TERMUX_VERSION = nil
windows = true
check(portability_specs()["neovim/nvim-lspconfig"].init == nil, "desktop keeps LazyVim package lookups")
local jdtls = portability_specs()["mfussenegger/nvim-jdtls"]
local java = vim.fs.joinpath(jdk_bin, "java.exe")
available[java] = true
check(jdtls.cond(), "private JDK works without Java on PATH")
available.java = true
opts = {}
jdtls.opts(nil, opts)
check(opts.cmd[2] == "--java-executable=" .. java, "private JDK takes precedence for JDTLS")
available[java] = nil
jdtls.opts(nil, opts)
check(jdtls.cond() and not table.concat(opts.cmd):find("--java-executable", 1, true), "default Java fallback")

local stat = vim.uv.fs_stat
local library_exists = true
available.codelldb = true
rawset(vim.uv, "fs_stat", function()
  if library_exists then
    return { type = "file" }
  end
end)
local adapter, library = tools.codelldb()
check(adapter ~= nil and library ~= nil and library:match("/bin/liblldb%.dll$") ~= nil, "Windows CodeLLDB DLL layout")
library_exists = false
check(tools.codelldb() == nil, "incomplete CodeLLDB installation skipped")
windows = false
library_exists = true
adapter, library = tools.codelldb()
check(adapter ~= nil and library ~= nil and library:match("/lib/liblldb%.so$") ~= nil, "Linux CodeLLDB library layout")
rawset(vim.uv, "fs_stat", stat)
print("PASS: " .. count .. " portability assertions")
