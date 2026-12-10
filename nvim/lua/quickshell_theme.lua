-- Reads ~/.config/kitty/theme.conf (copied there by your Quickshell theme switcher)
-- and builds Neovim highlights from it. Reloads live when the file changes.
local M = {}

-- Set to true to let the terminal background show through
M.transparent = false

local fallback = {
  background = "#192124", foreground = "#c9d1d9", selection_background = "#3a4a55",
  cursor = "#8FBC8F", cursor_text_color = "#1a2125",
  color0 = "#1a2125", color1 = "#E91E63", color2 = "#8FBC8F", color3 = "#F39C12",
  color4 = "#4ECDC4", color5 = "#9B59B6", color6 = "#4ECDC4", color7 = "#c9d1d9",
  color8 = "#4a5568", color9 = "#c78a7a", color10 = "#a8d8a8", color11 = "#FFB74D",
  color12 = "#66D9EF", color13 = "#b07cc6", color14 = "#66D9EF", color15 = "#ffffff",
}

local function conf_dir()
  local base = vim.env.XDG_CONFIG_HOME
  if not base or base == "" then base = vim.env.HOME .. "/.config" end
  return base .. "/kitty"
end

local function read_palette()
  local p = vim.deepcopy(fallback)
  local f = io.open(conf_dir() .. "/theme.conf", "r")
  if not f then return p end
  for line in f:lines() do
    local key, hex = line:match("^%s*([%w_]+)%s+(#%x%x%x%x%x%x)")
    if key then p[key] = hex end
  end
  f:close()
  return p
end

-- mix color a over color b, alpha 0..1 (used for subtle diff backgrounds)
local function blend(a, b, alpha)
  local function rgb(h) return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) end
  local ar, ag, ab = rgb(a)
  local br, bg, bb = rgb(b)
  local function m(x, y) return math.floor(x * alpha + y * (1 - alpha) + 0.5) end
  return string.format("#%02x%02x%02x", m(ar, br), m(ag, bg), m(ab, bb))
end

function M.apply(from_watcher)
  local p = read_palette()
  local bg = p.background
  local surface, sel, muted = p.color0, p.selection_background, p.color8
  local fg, accent = p.foreground, p.cursor
  local red, green, yellow, blue, magenta, cyan = p.color1, p.color2, p.color3, p.color4, p.color5, p.color6
  local nbg = M.transparent and "NONE" or bg

  vim.cmd("highlight clear")
  if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
  vim.o.termguicolors = true
  vim.o.background = "dark"
  vim.g.colors_name = "quickshell_theme"

  local hl = function(name, opts) vim.api.nvim_set_hl(0, name, opts) end

  -- UI
  hl("Normal",       { fg = fg, bg = nbg })
  hl("NormalNC",     { fg = fg, bg = nbg })
  hl("NormalFloat",  { fg = fg, bg = surface })
  hl("FloatBorder",  { fg = accent, bg = surface })
  hl("FloatTitle",   { fg = accent, bg = surface, bold = true })
  hl("Cursor",       { fg = p.cursor_text_color, bg = accent })
  hl("CursorLine",   { bg = surface })
  hl("CursorLineNr", { fg = accent, bold = true })
  hl("LineNr",       { fg = muted })
  hl("SignColumn",   { fg = muted, bg = nbg })
  hl("ColorColumn",  { bg = surface })
  hl("Visual",       { bg = sel })
  hl("Search",       { fg = bg, bg = yellow })
  hl("CurSearch",    { fg = bg, bg = accent })
  hl("IncSearch",    { fg = bg, bg = accent })
  hl("MatchParen",   { fg = accent, bold = true, underline = true })
  hl("Pmenu",        { fg = fg, bg = surface })
  hl("PmenuSel",     { bg = sel, bold = true })
  hl("PmenuSbar",    { bg = surface })
  hl("PmenuThumb",   { bg = muted })
  hl("StatusLine",   { fg = fg, bg = surface })
  hl("StatusLineNC", { fg = muted, bg = surface })
  hl("WinSeparator", { fg = sel })
  hl("TabLine",      { fg = muted, bg = surface })
  hl("TabLineSel",   { fg = bg, bg = accent, bold = true })
  hl("TabLineFill",  { bg = surface })
  hl("Folded",       { fg = muted, bg = surface })
  hl("NonText",      { fg = muted })
  hl("EndOfBuffer",  { fg = nbg == "NONE" and muted or bg })
  hl("Whitespace",   { fg = sel })
  hl("Conceal",      { fg = muted })
  hl("Directory",    { fg = blue })
  hl("Title",        { fg = accent, bold = true })
  hl("ErrorMsg",     { fg = red, bold = true })
  hl("WarningMsg",   { fg = yellow })
  hl("ModeMsg",      { fg = green })
  hl("MoreMsg",      { fg = green })
  hl("Question",     { fg = blue })
  hl("SpecialKey",   { fg = muted })

  -- Syntax
  hl("Comment",    { fg = muted, italic = true })
  hl("Constant",   { fg = yellow })
  hl("String",     { fg = green })
  hl("Character",  { fg = green })
  hl("Number",     { fg = yellow })
  hl("Boolean",    { fg = yellow })
  hl("Identifier", { fg = fg })
  hl("Function",   { fg = blue })
  hl("Statement",  { fg = magenta })
  hl("Keyword",    { fg = magenta })
  hl("Operator",   { fg = cyan })
  hl("PreProc",    { fg = magenta })
  hl("Type",       { fg = cyan })
  hl("Special",    { fg = cyan })
  hl("Delimiter",  { fg = fg })
  hl("Underlined", { fg = blue, underline = true })
  hl("Todo",       { fg = bg, bg = yellow, bold = true })
  hl("Error",      { fg = red })

  -- Diagnostics
  for name, color in pairs({ Error = red, Warn = yellow, Info = blue, Hint = cyan, Ok = green }) do
    hl("Diagnostic" .. name, { fg = color })
    hl("DiagnosticVirtualText" .. name, { fg = color, bg = blend(color, bg, 0.12) })
    hl("DiagnosticUnderline" .. name, { sp = color, undercurl = true })
  end

  -- Diff and git
  hl("DiffAdd",    { bg = blend(green, bg, 0.2) })
  hl("DiffDelete", { bg = blend(red, bg, 0.2) })
  hl("DiffChange", { bg = blend(blue, bg, 0.15) })
  hl("DiffText",   { bg = blend(blue, bg, 0.35) })
  hl("Added",      { fg = green })
  hl("Removed",    { fg = red })
  hl("Changed",    { fg = blue })
  hl("GitSignsAdd",    { fg = green })
  hl("GitSignsChange", { fg = blue })
  hl("GitSignsDelete", { fg = red })

  -- Common plugin groups (most others link to the groups above)
  hl("TelescopeBorder",    { fg = accent, bg = surface })
  hl("TelescopeSelection", { bg = sel })
  hl("WhichKeyNormal",     { link = "NormalFloat" })
  hl("IblIndent", { fg = sel })
  hl("IblScope",  { fg = accent })

  if from_watcher then
    vim.api.nvim_exec_autocmds("ColorScheme", { pattern = "quickshell_theme" })
  end
end

local watching = false
function M.watch()
  if watching then return end
  watching = true
  local ev, timer = vim.uv.new_fs_event(), vim.uv.new_timer()
  if not ev or not timer then return end
  ev:start(conf_dir(), {}, function(err, fname)
    if err or fname ~= "theme.conf" then return end
    timer:stop()
    timer:start(120, 0, vim.schedule_wrap(function()
      if vim.g.colors_name == "quickshell_theme" then M.apply(true) end
    end))
  end)
end

return M
