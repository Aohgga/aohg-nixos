# 自定义原因：Nixpkgs 官方内核没有 TB321FU/SM8650 的 Y700 补丁、DTS 和
# 配置；这里基于 Linux 7.3.9 应用 Armada/GUF296 补丁，生成该设备的内核。
{ pkgs }:
let
  inherit (pkgs) lib;

  parseConfigLine =
    line:
    let
      parts = lib.splitString "=" line;
    in
    if builtins.length parts != 2 then
      null
    else
      {
        name = lib.removePrefix "CONFIG_" (builtins.elemAt parts 0);
        value = builtins.elemAt parts 1;
      };

  configEntries = builtins.filter (x: x != null) (
    map parseConfigLine (lib.splitString "\n" (builtins.readFile ./config.fragment))
  );

  mkConfigValue =
    value:
    if value == "y" then
      { tristate = "y"; }
    else if value == "m" then
      { tristate = "m"; }
    else if value == "n" then
      { tristate = "n"; }
    else
      { freeform = value; };

  structuredExtraConfig = lib.listToAttrs (
    map (e: {
      inherit (e) name;
      value = mkConfigValue e.value;
    }) configEntries
  );

  patchNames = builtins.filter (x: x != "") (lib.splitString "\n" (builtins.readFile ./series-7.3.9));

  # The patch set is the TB321FU subset of armada-tb321fu's 7.2.6 series,
  # rebased onto Linux 7.3.9 and grouped by subsystem; the old per-patch
  # armada 7.2.6 series is kept in ./patches for reference.
  kernelPatches = map (name: {
    inherit name;
    patch = ./patches-7.3.9 + "/${name}";
  }) patchNames;

  baseKernel = pkgs.linuxKernel.manualConfig {
    pname = "linux-tb321fu";
    version = "7.3.9";
    modDirVersion = "7.3.9";
    src = pkgs.fetchurl {
      url = "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.9.tar.xz";
      hash = "sha256-C042r/po3P6F/uRXXhdgBg+/XUexeU1j+VCcGl3MNK4=";
    };
    inherit kernelPatches;
    # The config is generated the same way as armada's kernel, on 7.3.9:
    #   make defconfig
    #   scripts/kconfig/merge_config.sh .config config.overrides
    # A pre-generated config is used because nixpkgs' interactive
    # generate-config.pl resolves some tristate dependencies differently
    # from merge_config.sh.
    configfile = ./config;
    features = {
      efiBootStub = true;
      netfilterRPFilter = true;
      ia32Emulation = false;
    };
    buildDTBs = true;
  };
in
baseKernel.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    install -m 644 ${./dts/sm8650-lenovo-tb321fu.dts} arch/arm64/boot/dts/qcom/sm8650-lenovo-tb321fu.dts
    install -m 644 ${./dts/sm8650-lenovo-tb321fu-csot.dts} arch/arm64/boot/dts/qcom/sm8650-lenovo-tb321fu-csot.dts
    cat >> arch/arm64/boot/dts/qcom/Makefile <<'EOF'
    dtb-$(CONFIG_ARCH_QCOM) += sm8650-lenovo-tb321fu.dtb
    dtb-$(CONFIG_ARCH_QCOM) += sm8650-lenovo-tb321fu-csot.dtb
    EOF
  '';
})
