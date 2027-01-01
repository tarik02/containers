{
  lib,
  callPackage,
  dockerTools,
  buildEnv,
  linkFarm,
  stdenv,
}:

{ name, tools }:

let
  home = "/home/agent";
  libraries = "usr/lib/${stdenv.hostPlatform.parsed.cpu.name}-linux-gnu";

  toolsEnv = buildEnv {
    name = "${name}-tools";
    paths = tools;
  };

  env = {
    PATH = lib.concatStringsSep ":" [
      # Versions a project asks for come before those of the image.
      "${home}/.local/share/mise/shims"
      "/opt/tools/bin"
      "/usr/local/sbin"
      "/usr/local/bin"
      "/usr/sbin"
      "/usr/bin"
      "/sbin"
      "/bin"
    ];
    LANG = "C.UTF-8";
    SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
    COREPACK_ENABLE_DOWNLOAD_PROMPT = "0";
    MISE_TRUSTED_CONFIG_PATHS = "/work";
    MISE_IDIOMATIC_VERSION_FILE_ENABLE_TOOLS = "node";
  };
in
dockerTools.streamLayeredImage {
  inherit name;
  tag = "latest";

  # Debian is there for the binaries that npm, mise and uv download: they expect
  # its loader and libraries. Nothing is installed into it.
  fromImage = callPackage ./pull-official-image.nix { } (import ../debian.nix);

  # Not linked into /, where a bin directory would hide Debian's /bin.
  contents = [
    (linkFarm "root" {
      "opt/tools" = toolsEnv;
    })
  ];

  fakeRootCommands = ''
    mkdir -p etc/profile.d etc/ssl/certs .${home} work

    # These replace Debian's own files.
    cat > etc/passwd <<'EOF'
    root:x:0:0:root:/root:/bin/bash
    _apt:x:42:65534::/nonexistent:/usr/sbin/nologin
    nobody:x:65534:65534:nobody:/nonexistent:/usr/sbin/nologin
    agent:x:1000:1000::${home}:/bin/bash
    EOF
    cat > etc/group <<'EOF'
    root:x:0:
    tty:x:5:
    shadow:x:42:
    nogroup:x:65534:
    agent:x:1000:
    EOF

    ln -s /opt/tools/etc/ssl/certs/ca-bundle.crt etc/ssl/certs/ca-certificates.crt

    # Callers that reset PATH to /usr/bin:/bin still expect git there.
    if [ -e ${toolsEnv}/bin/git ]; then
      mkdir -p usr/bin
      ln -s /opt/tools/bin/git usr/bin/git
    fi

    # Node 26 from nodejs.org needs libatomic, which slim lacks, and what our gcc
    # compiles for a downloaded Node needs a newer libstdc++ than Debian's.
    mkdir -p ${libraries}
    ln -s ${stdenv.cc.cc.lib}/lib/lib{atomic.so.1,stdc++.so.6} ${libraries}/

    # A login shell resets PATH, and some platforms drop the image's Env.
    cat > etc/profile.d/sandbox.sh <<'EOF'
    ${lib.toShellVars env}
    export ${toString (lib.attrNames env)}
    EOF

    chown -R 1000:1000 .${home} work
  '';

  config = {
    User = "agent";
    WorkingDir = "/work";
    Cmd = [
      "sleep"
      "infinity"
    ];
    Env = lib.mapAttrsToList (key: value: "${key}=${value}") (
      env
      // {
        HOME = home;
        USER = "agent";
      }
    );
  };
}
