{
  description = "Nix package, NixOS module and VM integration test for authentik";

  inputs = {
    systems.url = "github:nix-systems/default-linux";
    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-compat = {
      url = "github:edolstra/flake-compat";
      flake = false;
    };

    pyproject-nix = {
      url = "github:pyproject-nix/pyproject.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    uv2nix = {
      url = "github:pyproject-nix/uv2nix";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pyproject-build-systems = {
      url = "github:pyproject-nix/build-system-pkgs";
      inputs.pyproject-nix.follows = "pyproject-nix";
      inputs.uv2nix.follows = "uv2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    authentik-src = {
      # change version string in outputs as well when updating
      url = "github:goauthentik/authentik/version/2026.11.0";
      flake = false;
    };

    client-ts-generator-src = {
      url = "github:goauthentik/client-ts";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      flake-parts,
      authentik-src,
      client-ts-generator-src,
      uv2nix,
      pyproject-build-systems,
      pyproject-nix,
      ...
    }:

    flake-parts.lib.mkFlake { inherit inputs; } (
      {
        inputs,
        lib,
        withSystem,
        ...
      }:
      let
        authentik-version = "2026.11.0"; # to pass to the drvs of some components
      in
      {
        systems = import inputs.systems;
        flake =
          { self, ... }:
          {
            nixosModules.default =
              { pkgs, ... }:
              {
                imports = [ ./module.nix ];
                services.authentik.authentikComponents = pkgs.lib.mkDefault (
                  withSystem pkgs.stdenv.hostPlatform.system (
                    { config, ... }:
                    {
                      inherit (config.packages)
                        manage
                        staticWorkdirDeps
                        migrate
                        pythonEnv
                        frontend
                        gopkgs
                        rust
                        ;
                    }
                  )
                );
              };

            # returns a scope which includes the attrset `authentikComponents`
            #
            # the returned scope may be overridden using its `overrideScope` function to
            # create a new scope with patched versions of individual authentik components
            #
            # see ./tests/override-scope.nix for a usage example
            lib.mkAuthentikScope =
              let
                authentik-version' = authentik-version;
              in
              {
                pkgs,
                python ? pkgs.python314,
                authentik-version ? authentik-version',
              }:
              pkgs.lib.makeScope pkgs.newScope (final: {
                authentikComponents = {
                  client-ts = final.callPackage ./components/client-ts.nix { };
                  frontend = final.callPackage ./components/frontend.nix { };
                  pythonEnv = final.callPackage ./components/pythonEnv.nix { };
                  # server + outposts
                  gopkgs = final.callPackage ./components/gopkgs.nix { };
                  rust = final.callPackage ./components/rust.nix { };
                  staticWorkdirDeps = final.callPackage ./components/staticWorkdirDeps.nix { };
                  migrate = final.callPackage ./components/migrate.nix { };
                  # worker
                  manage = final.callPackage ./components/manage.nix { };
                };

                generatedGoClient = final.callPackage ./components/client-go.nix { };

                # for uv2nix
                pythonOverlay = final.callPackage ./components/python-overrides.nix { };

                patches = [
                  ./components/0002-admin-file-dir-doesn-t-have-to-be-a-mountpoint.patch
                ];

                inherit
                  authentik-src
                  client-ts-generator-src
                  authentik-version
                  uv2nix
                  pyproject-build-systems
                  pyproject-nix
                  python
                  ;
              });
          };
        perSystem =
          {
            pkgs,
            system,
            self',
            ...
          }:
          let
            inherit (self.lib.mkAuthentikScope { inherit pkgs; }) authentikComponents;
          in
          {
            legacyPackages = {
              authentikComponents = self.lib.mkAuthentikScope { inherit pkgs; };
            };

            packages = {
              inherit (authentikComponents)
                frontend
                pythonEnv
                gopkgs
                staticWorkdirDeps
                migrate
                manage
                rust
                ;

              terraform-provider-authentik = inputs.nixpkgs.legacyPackages.${system}.buildGo127Module rec {
                pname = "terraform-provider-authentik";
                version = "2026.8.2";
                src = pkgs.fetchFromGitHub {
                  owner = "goauthentik";
                  repo = pname;
                  tag = "v${version}";
                  hash = "sha256-vI1WO0jpMh2IkOBXGH/DpSZl4sf3p5E93aWZ3aGBm9I=";
                };
                doCheck = false; # tests are run against authentik -> vm test
                vendorHash = "sha256-dg745GGpMnHzxZN4jgLWHdQaZjpWfUu21bUneZ0dTqQ=";
                postInstall = ''
                  path="$out/libexec/terraform-providers/registry.terraform.io/goauthentik/authentik/${version}/''${GOOS}_''${GOARCH}/"
                  mkdir -p "$path"
                  mv $out/bin/${pname} $path/${pname}_v${version}
                  rmdir $out/bin
                '';
              };
            };
            checks = {
              native-postgresql = import ./tests/native-postgresql.nix {
                inherit pkgs authentik-version;
                inherit (self) nixosModules;
              };
              vmtest = (
                import tests/minimal-vmtest.nix {
                  inherit pkgs authentik-version;
                  inherit (self) nixosModules;
                }
              );
              xff = (
                import tests/xff-vmtest.nix {
                  inherit pkgs;
                  inherit (self) nixosModules;
                }
              );
              override-scope = (
                import tests/override-scope.nix {
                  inherit pkgs authentik-version;
                  inherit (self) nixosModules;
                  inherit (self.lib) mkAuthentikScope;
                }
              );
            };
          };
      }
    );
}
