# nix-flatpak 官方模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.flatpak;

  timeUnits = {
    usec = 0.000001;
    us = 0.000001;
    msec = 0.001;
    ms = 0.001;
    s = 1;
    sec = 1;
    second = 1;
    seconds = 1;
    m = 60;
    min = 60;
    minute = 60;
    minutes = 60;
    h = 3600;
    hr = 3600;
    hour = 3600;
    hours = 3600;
    d = 86400;
    day = 86400;
    days = 86400;
    w = 604800;
    week = 604800;
    weeks = 604800;
    M = 2629800;
    month = 2629800;
    months = 2629800;
    y = 31557600;
    year = 31557600;
    years = 31557600;
  };

  parseTimeSpan = value:
    let
      parts = lib.filter (part: part != "") (
        lib.splitString " " (builtins.replaceStrings [ "\t" ] [ " " ] value)
      );
      parsePart = part:
        let
          unitMatch = builtins.match "([0-9]+(\\.[0-9]+)?)([A-Za-z]+)" part;
          bareMatch = builtins.match "([0-9]+(\\.[0-9]+)?)" part;
        in
        if unitMatch != null then
          builtins.fromJSON (builtins.elemAt unitMatch 0)
          * (timeUnits.${builtins.elemAt unitMatch 2} or (throw "Unsupported time unit: ${builtins.elemAt unitMatch 2}"))
        else if bareMatch != null then
          builtins.fromJSON (builtins.elemAt bareMatch 0)
        else
          throw "Invalid systemd time span: ${value}";
    in
    lib.foldl' (sum: part: sum + parsePart part) 0 parts;

  serviceScript = import ./flatpak/script/flatpak-managed-install.nix {
    inherit cfg;
    inherit pkgs lib;
    installation = "system";
    executionContext = "service-start";
  };

  backoffScript = pkgs.writeShellScript "flatpak-managed-install-backoff" ''
    set -u
    delay=${toString (parseTimeSpan cfg.restartOnFailure.restartDelay)}
    max=${toString (parseTimeSpan cfg.restartOnFailure.exponentialBackoff.maxDelay)}
    steps=${toString cfg.restartOnFailure.exponentialBackoff.steps}

    ratio=$(${pkgs.gawk}/bin/awk -v d="$delay" -v m="$max" -v s="$steps" \
      'BEGIN { if (s > 0 && d > 0 && m > d) printf "%.12g", exp(log(m / d) / s); else print 1 }')

    while true; do
      if ${serviceScript}; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep "$delay" || exit 1
      delay=$(${pkgs.gawk}/bin/awk -v d="$delay" -v r="$ratio" -v m="$max" \
        'BEGIN { x = d * r; if (x > m) x = m; printf "%.12g", x }')
    done
  '';

  serviceDeps = {
    depends-on = [
      "local-fs"
      "dbusd"
      "polkitd"
    ];
    waits-for =
      lib.optionals config.networking.networkmanager.enable [ "NetworkManager" ]
      ++ lib.optionals (config.services ? mihomo && config.services.mihomo.enable) [ "mihomo" ];
    "log-type" = "buffer";
  };
in
{
  imports = [ ./flatpak-dinit.nix ];

  options.services.flatpak = import ./flatpak/options.nix {
    inherit config lib pkgs;
  };

  config = lib.mkIf cfg.enable {
    dinit.services.flatpak-managed-install = serviceDeps
    // (
      if cfg.restartOnFailure.enable && cfg.restartOnFailure.exponentialBackoff.enable then
        {
          type = "process";
          command = backoffScript;
          restart = false;
        }
      else
        {
          type = "scripted";
          command = serviceScript;
          restart = if cfg.restartOnFailure.enable then "on-failure" else false;
          "restart-delay" =
            if cfg.restartOnFailure.enable then parseTimeSpan cfg.restartOnFailure.restartDelay else 1;
        }
    );

  };
}
