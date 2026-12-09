-- Minimal terminal palette for Neovim, sourced from the shared minimal-palette
-- contract. Used by Material 3 (when its terminal colorscheme is "matugen")
-- and always by Neo Brutalism. Mirrors claude-nvim's highlight group set so
-- switching between the two feels consistent; only the palette differs.
local M = {}

local minimal_palette_bin = vim.fn.expand("~/.local/bin/minimal-palette")

local ROLES = {
  "bg",
  "surface",
  "raised",
  "selection",
  "rule",
  "rule_strong",
  "text",
  "muted",
  "faint",
  "accent",
  "on_accent",
  "error",
  "warning",
  "success",
}

-- Static palette for first boot or when minimal-palette cannot be read.
-- Keep these in sync with ~/Projects/minimal-gtk/src/palette-{dark,light}.css.
local FALLBACK = {
  dark = {
    bg = "#0a0a0a",
    surface = "#141414",
    raised = "#1c1c1c",
    selection = "#292929",
    rule = "#313131",
    rule_strong = "#484848",
    text = "#e6e5e0",
    muted = "#a6a5a0",
    faint = "#6b6a66",
    accent = "#fab283",
    on_accent = "#0a0a0a",
    error = "#e06c75",
    warning = "#f5a742",
    success = "#7fd88f",
  },
  light = {
    bg = "#fbfaf7",
    surface = "#f4f3ef",
    raised = "#ffffff",
    selection = "#e2e0da",
    rule = "#d4d2cc",
    rule_strong = "#b5b3ad",
    text = "#242422",
    muted = "#5e5d59",
    faint = "#8f8e89",
    accent = "#b8561a",
    on_accent = "#ffffff",
    error = "#d1383d",
    warning = "#b86e00",
    success = "#2e8a49",
  },
}

local function palette_bin()
  local override = vim.env.MINIMAL_PALETTE_BIN
  if override and override ~= "" then
    return override
  end
  return minimal_palette_bin
end

local function valid_hex(value)
  return type(value) == "string" and value:match("^#%x%x%x%x%x%x$") ~= nil
end

-- Contract: minimal-palette <dark|light> --json prints one JSON object whose
-- 14 string values are #RRGGBB. Any failure falls back to the static palette.
local function read_roles(mode)
  local ok, output = pcall(vim.fn.system, { palette_bin(), mode, "--json" })
  if not ok or vim.v.shell_error ~= 0 then
    return FALLBACK[mode]
  end

  local decode_ok, data = pcall(vim.json.decode, output)
  if not decode_ok or type(data) ~= "table" or vim.islist(data) then
    return FALLBACK[mode]
  end

  for _, key in ipairs(ROLES) do
    if not valid_hex(data[key]) then
      return FALLBACK[mode]
    end
  end

  return data
end

-- Minimal-palette role -> internal palette name. Aliases keep the highlight
-- group set unchanged while the shared contract supplies the colors.
local function build_colors(mode)
  local r = read_roles(mode)
  return {
    bg = r.bg,
    bgDim = r.surface,
    bgContainer = r.surface,
    bgContainerHigh = r.raised,
    bgContainerHighest = r.selection,

    fg = r.text,
    fgMuted = r.muted,

    outline = r.rule_strong,
    outlineVariant = r.rule,

    primary = r.accent,
    primaryBright = r.accent,

    secondary = r.muted,
    secondaryBright = r.muted,

    tertiary = r.success,
    tertiaryBright = r.success,

    red = r.error,
    warning = r.warning,
    faint = r.faint,
    onAccent = r.on_accent,
  }
end

local function build_highlights(c)
  return {
    Normal       = { fg = c.fg,     bg = c.bg },
    CursorLine   = { bg = c.bgContainerHigh },
    CursorLineNr = { fg = c.primary, bold = true },
    Visual       = { bg = c.bgContainerHighest },
    Search       = { bg = c.bgContainerHighest, fg = c.fg },
    IncSearch    = { bg = c.primary, fg = c.onAccent },
    LineNr       = { fg = c.outline },
    SignColumn   = { bg = c.bg },
    VertSplit    = { fg = c.outlineVariant },
    WinSeparator = { fg = c.outlineVariant },
    StatusLine   = { fg = c.fg,     bg = c.bgContainerHigh, bold = true },
    StatusLineNC = { fg = c.fgMuted, bg = c.bgContainer },
    TermCursor   = { bg = c.fg,     fg = c.bg },
    Title        = { fg = c.tertiary, bold = true },
    WarningMsg   = { fg = c.warning },
    ErrorMsg     = { fg = c.red },

    Statement    = { fg = c.primary },
    Conditional  = { fg = c.primary },
    Repeat       = { fg = c.primary },
    Label        = { fg = c.primary },
    Operator     = { fg = c.fg },
    Keyword      = { fg = c.primary },
    Exception    = { fg = c.primary },
    PreProc      = { fg = c.secondary },
    Include      = { fg = c.secondary },
    Define       = { fg = c.secondary },
    Macro        = { fg = c.secondary },
    PreCondit    = { fg = c.secondary },
    Constant     = { fg = c.primaryBright },
    String       = { fg = c.tertiary },
    Character    = { fg = c.tertiary },
    Number       = { fg = c.primaryBright },
    Boolean      = { fg = c.primaryBright },
    Float        = { fg = c.primaryBright },
    Identifier   = { fg = c.fg },
    Function     = { fg = c.secondary },
    Underlined   = { fg = c.secondary, underline = true },
    Todo         = { bg = c.primary, fg = c.onAccent, bold = true },
    Comment      = { fg = c.faint, italic = true },
    Type         = { fg = c.secondaryBright },
    StorageClass = { fg = c.secondaryBright },
    Structure    = { fg = c.secondaryBright },
    Typedef      = { fg = c.secondaryBright },
    Special      = { fg = c.primary },
    SpecialChar  = { fg = c.primary },
    Tag          = { fg = c.primary },
    Delimiter    = { fg = c.fgMuted },
    jsonNoise    = { link = "Delimiter" },
    jsonKeywordMatch = { link = "Delimiter" }, -- The key is highlighted separately; this colors the colon.
    SpecialComment = { fg = c.outlineVariant, italic = true },
    Debug        = { fg = c.primary },

    DiagnosticError = { fg = c.red },
    DiagnosticWarn  = { fg = c.warning },
    DiagnosticInfo  = { fg = c.secondary },
    DiagnosticHint  = { fg = c.faint },
    DiagnosticOk    = { fg = c.tertiary },

    ["@variable"]              = { fg = c.fg },
    ["@variable.builtin"]      = { fg = c.primary },
    ["@parameter"]             = { fg = c.fg },
    ["@function"]              = { fg = c.secondary },
    ["@function.builtin"]      = { fg = c.primary },
    ["@function.call"]         = { fg = c.secondary },
    ["@method"]                = { fg = c.secondary },
    ["@method.call"]           = { fg = c.secondary },
    ["@constructor"]           = { fg = c.secondaryBright },
    ["@constant"]              = { fg = c.primaryBright },
    ["@constant.builtin"]      = { fg = c.primaryBright },
    ["@constant.macro"]        = { fg = c.primaryBright },
    ["@module"]                = { fg = c.fg },
    ["@label"]                 = { fg = c.primary },
    ["@attribute"]             = { fg = c.secondaryBright },
    ["@property"]              = { fg = c.fg },
    ["@punctuation.delimiter"] = { link = "Delimiter" },
    ["@punctuation.bracket"]   = { link = "Delimiter" },
    ["@punctuation.special"]   = { fg = c.primary },
    ["@string"]                = { fg = c.tertiary },
    ["@string.regexp"]         = { fg = c.tertiary },
    ["@string.escape"]         = { fg = c.tertiary },
    ["@character"]             = { fg = c.tertiary },
    ["@boolean"]               = { fg = c.primaryBright },
    ["@number"]                = { fg = c.primaryBright },
    ["@float"]                 = { fg = c.primaryBright },
    ["@type"]                  = { fg = c.secondaryBright },
    ["@type.builtin"]          = { fg = c.secondaryBright },
    ["@variable.member"]       = { fg = c.fg },
    ["@variable.parameter"]    = { fg = c.fg },
    ["@conditional"]           = { fg = c.primary },
    ["@repeat"]                = { fg = c.primary },
    ["@operator"]              = { fg = c.fg },
    ["@keyword"]               = { fg = c.primary },
    ["@keyword.function"]      = { fg = c.primary },
    ["@keyword.operator"]      = { fg = c.primary },
    ["@keyword.return"]        = { fg = c.primary },
    ["@punctuation"]           = { link = "Delimiter" },
    ["@comment"]               = { fg = c.faint, italic = true },
    ["@comment.todo"]          = { bg = c.primary, fg = c.onAccent, bold = true },
    ["@comment.error"]         = { fg = c.red },
    ["@comment.warning"]       = { fg = c.warning },
    ["@comment.hint"]          = { fg = c.secondary },
    ["@comment.info"]          = { fg = c.secondary },

    DiffAdd    = { fg = c.tertiary, bg = c.bg },
    DiffChange = { fg = c.warning,  bg = c.bg },
    DiffDelete = { fg = c.red,      bg = c.bg },
    DiffText   = { fg = c.primary,  bg = c.bgContainer },
    GitSignsAdd    = { fg = c.tertiary },
    GitSignsChange = { fg = c.warning },
    GitSignsDelete = { fg = c.red },

    Pmenu       = { fg = c.fg, bg = c.bgContainer },
    PmenuSel    = { fg = c.onAccent, bg = c.primary },
    PmenuSbar   = { bg = c.bgContainerHigh },
    PmenuThumb  = { fg = c.fgMuted, bg = c.fgMuted },
    NormalFloat = { fg = c.fg, bg = c.bgContainer },
    FloatBorder = { fg = c.outlineVariant, bg = c.bgContainer },

    TelescopeNormal = { fg = c.fg, bg = c.bgContainer },
    TelescopeBorder = { fg = c.outlineVariant, bg = c.bgContainer },
    NvimTreeNormal  = { fg = c.fgMuted, bg = c.bgDim },
    NeoTreeNormal   = { fg = c.fgMuted, bg = c.bgDim },
  }
end

--- @param mode "dark"|"light"
function M.load(mode)
  mode = mode == "light" and "light" or "dark"
  if vim.g.colors_name then
    vim.cmd.hi("clear")
  end
  vim.o.termguicolors = true
  vim.o.background = mode
  vim.g.colors_name = mode == "light" and "matugen-light" or "matugen"

  local c = build_colors(mode)
  for group, spec in pairs(build_highlights(c)) do
    vim.api.nvim_set_hl(0, group, spec)
  end
end

return M
