# nix-ld：让未打包的预编译二进制能运行（原配置的 programs.nix-ld.enable）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.nix-ld ];

  # / 每次启动重建，加载器链接也每次启动重建。
  dinit.tasks.nix-ld = {
    command = pkgs.writeShellScript "nix-ld-link" ''
      ${pkgs.coreutils}/bin/mkdir -p /lib64
      ${pkgs.coreutils}/bin/ln -sfn ${pkgs.nix-ld}/libexec/nix-ld /lib64/ld-linux-x86-64.so.2
    '';
    depends-on = [ "local-fs" ];
    "log-type" = "buffer";
  };
}
