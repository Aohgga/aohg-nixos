# 会话/合成器/greeter 相关包（umbriel、noctalia、noctalia-greeter）。
{
  modules,
  pkgs,
  ...
}:
let
  # 用 .tack pin 的最新 umbriel（noctalia-dev/umbriel 2b933e2a，dinit
  # triggered 架构），与配置片段（appearance/keybinds/...）保持同一版本。
  umbrielSrc = (import ../../../../.tack).umbriel.outPath;

  umbrielPkg = (pkgs.callPackage (umbrielSrc + "/nix/package.nix") {
    rev = "2b933e2a0261058b45bd7f18da73ed180122065c";
  }).overrideAttrs (old: {
    # 新 start-umbriel 在登录会话里启动合成器；把它的 stdout/stderr 记到
    # 持久化文件，合成器启动失败时不用靠 VT 上的滚动文字猜原因。
    postFixup = (old.postFixup or "") + ''
      # 旧架构的 start-umbriel（dinit process 服务）；二进制仍是新版
      # umbriel 包里的 $out/bin/umbriel。
      install -m 0755 ${../../../../patches/umbriel-start-old.sh} $out/bin/start-umbriel.real
      substituteInPlace $out/bin/start-umbriel.real --replace-fail '@UMBRIEL@' "$out/bin/umbriel"
      cat > $out/bin/start-umbriel <<'WRAP'
      #!/bin/sh
      # 登录时 home 可能还没挂好，或者会话启动器不是 aohg（例如 greeter）；
      # 先试 home，失败退到 /tmp，日志再失败也绝不能挡住登录。
      log="''${XDG_STATE_HOME:-$HOME/.local/state}/umbriel-session.log"
      umask 022
      if ! ( : >>"$log" ) 2>/dev/null; then
        log="/tmp/umbriel-session.$(id -u 2>/dev/null || echo 0).log"
        ( : >>"$log" ) 2>/dev/null || log="/dev/null"
      fi
      exec >>"$log" 2>&1
      printf '=== %s start-umbriel uid=%s home=%s args=%s ===\n' \
        "$(date -Is 2>/dev/null)" "$(id -u 2>/dev/null)" "''${HOME:-}" "$*"
      exec "@out@/bin/start-umbriel.real" "$@"
      WRAP
      substituteInPlace $out/bin/start-umbriel --replace-fail '@out@' "$out"
      chmod +x $out/bin/start-umbriel
    '';
  });
  # noctalia 和 noctalia-greeter 由各自锁定版本的源码构建（见
  # lon.lock），而不引用另一个系统上的 store 路径。

  noctaliaSrc = (import ../../../../.tack).noctalia.outPath;

  noctaliaPkg = pkgs.callPackage (noctaliaSrc + "/nix/package.nix") {
    rev = "16e4fbe501dfc93813905a981a6b9e8724870577";
  };

  noctaliaGreeterSrc = (import ../../../../.tack)."noctalia-greeter".outPath;

  noctaliaGreeterPkg = pkgs.callPackage (noctaliaGreeterSrc + "/nix/package.nix") { };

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
      inherit umbrielSrc umbrielPkg noctaliaSrc noctaliaPkg noctaliaGreeterSrc noctaliaGreeterPkg greeterCommand fcitx5Rime qtenginePkg;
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
