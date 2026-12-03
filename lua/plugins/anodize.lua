local dir = vim.env.ANODIZE_NVIM_DIR or vim.fn.expand("~/repos/Anodize.nvim")
return {
  {
    dir = dir,
    name = "anodize",
    enabled = vim.fn.filereadable(dir .. "/lua/anodize/init.lua") == 1,
    lazy = false,
    priority = 1000,
    opts = {
      source = "dots",
      transparent = true,
      terminal_colors = false,
      styles = {
        comments = {},
        keywords = {},
        functions = {},
        variables = {},
        floats = "normal",
        sidebars = "normal",
      },
      on_highlights = require("config.highlights.anodize").configure,
    },
    config = function(_, opts)
      require("util.dots_theme").install()
      require("anodize").setup(require("util.dots_config").theme(opts))
    end,
  },
}
