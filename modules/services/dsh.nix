# dsh：dinit 用框架 dsh-web 与本地包。
{ ... }:
{
  imports = [
    ./dsh/dinit.nix
    ./dsh/dinit-service.nix
  ];
}
