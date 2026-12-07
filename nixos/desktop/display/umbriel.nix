# Legion 主机：desktop/umbriel.nix
{
  noctaliaPkg,
  umbrielPkg,
  ...
}:
{
  dinit.umbriel = {
    enable = true;
    package = umbrielPkg;
  };

  dinit.noctalia = {
    enable = true;
    package = noctaliaPkg;
  };
}
