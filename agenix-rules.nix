let
  admin = "age1m832py3uqrcuzcrwgs3ctjkxl9u929jqdpv09yq3lktah3u365sq8pzkcm";
  mech = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHUQenEdndCrtNfiGyy7XUH6qxpFPr0jxgn7+9/KOiBY root@Mech";
  legion = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICVTbaOdXj3Xwzo6uu7T0mGakjudr6vjlyZxZyKod7dd root@Legion";
  # 取自本机 known_hosts 的平板主机公钥；用于平板使用 Mech/Legion 的共享 secret。
  tablet = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILHUir8F7hQNbuQe1CftWEQlfslGTcx/jmIJEch94GsF root@tb321fu";
in
{
  "secrets/github-token.age".publicKeys = [
    admin
    mech
    legion
    tablet
  ];
  "secrets/mihomo-config.age".publicKeys = [
    admin
    mech
    legion
    tablet
  ];
  "secrets/musicfox-cookie.age".publicKeys = [
    admin
    mech
    legion
    tablet
  ];
  "secrets/user-password.age".publicKeys = [
    admin
    mech
    legion
    tablet
  ];
}
