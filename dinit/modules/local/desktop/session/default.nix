# 会话/合成器/greeter 相关包（umbriel、noctalia、noctalia-greeter）。
{
  modules,
  pkgs,
  ...
}:
let
  # 和 systemd 树同一个 commit（e79cecd，12/09）：nixpkgs 的 v1.0.0 tag
  # 在 games 的 Wayland 呈现上会卡住，两套系统保持一致。
  umbrielSrc = (import ../../../../.tack).umbriel.outPath;

  umbrielPkg = pkgs.callPackage (umbrielSrc + "/nix/package.nix") {
    rev = "e79cecd";
  };

  # noctalia 用 nixpkgs 版本。
  noctaliaPkg = pkgs.noctalia;

  # noctalia-greeter 用 nixpkgs 版本（1.7.2，包含 greetd 会话与 apply-appearance）。
  noctaliaGreeterPkg = pkgs.noctalia-greeter;

  # Intel/桌面输入法（fcitx5 + rime）和 Qt 主题引擎会被
  # 共享的桌面模块使用，所以放在这里。
  fcitx5Rime = pkgs.fcitx5-rime.override {
    rimeDataPkgs = [ pkgs.rime-ice ];
  };

  qtenginePkg = pkgs.qtengine;

  greeterCommand = pkgs.writeShellScript "noctalia-greeter-run" ''
    export NOCTALIA_GREETER_LOG=/tmp/noctalia-greeter.log
    export WLR_NO_HARDWARE_CURSORS=1
    # 启动计时标记（该文件由 dinit 第二阶段脚本预先以 0666 创建，
    # 因此这个非特权会话可以自己写入时间戳）
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/greeter 2>/dev/null || true
    started=$(${pkgs.coreutils}/bin/date +%s)
    ${noctaliaGreeterPkg}/bin/noctalia-greeter-session -- --session umbriel --user aohg
    rc=$?
    now=$(${pkgs.coreutils}/bin/date +%s)
    # 图形 greeter 立刻退出几乎总是 DRM/seat 问题；
    # 回退到文本 greeter，而不是留下一个黑屏 VT。
    if [ "$rc" -ne 0 ] && [ $((now - started)) -lt 5 ]; then
      echo "noctalia-greeter failed after $((now - started))s (rc=$rc); falling back to agreety" >> /tmp/noctalia-greeter.log
      exec ${pkgs.greetd}/bin/agreety --cmd ${umbrielPkg}/bin/start-umbriel
    fi
    exit "$rc"
  '';
  # 面向 dinit 系统的最小 nixos-rebuild 等价物：构建、安装到 /boot、
  # 注册一个 generation、列出历史并回滚。没有 systemd 就无法做
  # 实时切换，所以 `switch` 的含义是“安装并重启”。
in
{
  config = {
    _module.args = {
      inherit umbrielPkg noctaliaPkg noctaliaGreeterPkg greeterCommand fcitx5Rime qtenginePkg;
    };

    environment.systemPackages = [
      umbrielPkg
      noctaliaPkg
      noctaliaGreeterPkg
    ];

    # dinit 用户服务用与系统包相同的版本（.tack 最新），不再落到 nixpkgs 的旧快照。
    dinit.umbriel.package = umbrielPkg;
    dinit.noctalia.package = noctaliaPkg;
  };
}
