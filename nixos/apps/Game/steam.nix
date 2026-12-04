{ inputs, pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.millennium.overlays.default ];

  environment.systemPackages = with pkgs; [
    protonplus
  ];
  programs.steam = {
    enable = true;
    gamescopeSession.enable = false;
    # Millennium 通过 LD_PRELOAD 注入，不改 Steam 文件，更新不会被还原
    #package = pkgs.millennium-steam;
    protontricks.enable = true;
  };

  aohg.persistence.home.directories = [
    ".aspnet"
    ".local/share/Steam"
    ".local/share/umu"
    ".steam"
  ];
}
