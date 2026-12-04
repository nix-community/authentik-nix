{ pkgs, authentik-version }:
let
  python = pkgs.python3.withPackages (ps: [ ps.pyatspi ps.pygobject3 ]);
in
{
  services.gnome.at-spi2-core.enable = true;
  environment.sessionVariables.GNOME_ACCESSIBILITY = "1";

  environment.systemPackages = [
    (pkgs.writeTextFile {
      name = "check-authentik-dashboard";
      destination = "/bin/check-authentik-dashboard";
      executable = true;
      text = ''
        #!${python}/bin/python
        import os
        import sys

        os.environ["GI_TYPELIB_PATH"] = "${pkgs.lib.makeSearchPath "lib/girepository-1.0" [ pkgs.at-spi2-core pkgs.gobject-introspection pkgs.glib.out ]}"
        os.environ.setdefault("DBUS_SESSION_BUS_ADDRESS", f"unix:path=/run/user/{os.getuid()}/bus")
        import pyatspi

        desktop = pyatspi.Registry.getDesktop(0)
        role, name = {
            "workers": (pyatspi.ROLE_HEADING, "Workers"),
            "version": (pyatspi.ROLE_LINK, "${authentik-version}"),
        }[sys.argv[1]]
        node = pyatspi.findDescendant(desktop, lambda item: item.getRole() == role and item.name == name)
        if node is None:
            raise SystemExit(f"Dashboard element missing: {name}")
      '';
    })
  ];
}
