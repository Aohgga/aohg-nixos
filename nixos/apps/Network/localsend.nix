{ ... }:
{
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  aohg.persistence.home.directories = [
    ".local/share/org.localsend.localsend_app"
  ];
}
