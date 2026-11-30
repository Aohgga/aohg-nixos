# swayimg 除了 ~/.config/swayimg 还会读 /etc/xdg/swayimg，所以配置放系统级，
# 用户目录里不需要再写一份。
{
  environment.etc."xdg/swayimg/init.lua".text = ''
    swayimg.text.size = 16

    -- 指定单个文件启动时把同目录的其它图片也加入列表，
    -- 否则 viewer 里的 next/prev（PageUp/PageDown、comma/period）没有目标可切
    swayimg.imagelist.adjacent = true

    -- 主题色没渲染出来时的兜底（半透明黑）
    swayimg.viewer.set_window_background(0x99000000)
    swayimg.gallery.window_color = 0x99000000

    -- 载入 noctalia 渲染的主题色，覆盖上面的兜底
    local cache = os.getenv("XDG_CACHE_HOME") or (os.getenv("HOME") .. "/.cache")
    pcall(dofile, cache .. "/noctalia/swayimg/colors.lua")

    swayimg.viewer.on_key("q", function() swayimg.exit() end)
    swayimg.slideshow.on_key("q", function() swayimg.exit() end)
    swayimg.gallery.on_key("q", function() swayimg.exit() end)

    swayimg.viewer.on_key("i", function() swayimg.text.visible = not swayimg.text.visible end)
    swayimg.gallery.on_key("i", function() swayimg.text.visible = not swayimg.text.visible end)

    swayimg.viewer.on_key("period", function() swayimg.viewer.open("next") end)
    swayimg.viewer.on_key("comma", function() swayimg.viewer.open("prev") end)
    swayimg.gallery.on_key("period", function() swayimg.gallery.select("right") end)
    swayimg.gallery.on_key("comma", function() swayimg.gallery.select("left") end)
  '';
}
