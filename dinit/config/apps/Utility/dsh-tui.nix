{
  pkgs,
  ...
}:
{
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "dsh-tui" ''
      exec ${pkgs.dsh-tui}/bin/dsh --profile nix-tui "$@"
    '')
  ];

  aohg.persistence.home.directories = [
    ".dsh-tui"
  ];
}
