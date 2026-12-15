let
  nixkits = (import ../../../.tack).nixkits;
in
{
  aohg.home.files = {
    ".dsh/skills/nix-flake-update-check/SKILL.md".source =
      "${nixkits.outPath}/skills/nix-flake-update-check/SKILL.md";
    ".dsh/skills/nix-packaging/SKILL.md".source =
      "${nixkits.outPath}/skills/nix-packaging/SKILL.md";
    ".dsh/skills/recover-nixos-config/SKILL.md".source =
      "${nixkits.outPath}/skills/recover-nixos-config/SKILL.md";
  };

  aohg.persistence.home.directories = [
    ".dsh"
  ];
}
