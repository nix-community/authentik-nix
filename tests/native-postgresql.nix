{ pkgs, nixosModules, authentik-version }:
pkgs.testers.runNixOSTest {
  name = "authentik-native";
  nodes.server = { pkgs, ... }: {
    imports = [ nixosModules.default ];
    virtualisation = { cores = 2; memorySize = 3072; };
    systemd.tmpfiles.rules = [ "f /run/authentik-test.env 0600 root root - AUTHENTIK_SECRET_KEY=integration-test-only" ];
    services.authentik = {
      enable = true;
      environmentFile = "/run/authentik-test.env";
      settings.disable_startup_analytics = true;
    };
    services.postgresql.package = pkgs.postgresql_18;
  };
  testScript = ''
    server.start()
    server.wait_for_unit("authentik-migrate.service", timeout=1800)
    server.wait_for_unit("authentik-worker.service")
    server.wait_for_unit("authentik.service")
    server.wait_until_succeeds("curl -fsS http://localhost:9000/-/health/ready/")
    server.wait_until_succeeds("curl -fsS http://localhost:9301/metrics | grep -q authentik_tasks_total")
    server.wait_until_succeeds("curl -fsSL http://localhost:9000/ | grep -qi authentik")
    server.succeed("ak shell -c 'from authentik import authentik_version; assert authentik_version() == \"${authentik-version}\"'")
  '';
}
