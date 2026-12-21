{
  authentik-src,
  authentik-version,
  authentikComponents,
  buildGo127Module,
  lib,
  guacamole-server,
  stdenv,
  writeShellScriptBin,
}:
let
  guacamoleAvailable = lib.meta.availableOn stdenv.hostPlatform guacamole-server;
  outposts = [ "ldap" "radius" ] ++ lib.optional guacamoleAvailable "rac";
in
buildGo127Module {
  pname = "authentik-outposts";
  version = authentik-version;
  src = authentik-src;
  vendorHash = "sha256-CuFKuv42Ad35cH/g3WkXKZJM42MnDy7DQhmRTrnFXfY=";
  subPackages = map (name: "cmd/${name}") outposts;
  outputs = [ "out" ] ++ outposts;
  passthru.proxy = writeShellScriptBin "proxy" ''
    exec ${authentikComponents.rust}/bin/authentik proxy "$@"
  '';
  prePatch = lib.optionalString guacamoleAvailable ''
    substituteInPlace internal/outpost/rac/guacd.go \
      --replace-fail /opt/guacamole/sbin/guacd ${lib.getExe guacamole-server}
  '';
  postInstall = lib.concatMapStringsSep "\n" (name: ''
    mkdir -p "$${name}/bin"
    mv "$out/bin/${name}" "$${name}/bin/"
  '') outposts;
}
