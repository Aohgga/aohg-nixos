{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ gcc gnumake tree-sitter ];
}
