# 共享：system/nix.nix —— Nix daemon 的 settings（native 服务在框架模块里）。
{
  config,
  pkgs,
  ...
}:
{
  nix = {
    checkConfig = false;

    registry.nixpkgs.to = {
      type = "path";
      path = pkgs.path;
    };

    settings = {
      # <nixpkgs> 指向系统使用的 nixpkgs（NixOS 下由 channel/registry 提供；
      # 这里显式设置，保证 nix-shell -p / nix-build NIX_PATH 可用）。
      nix-path = "nixpkgs=${pkgs.path}";
      # 输入由 npins 管理，不需要 flakes；nrs 仍使用 nix-command。
      experimental-features = [
        "nix-command"
      ];
      trusted-users = [
        "root"
        config.aohg.user.name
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
    # 注意：主用户是 trusted-user，nix 客户端读 nix.conf 时也会解析
    # !include，所以主用户能读到这个 token；token 一旦泄露（例如
    # `nix config show` 的输出）必须去 GitHub 轮换并重新加密
    # secrets/github-token.age。
    extraOptions = ''
      !include /run/agenix/github-token
    '';
  };

  # CURL_CA_BUNDLE 由框架 nix-daemon 模块生成到 /etc/nix/daemon.env。
  aohg.persistence.system.directories = [
    "/var/lib/nixos"
  ];
}
