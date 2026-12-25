{ lib, stdenvNoCC, fetchFromGitHub }:

stdenvNoCC.mkDerivation {
  pname = "tb321fu-haptics";
  version = "20260627.2";

  src = fetchFromGitHub {
    owner = "GUF296";
    repo = "tb321fu-haptics-debs";
    rev = "f25d3a29d83a3c8a2f63bcc56306818e5973f994";
    hash = "sha256-ekRDAK5+gjFV3YN48itfy+m3zJcyteUeGTO0X3VtdQE=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 haptics/rootfs-reference/usr/lib/firmware/haptic_click.bin \
      $out/lib/firmware/haptic_click.bin
    install -Dm644 haptics/rootfs-reference/usr/lib/firmware/haptic_ram.bin \
      $out/lib/firmware/haptic_ram.bin
    install -Dm755 haptics/rootfs-reference/usr/local/sbin/y700-aw86937-bind \
      $out/libexec/tb321fu-haptics/bind-aw86937

    substituteInPlace $out/libexec/tb321fu-haptics/bind-aw86937 \
      --replace-fail 'if modprobe aw86937_y700 2>/dev/null; then' 'if modprobe aw86937-y700 2>/dev/null || modprobe aw86937_y700 2>/dev/null; then'

    install -Dm644 ${./90-tb321fu-haptics.rules} \
      $out/lib/udev/rules.d/90-tb321fu-haptics.rules

    runHook postInstall
  '';

  meta = {
    description = "AW86937 haptics userspace for Lenovo Legion Y700 TB321FU";
    homepage = "https://github.com/GUF296/tb321fu-haptics-debs";
    platforms = lib.platforms.linux;
  };
}
