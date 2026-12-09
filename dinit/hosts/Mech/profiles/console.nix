# Mech 的仅控制台首次启动变体（与 Legion 的那个相同）。
{ ... }:
{
  imports = [ ../default.nix ];

  # 为首次仅控制台启动剥离图形栈
  dinit.services.greetd.enable = false;
  dinit.services.plymouth = {
    enable = false;
  };
  dinit.initrd.plymouth = false;
}
