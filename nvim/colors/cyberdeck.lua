-- Cyberdeck for Neovim: the kitty palette mapped onto base16 slots, with the
-- syntax roles taken from vscode-theme/ so code reads the same in both editors.
-- mini.base16 does the bulk of the highlighting; the overrides below are only
-- what base16 cannot express.

local ok, base16 = pcall(require, "mini.base16")
if not ok then
  vim.notify("cyberdeck: mini.base16 is not installed, run :Lazy sync", vim.log.levels.WARN)
  return
end

vim.o.background = "dark"

base16.setup({
  palette = {
    base00 = "#0a0a0a", -- background
    base01 = "#161616", -- statusline, popups (kitty color0)
    base02 = "#2a2a2a", -- selection
    base03 = "#6a6a6a", -- comments, one step above kitty color8 to stay legible
    base04 = "#8a8a8a", -- dim UI text, between comments and body text
    base05 = "#e6e6e6", -- body text, variables
    base06 = "#eeeeee",
    base07 = "#ffffff",
    base08 = "#ff5c59", -- tags, headings
    base09 = "#8fc0bc", -- numbers, constants
    base0A = "#c9a85c", -- types, classes
    base0B = "#80b366", -- strings
    base0C = "#a0d488", -- escapes, regex
    base0D = "#8faacb", -- functions
    base0E = "#bc97b6", -- keywords: not red, which marks errors and deletions
    base0F = "#8a8a8a", -- operators, punctuation
  },
  use_cterm = true,
})
-- After setup: mini.base16 clears colors_name, and LazyVim reads it back.
vim.g.colors_name = "cyberdeck"

local hl = function(group, spec)
  vim.api.nvim_set_hl(0, group, spec)
end

-- Transparent editor area: kitty draws the ThinkPad wallpaper behind the text,
-- and a solid background here would cover it. Floats keep base01 so
-- completion menus stand out from the line art behind them.
for _, group in ipairs({
  "Normal",
  "NormalNC",
  "SignColumn",
  "FoldColumn",
  "LineNr",
  "EndOfBuffer",
  "StatusLine",
  "StatusLineNC",
  "TabLineFill",
}) do
  local spec = vim.api.nvim_get_hl(0, { name = group, link = false })
  spec.bg = nil
  spec.ctermbg = nil
  hl(group, spec)
end

-- Matches editorLineNumber.* and lineHighlightBackground in the VS Code theme.
hl("LineNr", { fg = "#5a5a5a" })
hl("CursorLineNr", { fg = "#ff5c59", bold = true })
hl("CursorLine", { bg = "#161616" })
hl("CursorLineSign", { bg = "#161616" })
hl("CursorLineFold", { bg = "#161616" })

-- variable.parameter in the VS Code theme
hl("@variable.parameter", { fg = "#f08a88" })
hl("@variable.builtin", { fg = "#bc97b6" })
hl("@constant", { fg = "#8fc0bc" })
hl("@property", { fg = "#6fa3a0" })
hl("@punctuation.bracket", { fg = "#e6e6e6" })
