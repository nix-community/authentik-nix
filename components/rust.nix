{
  lib,
  authentik-src,
  authentik-version,
  rustPlatform,
  authentikComponents,
  pkg-config,
  cacert,
  aws-lc,
  python,
  zstd,
}:

rustPlatform.buildRustPackage {
  pname = "authentik-rust";
  version = authentik-version;
  src = authentik-src;

  __structuredAttrs = true;
  strictDeps = true;

  env = {
    RUSTFLAGS = "--cfg tokio_unstable";
    PYO3_PYTHON = lib.getExe python;

    ZSTD_SYS_USE_PKG_CONFIG = "1";
  };

  cargoPatches = [
    ./drop_rust_fips.patch
  ];

  patches = [
    ./revert-leftmost-x-forwarded-for.patch
  ];

  cargoHash = "sha256-lAwCfIOpDOiItSi88689VahQQYUF8t+lmlOu6siv1Oc=";
  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    aws-lc
    python
    zstd
  ];

  cargoBuildFlags = [
    "--package"
    "authentik"
    "--no-default-features"
    "--features"
    "core"
    "--locked"
  ];

  nativeCheckInputs = [
    cacert
  ];

  checkFlags = [
    # requires db with migrations applied
    "--skip=outpost::proxy::session::postgres::tests::save_load_expire_logout"
  ];

  preBuild = ''
    ln -s ${authentikComponents.frontend}/dist web/dist
  '';
}
