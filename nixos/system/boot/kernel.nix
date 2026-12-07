# Linux 内核：始终跟踪最新的上游版本（而不是 LTS 分支）。
{ pkgs, ... }:
{
  boot.kernelPackages = pkgs.linuxPackages_latest;
}
