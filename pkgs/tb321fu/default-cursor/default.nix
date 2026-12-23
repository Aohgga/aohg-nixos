{ bibata-cursors, runCommand }:
runCommand "default-cursor" { } ''
  mkdir -p $out/share/icons/default
  cat > $out/share/icons/default/index.theme <<'EOF'
  [Icon Theme]
  Inherits=Bibata-Modern-Ice
  EOF
  ln -s ${bibata-cursors}/share/icons/Bibata-Modern-Ice \
    $out/share/icons/Bibata-Modern-Ice
''
