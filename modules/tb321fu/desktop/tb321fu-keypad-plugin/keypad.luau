local keyboard = require("./keyboard.luau")

local visible = false
local width = 1280

local function draw()
  if not visible then
    desktopWidget.render(ui.column({
      width = width,
      height = 324,
      padding = 14,
      align = "center",
      justify = "end",
    }, {
      ui.button({
        glyph = "keyboard",
        text = "显示键盘",
        variant = "primary",
        height = 48,
        onClick = function()
          visible = true
          draw()
        end,
      }),
    }))
    return
  end
  keyboard.render({
    mode = "lock",
    width = width,
    fontSize = tonumber(noctalia.getConfig("font_size")) or 14,
    render = desktopWidget.render,
    onHide = function()
      visible = false
      draw()
    end,
  })
end

function update()
  draw()
end

function onConfigChanged()
  draw()
end

draw()
