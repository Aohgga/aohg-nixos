# agenix 密文目录（仓库根 secrets/）。
{ lib, ... }:
{
  options.aohg.secretsPath = lib.mkOption {
    type = lib.types.path;
    default = builtins.path {
      path = ../secrets;
      name = "agenix-secrets";
    };
    description = "解密前的 agenix 密文目录。";
  };
}
