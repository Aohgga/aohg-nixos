# 通用 noctalia-greeter 配置：共享配置只写 aohg.greeter，服务与文件渲染由本模块完成。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.greeter;
  noctaliaGreeterPkg = cfg.package;
  greeterCommand = pkgs.writeShellScript "noctalia-greeter-run" ''
    export NOCTALIA_GREETER_LOG=/tmp/noctalia-greeter.log
    export WLR_NO_HARDWARE_CURSORS=1
    # 启动计时标记（该文件由 dinit 第二阶段脚本预先以 0666 创建，
    # 因此这个非特权会话可以自己写入时间戳）
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/greeter 2>/dev/null || true
    started=$(${pkgs.coreutils}/bin/date +%s)
    ${noctaliaGreeterPkg}/bin/noctalia-greeter-session -- --session umbriel --user ${config.aohg.user.name}
    rc=$?
    now=$(${pkgs.coreutils}/bin/date +%s)
    # 图形 greeter 立刻退出几乎总是 DRM/seat 问题；
    # 回退到文本 greeter，而不是留下一个黑屏 VT。
    if [ "$rc" -ne 0 ] && [ $((now - started)) -lt 5 ]; then
      echo "noctalia-greeter failed after $((now - started))s (rc=$rc); falling back to agreety" >> /tmp/noctalia-greeter.log
      exec ${pkgs.greetd}/bin/agreety --cmd ${config.programs.umbriel.package}/bin/start-umbriel
    fi
    exit "$rc"
  '';
  effectiveGreeterCommand = if cfg.command != "" then cfg.command else "${greeterCommand}";
in
{
  options.aohg.greeter = {
    enable = lib.mkEnableOption "noctalia-greeter";
    package = lib.mkPackageOption pkgs "noctalia-greeter" { };
    cursor = {
      theme = lib.mkOption { type = lib.types.str; };
      size = lib.mkOption { type = lib.types.ints.positive; };
      path = lib.mkOption { type = lib.types.package; };
    };
    output = {
      refreshRate = lib.mkOption { type = lib.types.str; };
    };
    gettyTtys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "tty2"
        "tty3"
      ];
      description = "dinit 下保留的文本控制台。";
    };
    command = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "dinit 下 greetd 使用的 greeter 启动命令。";
    };
    dinit-health.enable = lib.mkEnableOption "dinit health check for greeter";
  };

  config =
    lib.mkIf cfg.enable {
      environment.etc."noctalia-greeter/greeter.toml".text = ''
        [cursor]
        theme = "${cfg.cursor.theme}"
        size = ${toString cfg.cursor.size}
        path = "${cfg.cursor.path}"

        [output]
        refresh_rate = "${cfg.output.refreshRate}"

        [session]
        default = "umbriel"

        [user]
        default = "${config.aohg.user.name}"
      '';
      services.greetd.enable = true;
      services.greetd.settings.terminal = {
        vt = 1;
        switch = true;
      };
      services.greetd.settings.default_session = {
        command = effectiveGreeterCommand;
        user = "greeter";
      };
      services.getty.ttys = cfg.gettyTtys;
      environment.systemPackages = [ noctaliaGreeterPkg ];
      dinit.tmpfiles.rules = [ "d /var/lib/noctalia-greeter 0755 greeter greeter" ];
      aohg.persistence.system.directories = [ "/var/lib/noctalia-greeter" ];
      services.dinit-health = lib.mkIf cfg.dinit-health.enable {
        services = [ "greetd" ];
        extraChecks = ''
          if [ -s /tmp/noctalia-greeter.log ]; then
            if grep -q "falling back" /tmp/noctalia-greeter.log; then bad "greeter used agreety fallback"; else ok "noctalia-greeter"; fi
          else
            say "no noctalia-greeter log yet"
          fi
        '';
      };
    };
}
