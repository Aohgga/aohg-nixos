local keyboard = require("./keyboard.luau")

local PANEL_ID = "tb321fu/keypad:keyboard"
local HEIGHT = 336
local animationEnabled = noctalia.getSetting("shell.animation.enabled") ~= false
local animationSpeed = tonumber(noctalia.getSetting("shell.animation.speed")) or 1
local duration = 200 / math.max(0.1, animationSpeed)
local progress = animationEnabled and 0 or 1
local closing = false
local reserve = noctalia.state.get("keyboardReserve")
if reserve == nil then
  reserve = noctalia.getConfig("reserve_space") ~= false
end
local lastCloseRequest = noctalia.state.get("layerCloseRequest")

local LEFT_MARGIN = 8
local RIGHT_MARGIN = 8

local function barInset()
  -- 状态栏自身关闭预留空间时不占用布局，键盘应使用全宽。
  if noctalia.getSetting("bar.default.reserve_space") == false then
    return 0
  end
  local position = noctalia.getSetting("bar.default.position") or "left"
  -- 左右两侧的状态栏都占用水平空间；右侧同样需要为键盘留出宽度。
  if position ~= "left" and position ~= "right" then
    return 0
  end
  local thickness = tonumber(noctalia.getSetting("bar.default.thickness")) or 49
  local margin = tonumber(noctalia.getSetting("bar.default.margin_edge")) or 10
  local opposite = tonumber(noctalia.getSetting("bar.default.margin_opposite_edge")) or 0
  return thickness + margin + opposite
end

local function outputWidth()
  for _, output in ipairs(noctalia.outputs()) do
    if output.focused then
      return output.width
    end
  end
  return 1280
end

local function control(event)
  noctalia.runAsync("noctalia msg plugin tb321fu/keypad:control all " .. event)
end

local function render()
  keyboard.render({
    mode = "layer",
    width = outputWidth() - barInset() - LEFT_MARGIN - RIGHT_MARGIN,
    fontSize = tonumber(noctalia.getConfig("font_size")) or 14,
    reserve = reserve,
    anim = progress,
    animHeight = HEIGHT,
    render = layer.render,
    onToggleReserve = function() control("reserve-toggle") end,
    onHide = function() control("hide") end,
  })
end

function onFrameTick(deltaMs)
  local delta = math.min(tonumber(deltaMs) or 16, 32) / duration
  if closing then
    progress = math.max(0, progress - delta)
    if progress <= 0 then
      noctalia.layer.hide("keyboard_layer")
      return
    end
  else
    progress = math.min(1, progress + delta)
    if progress >= 1 then
      layer.setNeedsFrameTick(false)
    end
  end
  render()
end

noctalia.state.watch("keyboardReserve", function(value)
  if value ~= nil then
    reserve = value
    render()
  end
end)

noctalia.state.watch("layerCloseRequest", function(value)
  if value == nil or value == lastCloseRequest then
    return
  end
  lastCloseRequest = value
  if closing then
    return
  end
  closing = true
  if animationEnabled then
    layer.setNeedsFrameTick(true)
  else
    noctalia.layer.hide("keyboard_layer")
  end
end)

if animationEnabled then
  layer.setNeedsFrameTick(true)
end
render()
