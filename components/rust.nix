{
  lib,
  authentik-src,
  authentik-version,
  rustPlatform,
  stdenv,
  authentikComponents,
  pkg-config,
  cacert,
  clang,
  cmake,
  go,
  perl,
  writableTmpDirAsHomeHook,
  aws-lc,
  python,
  zstd,
}:

# this adds a clang to the build environment, but it does not changes the compiler
# cargo hands over to build scripts o crates: see AWS_LC_FIPS_SYS_HOST_CC
rustPlatform.buildRustPackage {
  pname = "authentik-rust";
  version = authentik-version;
  src = authentik-src;

  __structuredAttrs = true;
  strictDeps = true;

  env = {
    AWS_LC_FIPS_SYS_HOST_CC = "clang";
    CC = "clang";
    CXX = "clang++";
    CARGO_PROFILE_RELEASE_LTO = "thin";
    RUSTFLAGS = "--cfg tokio_unstable";
    PYO3_PYTHON = lib.getExe python;

    ZSTD_SYS_USE_PKG_CONFIG = "1";
  };

  dontUseCmakeConfigure = true;

  patches = [
    ./revert-leftmost-x-forwarded-for.patch
  ];

  cargoHash = "sha256-JdOr4aG0BlD+38TTbw6oj80NqNWouQtEu77PSSWSfVw=";
  nativeBuildInputs = [
    pkg-config
    clang
    cmake
    go
    perl
    rustPlatform.bindgenHook
    writableTmpDirAsHomeHook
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
  '' + lib.optionalString (stdenv.hostPlatform.system == "aarch64-linux") ''
    # Keep local references within the AArch64 ADR range in the combined FIPS assembly.
    cat >> .cargo/config.toml <<'EOF'

    [profile.release.package.aws-lc-fips-sys]
    opt-level = "s"
    EOF
  '';
}
