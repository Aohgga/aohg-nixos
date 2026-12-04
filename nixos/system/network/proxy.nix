{ config, ... }:
{
  networking.proxy = {
    default = "http://127.0.0.1:7890";
    noProxy = "127.0.0.1,localhost,::1,192.168.0.0/16";
  };
  age.secrets."mihomo-config" = {
    file = ../../../secrets/mihomo-config.age;
  };
  services.mihomo = {
    enable = true;
    configFile = config.age.secrets."mihomo-config".path;
    tunMode = false;
  };

  aohg.persistence.system.directories = [
    "/var/lib/private/mihomo"
  ];
}
