-- Applied after LazyVim's extras and local specifications have assembled each plugin's options.
local prefs = require("util.dots_config")
local function spec(plugin, key, apply)
  return {
    plugin,
    optional = true,
    opts = function(_, opts)
      local icons = prefs.icon({ key })
      if icons then
        apply(opts, icons)
      end
    end,
  }
end

local function merge_at(opts, key, values)
  opts[key] = vim.tbl_deep_extend("force", opts[key] or {}, values)
end

local function crate_templates(target, defaults, icons)
  for key, glyph in pairs(icons) do
    if type(glyph) == "table" then
      target[key] = target[key] or {}
      crate_templates(target[key], defaults[key] or {}, glyph)
    else
      local format = target[key] or defaults[key]
      if type(format) == "string" then
        local prefix, old_icon, suffix = format:match("^(%s*)(%S+)(.*)$")
        if format:find("%%s", 1) then
          glyph = glyph:gsub("%%", "%%%%")
        end
        -- Some users supply a text-only native template. Keep their text as well.
        target[key] = old_icon and old_icon:byte() >= 128 and (prefix .. glyph .. suffix) or (glyph .. " " .. format)
      end
    end
  end
end

local providers = {
  spec("Saecki/crates.nvim", "crates", function(opts, values)
    local defaults = require("crates.config").build({ neoconf = { enabled = false } })
    crate_templates(opts, defaults, values)
  end),
  spec("linux-cultist/venv-selector.nvim", "venv_selector", function(opts, values)
    merge_at(opts, "options", { selected_venv_marker_icon = values.selected, picker_icons = values.picker })
  end),
  spec("folke/which-key.nvim", "which_key", function(opts, values)
    local icons = vim.deepcopy(values)
    local requested = icons.rules
    icons.rules = nil
    merge_at(opts, "icons", icons)
    if requested and opts.icons.rules ~= false then
      opts.icons.rules = opts.icons.rules or {}
      for _, rule in ipairs(require("which-key.icons").rules) do
        local glyph = requested[rule.plugin or rule.pattern]
        if glyph then
          table.insert(opts.icons.rules, vim.tbl_extend("force", rule, { icon = glyph }))
        end
      end
    end
  end),
  spec("MeanderingProgrammer/render-markdown.nvim", "render_markdown", function(opts, values)
    for _, section in ipairs({ "dash", "indent", "quote" }) do
      if values[section] then
        merge_at(opts, section, { icon = values[section] })
      end
    end
    if values.table_border then
      merge_at(opts, "pipe_table", { border = prefs.frames(values.table_border) })
    end
    if values.bullet then
      merge_at(opts, "bullet", { icons = prefs.frames(values.bullet) })
    end
    if values.callout then
      local defaults = require("render-markdown.settings").callout.default
      for name, glyph in pairs(values.callout) do
        local item = vim.tbl_get(opts, "callout", name) or {}
        local original = item.rendered or (defaults[name] or {}).rendered
        if original then
          merge_at(opts, "callout", { [name] = { rendered = glyph .. (original:match("^%S+(.*)$") or "") } })
        end
      end
    end
    for key, value in pairs(values.link or {}) do
      if key == "custom" then
        for name, glyph in pairs(value) do
          merge_at(opts, "link", { custom = { [name] = { icon = glyph } } })
        end
      elseif key == "wiki" or key == "footnote" then
        merge_at(opts, "link", { [key] = { icon = value } })
      else
        merge_at(opts, "link", { [key] = value })
      end
    end
  end),
  spec("nvim-mini/mini.icons", "mini", function(opts, values)
    for category, entries in pairs(values) do
      opts[category] = opts[category] or {}
      for name, glyph in pairs(entries) do
        local old = opts[category][name] or {}
        opts[category][name] = vim.tbl_extend("force", old, { glyph = glyph })
      end
    end
  end),
  spec("folke/snacks.nvim", "snacks", function(opts, values)
    if values.picker then
      opts.picker = opts.picker or {}
      local picker = vim.deepcopy(values.picker)
      if picker.prompt then
        opts.picker.prompt = picker.prompt
        picker.prompt = nil
      end
      if picker.toggles then
        for name, glyph in pairs(picker.toggles) do
          merge_at(opts.picker, "toggles", { [name] = name == "regex" and { icon = glyph } or glyph })
        end
        picker.toggles = nil
      end
      merge_at(opts.picker, "icons", picker)
    end
    if values.profiler then
      merge_at(opts, "profiler", { icons = values.profiler })
    end
    if values.toggle then
      merge_at(opts, "toggle", { icon = values.toggle })
    end
    if values.notifier then
      opts.notifier = opts.notifier or {}
      merge_at(opts.notifier, "icons", values.notifier)
    end
    if values.input then
      merge_at(opts, "input", values.input)
    end
    if values.indent then
      local indent = values.indent
      merge_at(opts, "indent", {
        char = indent.char,
        scope = indent.scope and { char = indent.scope },
        chunk = indent.chunk and { char = indent.chunk },
      })
    end
  end),
  spec("folke/snacks.nvim", "dashboard", function(opts, values)
    local actions = values.actions or {}
    for _, item in ipairs(vim.tbl_get(opts, "dashboard", "preset", "keys") or {}) do
      if actions[item.key] then
        item.icon = actions[item.key]
      end
    end
  end),
  spec("lewis6991/gitsigns.nvim", "gitsigns", function(opts, values)
    for section, rows in pairs(values) do
      for key, glyph in pairs(rows) do
        merge_at(opts, section, { [key] = { text = glyph } })
      end
    end
  end),
  spec("akinsho/bufferline.nvim", "bufferline", function(opts, values)
    local icons = vim.deepcopy(values)
    if icons.indicator then
      icons.indicator = { icon = icons.indicator }
    end
    merge_at(opts, "options", icons)
  end),
  spec("folke/noice.nvim", "noice", function(opts, values)
    for key, glyph in pairs(values.cmdline or {}) do
      merge_at(opts, "cmdline", { format = { [key] = { icon = glyph } } })
    end
    if values.kinds then
      merge_at(opts, "popupmenu", { kind_icons = values.kinds })
    end
  end),
  spec("folke/todo-comments.nvim", "todo", function(opts, values)
    for key, glyph in pairs(values) do
      merge_at(opts, "keywords", { [key] = { icon = glyph } })
    end
  end),
}
for key, plugin in pairs({
  trouble = "folke/trouble.nvim",
  neotest = "nvim-neotest/neotest",
  grug_far = "MagicDuck/grug-far.nvim",
}) do
  table.insert(
    providers,
    spec(plugin, key, function(opts, values)
      if values.running_animated then
        -- The published frames include the provider defaults for every omitted index.
        values = vim.deepcopy(values)
        values.running_animated = prefs.frames(values.running_animated)
      end
      merge_at(opts, "icons", values)
    end)
  )
end
return providers
