# luciole：文件选择器 portal 后端（共享）。
{ luciolePkg, ... }:
{
  environment.systemPackages = [ luciolePkg ];
    aohg.persistence.home.directories = [
      ".config/luciole"
      ".local/state/luciole"
    ];
}
