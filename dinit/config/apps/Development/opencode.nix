{
  aohgPkgs,
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.opencode ];

  aohg.persistence.home.directories = [
    ".config/opencode"
    ".local/share/opencode"
    ".local/state/opencode"
  ];

  aohg.home.files = {
    ".config/opencode/plugins/opencode-i18n-v2".source =
      "${aohgPkgs.opencode-i18n-v2}/lib/node_modules/opencode-i18n-v2";
  };
}
