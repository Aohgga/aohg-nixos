local M = {}

local page = "letters"
local shift = false
local caps = false
local ctrl = false
local alt = false
local super = false
local currentCtx = nil

local GAP = 5
local ROOT_GAP = 4
local KEY_HEIGHT = 48

local function ydotool(args)
  noctalia.runAsync("YDOTOOL_SOCKET=/run/ydotoold/socket ydotool " .. args)
end

local function colorWithAlpha(hex, alpha)
  if hex == nil or #hex ~= 7 then
    return hex or "surface_container"
  end
  return string.format("%s%02X", hex, math.floor(alpha * 255 + 0.5))
end

local function panelAlpha()
  local mode = noctalia.getSetting("shell.panel.transparency_mode") or "solid"
  return mode == "glass" and 0.55 or (mode == "soft" and 0.80 or 1.0)
end

local function panelFill()
  return colorWithAlpha(noctalia.getColor("surface"), panelAlpha())
end

local function panelBorder(alpha)
  local color = noctalia.getSetting("shell.panel.border_color") or "outline_variant"
  if color:sub(1, 1) ~= "#" then
    color = noctalia.getColor(color) or noctalia.getColor("outline_variant") or "#000000"
  end
  if #color >= 7 then
    color = color:sub(1, 7)
  end
  if #color == 7 then
    return colorWithAlpha(color, alpha)
  end
  return color
end

local function revealOpacity(progress)
  if progress <= 0.15 then
    return 0
  end
  return math.max(0, math.min(1, (progress - 0.15) / 0.85))
end

local function draw()
  if currentCtx ~= nil then
    M.render(currentCtx)
  end
end

local function alpha(label, code)
  return { label = label, shiftLabel = string.upper(label), code = code, alpha = true }
end

local function digit(label, shiftLabel, code, grow)
  return { label = label, shiftLabel = shiftLabel, code = code, useShift = true, grow = grow }
end

local function fixed(label, code, shifted)
  return { label = label, code = code, shift = shifted }
end

local function special(label, code, grow)
  return { label = label, code = code, grow = grow }
end

local function navKey(label, code)
  return { label = label, code = code, nav = true }
end

local function navGlyph(glyph, code)
  return { label = "", glyph = glyph, code = code, nav = true }
end

local function navImage(path, code)
  return { label = "", image = path, code = code, nav = true }
end

local function imageGlyph(path)
  return ui.image({ path = path, width = 18, height = 14 })
end

local function action(label, act, extra)
  local k = { label = label, action = act }
  for name, value in pairs(extra or {}) do
    k[name] = value
  end
  return k
end

local functionRow = {
  special("Esc", 1),
  special("F1", 59), special("F2", 60), special("F3", 61), special("F4", 62),
  special("F5", 63), special("F6", 64), special("F7", 65), special("F8", 66),
  special("F9", 67), special("F10", 68), special("F11", 87), special("F12", 88),
  navImage("icons/camera.png", 99), navKey("Del", 111), { control = "controls" },
}

local letterRows = {
  {
    digit("`", "~", 41),
    digit("1", "!", 2), digit("2", "@", 3), digit("3", "#", 4), digit("4", "$", 5),
    digit("5", "%", 6), digit("6", "^", 7), digit("7", "&", 8), digit("8", "*", 9),
    digit("9", "(", 10), digit("0", ")", 11),
    digit("-", "_", 12), digit("=", "+", 13),
    special("⌫", 14, 2), navKey("PgUp", 104),
  },
  {
    special("Tab", 15, 1.5),
    alpha("q", 16), alpha("w", 17), alpha("e", 18), alpha("r", 19), alpha("t", 20),
    alpha("y", 21), alpha("u", 22), alpha("i", 23), alpha("o", 24), alpha("p", 25),
    digit("[", "{", 26), digit("]", "}", 27), digit("\\", "|", 43, 1.5),
    navKey("PgDn", 109),
  },
  {
    action("Caps", "caps", { grow = 1.75 }),
    alpha("a", 30), alpha("s", 31), alpha("d", 32), alpha("f", 33), alpha("g", 34),
    alpha("h", 35), alpha("j", 36), alpha("k", 37), alpha("l", 38),
    digit(";", ":", 39), digit("'", "\"", 40),
    special("Enter", 28, 2.25), navKey("Home", 102),
  },
  {
    action("Shift", "shift", { grow = 2.25 }),
    alpha("z", 44), alpha("x", 45), alpha("c", 46), alpha("v", 47), alpha("b", 48),
    alpha("n", 49), alpha("m", 50),
    digit(",", "<", 51), digit(".", ">", 52), digit("/", "?", 53),
    action("Shift", "shift", { grow = 1.75 }), navKey("↑", 103), navKey("End", 107),
  },
  {
    action("Ctrl", "ctrl"),
    action("", "super", { image = "icons/command.png" }),
    action("Alt", "alt"),
    special("空格", 57, 7),
    action("Alt", "alt"),
    action("", "hide", { image = "icons/chevron-down.png" }),
    action("Ctrl", "ctrl"),
    navKey("←", 105), navKey("↓", 108), navKey("→", 106),
  },
}

local digitRows = {
  {
    fixed("7", 8, false), fixed("8", 9, false), fixed("9", 10, false), special("⌫", 14),
  },
  {
    fixed("4", 5, false), fixed("5", 6, false), fixed("6", 7, false), navKey("Del", 111),
  },
  {
    fixed("1", 2, false), fixed("2", 3, false), fixed("3", 4, false),
    special("Enter", 28, 2.25),
  },
  {
    fixed("0", 11, false), fixed(".", 52, false), fixed("-", 12, false), fixed("+", 13, true),
  },
  {
    action("ABC", "page", { page = "letters" }),
    action("符号", "page", { page = "symbols" }),
    special("空格", 57, 5),
    action("中/英", "ime"),
    special("←", 105), special("↑", 103), special("↓", 108), special("→", 106),
  },
}

local symbolRows = {
  {
    fixed("!", 2, true), fixed("@", 3, true), fixed("#", 4, true), fixed("$", 5, true),
    fixed("%", 6, true), fixed("^", 7, true), fixed("&", 8, true), fixed("*", 9, true),
    fixed("(", 10, true), fixed(")", 11, true), special("⌫", 14),
  },
  {
    fixed("_", 12, true), fixed("+", 13, true), fixed("{", 26, true), fixed("}", 27, true),
    fixed("|", 43, true), fixed(":", 39, true), fixed("\"", 40, true), fixed("<", 51, true),
    fixed(">", 52, true), fixed("?", 53, true), navKey("Del", 111),
  },
  {
    fixed("~", 41, true), fixed("`", 41, false), fixed("[", 26, false), fixed("]", 27, false),
    fixed("\\", 43, false), fixed(";", 39, false), fixed("'", 40, false), fixed(",", 51, false),
    fixed(".", 52, false), fixed("-", 12, false), fixed("=", 13, false),
  },
  {
    special("Esc", 1), special("Tab", 15, 1.5), special("空格", 57, 5),
    special("Enter", 28, 2.25),
  },
  {
    action("ABC", "page", { page = "letters" }),
    action("123", "page", { page = "digits" }),
    action("中/英", "ime"),
    special("←", 105), special("↑", 103), special("↓", 108), special("→", 106),
  },
}

local function pressKey(k)
  if k.action == "shift" then
    shift = not shift
    draw()
    return
  elseif k.action == "caps" then
    caps = not caps
    draw()
    return
  elseif k.action == "ctrl" then
    ctrl = not ctrl
    draw()
    return
  elseif k.action == "alt" then
    alt = not alt
    draw()
    return
  elseif k.action == "super" then
    super = not super
    draw()
    return
  elseif k.action == "page" then
    page = k.page
    draw()
    return
  elseif k.action == "ime" then
    noctalia.runAsync("fcitx5-remote -t")
    return
  elseif k.action == "noop" then
    return
  elseif k.action == "hide" then
    if currentCtx and currentCtx.onHide then
      currentCtx.onHide()
    end
    return
  end

  local args = {}
  local needShift = false
  if k.alpha then
    needShift = shift ~= caps
  elseif k.useShift then
    needShift = shift
  elseif k.shift then
    needShift = true
  end

  if ctrl then args[#args + 1] = "29:1" end
  if alt then args[#args + 1] = "56:1" end
  if super then args[#args + 1] = "125:1" end
  if needShift then args[#args + 1] = "42:1" end
  args[#args + 1] = tostring(k.code) .. ":1"
  args[#args + 1] = tostring(k.code) .. ":0"
  if needShift then args[#args + 1] = "42:0" end
  if super then args[#args + 1] = "125:0" end
  if alt then args[#args + 1] = "56:0" end
  if ctrl then args[#args + 1] = "29:0" end

  ydotool("key " .. table.concat(args, " "))
  if ctrl or alt or super then
    ctrl = false
    alt = false
    super = false
    draw()
  end
end

local function keyButton(k, width)
  local label = k.label
  if k.shiftLabel then
    if k.alpha then
      label = (shift ~= caps) and k.shiftLabel or k.label
    elseif k.useShift then
      label = shift and k.shiftLabel or k.label
    end
  end
  local selected = false
  if k.action == "shift" then
    selected = shift
  elseif k.action == "caps" then
    selected = caps
  elseif k.action == "ctrl" then
    selected = ctrl
  elseif k.action == "alt" then
    selected = alt
  elseif k.action == "super" then
    selected = super
  elseif k.action == "page" then
    selected = page == k.page
  end
  local iconGlyph = k.glyph or (k.image and imageGlyph(k.image))
  return ui.button({
    text = iconGlyph == nil and label or "\226\128\139",
    glyph = iconGlyph,
    width = width,
    height = KEY_HEIGHT,
    fontSize = iconGlyph and 1 or ((currentCtx and currentCtx.fontSize) or 14),
    controlSize = "sm",
    contentAlign = "center",
    flexGrow = 0,
    variant = (currentCtx == nil or currentCtx.buttonBorders ~= false) and "outline" or "ghost",
    selected = selected,
    onClick = function()
      pressKey(k)
    end,
  })
end

local function iconButton(imagePath, tooltip, selected, onClick, width)
  return ui.button({
    glyph = imageGlyph(imagePath),
    text = "\226\128\139",
    width = width,
    height = KEY_HEIGHT,
    fontSize = 1,
    controlSize = "sm",
    contentAlign = "center",
    variant = (currentCtx == nil or currentCtx.buttonBorders ~= false) and "outline" or "ghost",
    selected = selected,
    tooltip = tooltip,
    onClick = onClick,
  })
end

local function controlsSlot(width)
  return ui.row({ width = width, height = KEY_HEIGHT, align = "center" }, {
    iconButton("icons/layout-bottombar.png", "预留空间", currentCtx.reserve, function() currentCtx.onToggleReserve() end, width),
  })
end

local function addRow(rows, row, flex)
  local children = {}
  if flex then
    local mainUnits = 0
    local navCount = 0
    for _, k in ipairs(row) do
      if k.nav then
        navCount += 1
      else
        mainUnits += k.grow or 1
      end
    end
    local available = currentCtx.contentWidth - navCount * currentCtx.navWidth - (#row - 1) * GAP
    local unit = mainUnits > 0 and available / mainUnits or 0
    for _, k in ipairs(row) do
      local width
      if k.nav then
        width = currentCtx.navWidth
      else
        width = unit * (k.grow or 1)
      end
      children[#children + 1] = keyButton(k, width)
    end
  else
    for _, k in ipairs(row) do
      local grow = k.grow or 1
      local width = grow * currentCtx.navWidth + (grow - 1) * GAP
      if k.control == "controls" then
        children[#children + 1] = controlsSlot(width)
      else
        children[#children + 1] = keyButton(k, width)
      end
    end
  end
  rows[#rows + 1] = ui.row({ gap = GAP, align = "stretch" }, children)
end

function M.setPage(name)
  page = name
  draw()
end

function M.render(ctx)
  currentCtx = ctx
  ctx.buttonBorders = noctalia.getSetting("shell.button_borders") ~= false
  local contentWidth = (ctx.width or 1280) - (ctx.mode == "lock" and 16 or 28)
  ctx.contentWidth = contentWidth
  ctx.navWidth = math.max(48, (contentWidth - 15 * GAP) / 16)

  local rows = {}
  addRow(rows, functionRow, false)
  local source = letterRows
  local flexible = false
  if page == "digits" then
    source = digitRows
    flexible = true
  elseif page == "symbols" then
    source = symbolRows
    flexible = true
  end
  for _, row in ipairs(source) do
    addRow(rows, row, flexible)
  end

  local radiusScale = tonumber(noctalia.getSetting("shell.corner_radius_scale")) or 1
  local root = {
    gap = ROOT_GAP,
    padding = 14,
    radius = 12 * radiusScale,
  }
  if noctalia.getSetting("shell.panel.borders") ~= false then
    root.border = panelBorder(panelAlpha())
    root.borderWidth = tonumber(noctalia.getSetting("shell.panel.border_width")) or 1
  end
  if ctx.mode == "layer" then
    local progress = ctx.anim or 1
    root.fill = panelFill()
    root.opacity = revealOpacity(progress)
    root.translateY = (1 - progress) * (ctx.animHeight or 336)
  else
    root.width = ctx.width or 1280
    root.padding = 8
    root.fill = "surface_container"
  end
  ctx.render(ui.column(root, rows))
end

return M
