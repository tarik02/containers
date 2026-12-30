# Pulls an official image from Docker Hub by nothing but its digest, unlike
# dockerTools.pullImage, which wants a Nix hash too. The digest is the hash of the
# index, which has those of the manifests, which have those of the layers.
{
  lib,
  cacert,
  curl,
  jq,
  runCommand,
  stdenv,
  writeText,
}:

# Such as "debian:trixie-slim@sha256:…"
reference:

let
  parts = builtins.match "([^:@]+):([^:@]+)@(sha256:[0-9a-f]{64})" reference;
  name = builtins.elemAt parts 0;
  digest = builtins.elemAt parts 2;

  fetch =
    kind: digest:
    runCommand "${name}-${kind}"
      {
        nativeBuildInputs = [
          cacert
          curl
          jq
        ];
        outputHash = digest;
        outputHashMode = "flat";
      }
      ''
        curl() { command curl --fail --silent --show-error --location --retry 3 "$@"; }
        token=$(curl "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/${name}:pull" \
          | jq --raw-output .token)
        curl --output $out \
          --header "Authorization: Bearer $token" \
          --header "Accept: application/vnd.oci.image.index.v1+json" \
          --header "Accept: application/vnd.oci.image.manifest.v1+json" \
          "https://registry-1.docker.io/v2/library/${name}/${kind}/${digest}"
      '';

  index = lib.importJSON (fetch "manifests" digest);
  isOurs =
    manifest:
    manifest.platform.os == "linux" && manifest.platform.architecture == stdenv.hostPlatform.go.GOARCH;
  manifest = lib.importJSON (fetch "manifests" (lib.findFirst isOurs null index.manifests).digest);

  layers = map (layer: fetch "blobs" layer.digest) manifest.layers;
  layerName = number: "layer-${toString number}.tar";

  archiveManifest = writeText "manifest.json" (
    builtins.toJSON [
      {
        Config = "config.json";
        RepoTags = [ ];
        Layers = lib.imap0 (number: _: layerName number) layers;
      }
    ]
  );
in
runCommand "${name}.tar" { } ''
  mkdir image
  cp ${archiveManifest} image/manifest.json
  cp ${fetch "blobs" manifest.config.digest} image/config.json
  ${lib.concatImapStringsSep "\n" (
    position: layer: "gunzip < ${layer} > image/${layerName (position - 1)}"
  ) layers}
  cd image
  tar --create --file $out --mtime=@1 --owner=0 --group=0 --numeric-owner *
''
