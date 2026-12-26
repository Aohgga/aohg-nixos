# 固定平板当前在用的本地补丁包产物；Noctalia/Luciole 继续跟随主 unstable。
# 该模块只由 tb321fu 导入，Mech/Legion 不经过这里。
{ lib, ... }:
let
  sources = import ../../npins;

  pinStorePackage =
    prev:
    {
      pname,
      version,
      paths,
    }:
    prev.stdenvNoCC.mkDerivation {
      inherit pname version;
      outputs = [ "out" ] ++ builtins.filter (name: name != "out") (builtins.attrNames paths);
      dontUnpack = true;
      dontBuild = true;
      dontConfigure = true;
      dontFixup = true;
      installPhase = ''
        ${
          prev.lib.concatStringsSep "\n" (
            prev.lib.mapAttrsToList (
              name: path: "ln -s ${path} $" + name
            ) paths
          )
        }
      '';
    };

  pinStoreOverlay = final: prev: {
    tb321fu-umbriel =
      (pinStorePackage prev {
        pname = "umbriel";
        version = "1.1.0";
        paths = {
          out = builtins.storePath "/nix/store/vhkrsc9sdd176zqczqqwh2nan3qhjhg4-umbriel-1.1.0";
        };
      })
      // {
        providedSessions = [ "umbriel" ];
      };
    tb321fu-noctalia-greeter = pinStorePackage prev {
      pname = "noctalia-greeter";
      version = "1.7.3";
      paths = {
        out = builtins.storePath "/nix/store/vi0vs3l2m2zd68ar00ffbxa4iv7x41l7-noctalia-greeter-1.7.3";
      };
    };
    tb321fu-libcamera = pinStorePackage prev {
      pname = "libcamera";
      version = "0.8.0";
      paths = {
        out = builtins.storePath "/nix/store/aka77hyixlf022g5367wchhmrgiacbl0-libcamera-0.8.0";
        dev = builtins.storePath "/nix/store/91x1fiwa9j15nyf81r2hq577f603j21b-libcamera-0.8.0-dev";
      };
    };
    tb321fu-pipewire = pinStorePackage prev {
      pname = "pipewire";
      version = "1.6.12";
      paths = {
        out = builtins.storePath "/nix/store/ja0zyrwvhf4gr5rszydcybvbjmg8sw08-pipewire-1.6.12";
        jack = builtins.storePath "/nix/store/hq7gf714dfm4q0ca9rcfjiyjvkw4xdq6-pipewire-1.6.12-jack";
        dev = builtins.storePath "/nix/store/c6qy2xmxzpdi4g9irkb7ml2gaxbzzvzx-pipewire-1.6.12-dev";
        doc = builtins.storePath "/nix/store/4nrp4kz9p84z3laxpml6yrfisdg4izij-pipewire-1.6.12-doc";
        man = builtins.storePath "/nix/store/cdj7xjqhnasr2lg9siw10kp0qzc191bi-pipewire-1.6.12-man";
        debug = builtins.storePath "/nix/store/ga3q5p0jjmfvrdhwwmyv5sd2hplbh1n1-pipewire-1.6.12-debug";
        installedTests = builtins.storePath "/nix/store/zvk7gxfyscy4ffm32p6vbs2dfdga24sj-pipewire-1.6.12-installedTests";
      };
    };
    tb321fu-wireplumber = pinStorePackage prev {
      pname = "wireplumber";
      version = "0.5.21";
      paths = {
        out = builtins.storePath "/nix/store/4ycz7sna15syfp26lcyjj28ffkxlc70d-wireplumber-0.5.21";
        dev = builtins.storePath "/nix/store/clh71pvm5xcyvkjvw58pm635s1kvzmn9-wireplumber-0.5.21-dev";
        debug = builtins.storePath "/nix/store/lcnb8l399gcd1d61jc3qc9xssiflrp13-wireplumber-0.5.21-debug";
      };
    };
  };

  tabletPkgs = import sources.nixpkgs.outPath {
    system = "aarch64-linux";
    config.allowUnfree = true;
    overlays = [
      (import ../../pkgs)
      pinStoreOverlay
    ];
  };

  # UPower 的 D-Bus 激活文件会和 dinit 管理的 upowerd 抢同一个总线名字。
  # 切换时客户端先通过 D-Bus 拉起实例，dinit 的 upowerd 就会反复退出。
  # 去掉激活文件，让 UPower 只由 dinit 启动。
  upowerNoDbusActivation = tabletPkgs.runCommand "upower-no-dbus-activation" { } ''
    mkdir -p $out
    cp -rs --no-preserve=mode ${tabletPkgs.upower}/. $out/
    find $out -type d -exec chmod u+w {} +
    rm -f $out/share/dbus-1/system-services/org.freedesktop.UPower.service
  '';
in
{
  nixpkgs.pkgs = lib.mkForce tabletPkgs;
  services.upower.package = upowerNoDbusActivation;
}
