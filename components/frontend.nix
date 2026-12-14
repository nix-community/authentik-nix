{
  authentik-src,
  authentik-version,
  stdenvNoCC,
  pnpm_12,
  pnpmConfigHook,
  fetchPnpmDeps,
  nodejs-slim_26,
}:

let
  nodejs = nodejs-slim_26;
  pnpm = pnpm_12.override { nodejs-slim = nodejs; };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "authentik-web";
  version = authentik-version; # 0.0.0 specified upstream in package.json

  src = "${authentik-src}/web";

  nativeBuildInputs = [
    nodejs-slim_26
    pnpmConfigHook
    pnpm
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-ycxmAC96ep3fozfgtjTmLAP/7GQiVAWNKO+Agda5KqA=";
  };

  postPatch = ''
    cp -rv --no-preserve=mode ${authentik-src}/packages ../
  '';

  preBuild = ''
    ln -sv ${authentik-src}/website ../website
    ln -sv ${authentik-src}/package.json ../
  '';

  buildPhase = ''
    runHook preBuild

    pnpm run build
    pnpm run build:sfe

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir $out
    mv dist $out/dist
    cp -r authentik $out

    find $out/dist/ -name "*.map" -delete

    runHook postInstall
  '';
})
