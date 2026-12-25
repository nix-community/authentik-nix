{
  lib,
  krb5,
  libpq,
  libxslt,
  libxml2,
  zlib,
  libtool,
  pkg-config,
  xmlsec,
  python,
}:

let
  # Specify build system for dependencies where metadata is incomplete.
  buildSystemOverrides =
    final: prev:
    let
      buildSystemOverrides = {
        gssapi = {
          setuptools = [ ];
          cython = [ ];
        };
        opencontainers.setuptools = [ ];
        djangorestframework.setuptools = [ ];
        psycopg-c = {
          setuptools = [ ];
          cython = [ ];
        };
        lxml = {
          setuptools = [ ];
          cython = [ ];
        };
        xmlsec.setuptools = [ ];
      };
      inherit (final) resolveBuildSystem;
    in
    lib.mapAttrs (
      name: spec:
      prev.${name}.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ resolveBuildSystem spec;
      })
    ) buildSystemOverrides;

  # Fixes for dependencies with C libraries.
  buildFixes = final: prev: {
    gssapi = prev.gssapi.overrideAttrs (
      {
        buildInputs ? [ ],
        ...
      }:
      {
        postPatch = ''
          substituteInPlace setup.py \
            --replace-fail 'get_output(f"{kc} gssapi --prefix")' '"${krb5.dev}"'
        '';
        buildInputs = buildInputs ++ [
          krb5
        ];
      }
    );
    psycopg-c = prev.psycopg-c.overrideAttrs (
      {
        nativeBuildInputs ? [ ],
        buildInputs ? [ ],
        ...
      }:
      {
        buildInputs = buildInputs ++ [
          libpq
        ];
        nativeBuildInputs = nativeBuildInputs ++ [
          libpq.pg_config
        ];
      }
    );
    lxml = prev.lxml.overrideAttrs (
      {
        buildInputs ? [ ],
        ...
      }:
      {
        buildInputs = buildInputs ++ [
          libxslt
          libxml2
          zlib
        ];
      }
    );
    xmlsec = prev.xmlsec.overrideAttrs (
      {
        buildInputs ? [ ],
        nativeBuildInputs ? [ ],
        propagatedBuildInputs ? [ ],
        ...
      }:
      {
        buildInputs = buildInputs ++ [
          libtool
          libxslt
          libxml2
          xmlsec
        ];
        nativeBuildInputs = nativeBuildInputs ++ [
          final.pkgconfig
          pkg-config
        ];
        propagatedBuildInputs = propagatedBuildInputs ++ [ final.lxml ];
      }
    );
  };

  # Fixes for dependencies installing the same files.
  collisionFixes = _final: prev: {
    # pyrad also installs a top-level docs/
    django-postgres-extra = prev.django-postgres-extra.overrideAttrs {
      postFixup = ''
        rm -r $out/${python.sitePackages}/docs
      '';
    };
  };
in
lib.composeManyExtensions [
  buildSystemOverrides
  buildFixes
  collisionFixes
]
