local shown = false
local reserve = true

local function statePath()
  local base = noctalia.getenv("XDG_STATE_HOME")
  if base == nil or base == "" then
    base = (noctalia.getenv("HOME") or "/home/aohg") .. "/.local/state"
  end
  return base .. "/noctalia/tb321fu-keypad-reserve"
end

local function loadReserve()
  local raw = noctalia.readFile(statePath())
  if raw == "1" then
    return true
  end
  if raw == "0" then
    return false
  end
  return noctalia.getConfig("reserve_space") ~= false
end

local function saveReserve()
  local path = statePath()
  noctalia.mkdirAll(path:match("^(.*)/[^/]+$") or ".")
  noctalia.writeFile(path, reserve and "1" or "0")
end

local function applyReserve()
  noctalia.state.set("keyboardReserve", reserve)
  noctalia.layer.configure("keyboard_layer", {
    exclusiveZone = reserve and 336 or 0,
    margins = { left = 8, right = 8, bottom = 8 },
  })
end

local function show()
  if shown then
    return
  end
  applyReserve()
  noctalia.layer.show("keyboard_layer")
  shown = true
end

local function hide()
  if not shown then
    return
  end
  noctalia.state.set("layerCloseRequest", os.clock())
  shown = false
end

local function toggleReserve()
  reserve = not reserve
  saveReserve()
  applyReserve()
end

reserve = loadReserve()
applyReserve()

function onIpc(event, _payload)
  if event == "show" then
    show()
  elseif event == "hide" then
    hide()
  elseif event == "show-layer" then
    show()
  elseif event == "hide-layer" then
    hide()
  elseif event == "toggle" then
    if shown then hide() else show() end
  elseif event == "reserve-toggle" then
    toggleReserve()
  end
end
