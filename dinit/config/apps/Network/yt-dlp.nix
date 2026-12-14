{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.yt-dlp
  ];
}
