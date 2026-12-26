local platform = require("util.platform")
local tools = require("util.tools")
local termux = platform.detect().termux
-- Set by scripts/check.py: Mason downloads started in a headless test would be aborted on exit.
local skip_mason_installs = vim.env.NVIM_PORTABILITY_SKIP_MASON_INSTALL == "1"

-- JDTLS can require a newer JDK than the project uses.
local function jdtls_java()
  if not termux then
    local binary = platform.detect().windows and "java.exe" or "java"
    local java = vim.fs.joinpath(vim.fn.stdpath("data"), "jdtls", "jdk", "bin", binary)
    if platform.has(java) then
      return java
    end
  end
end

-- This module is imported last, after extras have contributed dependencies/options.
return {
  {
    "mason-org/mason.nvim",
    enabled = not termux,
    opts = function(_, opts)
      if skip_mason_installs then
        opts.ensure_installed = {}
      end
    end,
  },
  { "mason-org/mason-lspconfig.nvim", enabled = not termux },
  {
    "neovim/nvim-lspconfig",
    init = termux and tools.setup_termux_ts_plugins or nil,
    opts = function(_, opts)
      tools.configure_servers(opts)
    end,
  },
  {
    "stevearc/conform.nvim",
    opts = function(_, opts)
      tools.guard_formatters(opts)
    end,
  },
  {
    "mfussenegger/nvim-lint",
    opts = function(_, opts)
      tools.guard_linters(opts)
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    build = function()
      require("util.treesitter").setup()
      if platform.can_build_parsers() then
        vim.env.CC = vim.env.CC or platform.compiler()
        require("nvim-treesitter").update(nil, { summary = true })
      end
    end,
    opts = function(_, opts)
      require("util.treesitter").setup()
      if platform.can_build_parsers() then
        vim.env.CC = vim.env.CC or platform.compiler()
      else
        -- Existing parsers still provide highlighting, folds, and indentation.
        opts.ensure_installed = {}
      end
    end,
  },
  {
    "saghen/blink.cmp",
    optional = true,
    opts = { fuzzy = { implementation = "prefer_rust" } },
  },
  {
    "mfussenegger/nvim-jdtls",
    optional = true,
    cond = function()
      return platform.tool("jdtls") ~= nil and (platform.has("java") or jdtls_java() ~= nil)
    end,
    opts = function(_, opts)
      opts.cmd = { platform.tool("jdtls") or "jdtls" }
      local java = jdtls_java()
      if java then
        opts.cmd[#opts.cmd + 1] = "--java-executable=" .. java
      end
      -- Only inject Lombok when it actually exists (native jdtls need not use Mason).
      local lombok = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "share", "jdtls", "lombok.jar")
      if not termux and vim.uv.fs_stat(lombok) then
        opts.cmd[#opts.cmd + 1] = "--jvm-arg=-javaagent:" .. lombok
      end
    end,
  },
  {
    "iamcco/markdown-preview.nvim",
    optional = true,
    cond = function()
      return platform.has("node") and platform.has("npm")
    end,
    -- Use Node on all platforms; the upstream Linux binary is not a Termux binary.
    build = function(plugin)
      local command = platform.detect().windows
          and { vim.env.COMSPEC or "cmd.exe", "/d", "/s", "/c", "npm install --omit=dev --ignore-scripts" }
        or { "npm", "install", "--omit=dev", "--ignore-scripts" }
      local result = vim.system(command, { cwd = vim.fs.joinpath(plugin.dir, "app"), text = true }):wait()
      assert(result.code == 0, result.stderr or "Markdown preview dependencies could not be installed")
    end,
  },
  {
    "linux-cultist/venv-selector.nvim",
    optional = true,
    -- It reports an error on every Python buffer when fd is missing.
    cond = function()
      return platform.has("fd") or platform.has("fdfind")
    end,
  },
  {
    "mrcjkb/rustaceanvim",
    optional = true,
    -- rustaceanvim 9 requires Neovim 0.12; 8.x is the last release for 0.11.
    version = vim.fn.has("nvim-0.12") == 0 and "^8" or nil,
    cond = function()
      return platform.tool("rust-analyzer") ~= nil
    end,
    config = function(_, opts)
      opts.server = opts.server or {}
      opts.server.cmd = { platform.tool("rust-analyzer") or "rust-analyzer" }
      local adapter, library = tools.codelldb()
      opts.dap = opts.dap or {}
      opts.dap.adapter = adapter and library and require("rustaceanvim.config").get_codelldb_adapter(adapter, library)
        or false
      vim.g.rustaceanvim = vim.tbl_deep_extend("keep", vim.g.rustaceanvim or {}, opts)
    end,
  },
  {
    "nvim-neotest/neotest",
    optional = true,
    dependencies = { "nvim-neotest/nvim-nio", "nvim-lua/plenary.nvim" },
    opts = function(_, opts)
      if not platform.tool("rust-analyzer") and opts.adapters then
        opts.adapters["rustaceanvim.neotest"] = nil
      end
    end,
  },
  {
    "mfussenegger/nvim-dap",
    optional = true,
    opts = function()
      if not platform.tool("kotlin-debug-adapter") then
        local dap = require("dap")
        dap.adapters.kotlin = nil
        dap.configurations.kotlin = nil
      end
    end,
  },
}
