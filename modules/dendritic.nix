{ inputs, ... }:
{
  # Den 的 dendritic 集成依赖 flake-file 的 dendritic 模块（两者成对 import）。
  imports = [
    (inputs.flake-file.flakeModules.dendritic or { })
    (inputs.den.flakeModules.dendritic or { })
  ];

  # 按 flake-file 的用法：这个模块声明自己用的 input，write-flake 收集生成 flake.nix。
  flake-file.inputs.den.url = "github:denful/den";
}
