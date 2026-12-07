# Legion 主机：system/nix.nix
{
  config,
  pkgs,
  ...
}:
{
  services.nix-daemon = {
    enable = true;
    settings = {
      experimental-features = [
        "flakes"
        "nix-command"
      ];
      trusted-users = [
        "root"
        "aohg"
      ];
      auto-optimise-store = true;
      max-jobs = 4;
      connect-timeout = 60;
      download-attempts = 10;
      use-xdg-base-directories = true;
      substituters = [
        "https://cache.nixos.org/"
        "https://noctalia.cachix.org"
        "https://umbriel.cachix.org"
        "https://deepseek-harness-nix.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        "umbriel.cachix.org-1:JfNq/2yg2S6D6z4Z2dVSZrZlDPQTKtexB6GAVLD98nw="
        "deepseek-harness-nix.cachix.org-1:5NrkwLN9veNMhiINtU5ZeV4isXFhFsOwn6Ms7J1M+TA="
      ];
    };
    # 用于 flake 解析的 GitHub PAT：token 在启动时解密到
    # /run/agenix/github-token，因此懒加载引入，而不是直接写死。
    extraOptions = ''
      !include /run/agenix/github-token
    '';
  };

  environment.etc."nix/daemon.env".text = ''
    CURL_CA_BUNDLE=${config.security.pki.caBundle}
  '';

  dinit.services.nix-daemon = {
    type = "process";
    command = "${pkgs.nix}/bin/nix-daemon --daemon";
    "env-file" = "/etc/nix/daemon.env";
    depends-on = [
      "tmpfiles"
      "local-fs"
    ];
    waits-for = [
      "nix-store-perms"
      "agenix"
    ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "file";
    logfile = "/var/log/nix-daemon.log";
  };


  # 运行 NixOS 配置生成的 hjem 激活。它只是 hjem CLI 把清单应用到
  # /home/aohg；由 dinit 启动即可。Legion 的 home 是 tmpfs；XDG 目录
  # 是指向 /data 的链接，与 hosts/Legion/nixos/system/xdg-dirs.nix
  # 完全一致。
}
