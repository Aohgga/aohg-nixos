{
  aohgPkgs,
  pkgs,
  ...
}:
{
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "dsh-tui" ''
      exec ${aohgPkgs.dsh-tui}/bin/dsh --profile nix-tui "$@"
    '')
  ];

  aohg.persistence.home.directories = [
    ".dsh-tui"
  ];
}
