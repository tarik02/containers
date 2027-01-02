{ pkgs }:

with pkgs;
[
  ast-grep
  cacert
  curl
  fd
  file
  git
  jq
  less
  lsof
  openssh
  openssl
  patch
  procps
  ripgrep
  sqlite
  unzip
  which
  xz
  zip
  zstd

  nodejs_26
  python3
  uv
  # Other versions of Node and the like, as a project asks for them.
  mise

  # For npm modules without a prebuilt binary.
  gcc
  gnumake

  # yarn and pnpm, in the version of the project's packageManager. The package in
  # nixpkgs is tied to a Node of its own; this one runs on that of the project.
  (runCommand "corepack-env-node" { disallowedReferences = [ corepack ]; } ''
    cp -rL ${corepack} $out
    chmod -R u+w $out
    sed -i '1s|^#!.*|#!/usr/bin/env node|' $out/bin/* $out/dist/*.js
    substituteInPlace $out/lib/corepack.cjs --replace-fail ${corepack} $out
  '')

  # Takes the project's own version, if it has one.
  (writeShellScriptBin "forge" ''exec npx --yes @forge/cli "$@"'')
]
