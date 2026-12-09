# Mirrors the appimage-manager flake's FHS rootfs (appimage-run's root), so
# AppImages launched from appimage-manager find libc/libstdc++/zenity etc.
# Copied from https://github.com/Aohgga/appimage-manager (MIT).
{ pkgs }:
let
      fhsPackages =
        pkgs:
        let
          appimage = pkgs.appimageTools.defaultFhsEnvArgs;
        in
        (with pkgs; [
          glibcLocales
          glibc
          gcc.cc.lib
          bashInteractiveFHS
          coreutils
          less
          shadow
          su
          gawk
          diffutils
          findutils
          gnused
          gnugrep
          gnutar
          gzip
          bzip2
          xz
        ])
        ++ appimage.targetPkgs pkgs
        ++ appimage.multiPkgs pkgs;

      # A package's default output is not always the one holding lib/ (glib keeps
      # bin first), so walk the outputs buildFHSEnv installs as well.
      fhsPackagePaths =
        pkgs:
        let
          outputsOf =
            p:
            pkgs.lib.concatMap
              (o: pkgs.lib.optional (p ? ${o}) p.${o})
              [
                "out"
                "lib"
                "bin"
              ];
        in
        pkgs.lib.concatMap outputsOf (fhsPackages pkgs);

      mkFhsRootfs =
        pkgs:
        pkgs.runCommand "appimage-manager-fhs-rootfs" { nativeBuildInputs = [ pkgs.glib.dev ]; } ''
          mkdir -p $out/usr/bin $out/usr/lib $out/usr/share
          ln -s /usr/lib $out/lib
          ln -s /usr/lib $out/lib64
          ln -s /usr/bin $out/bin
          ln -s /usr/share $out/share

          # First package wins on a name clash, like buildEnv does.
          link_entries() {
            target=$1
            src=$2
            for f in "$src"/*; do
              [ -e "$f" ] || continue
              name=$(basename "$f")
              if [ ! -e "$target/$name" ]; then
                ln -s "$f" "$target/$name" || true
              fi
            done
          }

          # The FHS env merges packages' share trees file by file, so a directory
          # never ends up as a symlink to a read-only store path (gsettings schemas
          # are compiled into that directory afterwards).
          link_share() {
            target=$1
            src=$2
            find "$src/" -type f | while IFS= read -r f; do
              rel=''${f#"$src"/}
              mkdir -p "$target/$(dirname "$rel")"
              if [ ! -e "$target/$rel" ]; then
                ln -s "$f" "$target/$rel" || true
              fi
            done
          }

          for p in ${pkgs.lib.escapeShellArgs (map toString (fhsPackagePaths pkgs))}; do
            if [ -d "$p/bin" ]; then
              link_entries $out/usr/bin "$p/bin"
            fi
            if [ -d "$p/lib" ]; then
              link_entries $out/usr/lib "$p/lib"
            fi
            if [ -d "$p/share" ]; then
              link_share $out/usr/share "$p/share"
            fi
          done

          # Same steps buildFHSEnv runs: packages ship schemas under
          # share/gsettings-schemas/<pkg>/, so collect them first and then compile
          # the blob GTK/GIO apps actually read.
          if [ -d $out/usr/share/gsettings-schemas ]; then
            mkdir -p $out/usr/share/glib-2.0/schemas
            for d in $out/usr/share/gsettings-schemas/*; do
              if [ -d "$d/glib-2.0/schemas" ]; then
                for f in "$d"/glib-2.0/schemas/*.xml "$d"/glib-2.0/schemas/*.override; do
                  [ -e "$f" ] || continue
                  ln -fs "$f" "$out/usr/share/glib-2.0/schemas/$(basename "$f")"
                done
              fi
            done
          fi
          if [ -d $out/usr/share/glib-2.0/schemas ]; then
            glib-compile-schemas $out/usr/share/glib-2.0/schemas
          fi
        '';

in
mkFhsRootfs pkgs
