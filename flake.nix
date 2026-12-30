{
  description = "OCI images for agent sandboxes";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # images/<name>.nix is the image <name>.
      packages = forAllSystems (
        pkgs:
        let
          mkImage = pkgs.callPackage ./lib/mk-image.nix { };
        in
        lib.mapAttrs' (
          file: _:
          let
            name = lib.removeSuffix ".nix" file;
          in
          lib.nameValuePair name (mkImage {
            inherit name;
            tools = import (./images + "/${file}") { inherit pkgs; };
          })
        ) (builtins.readDir ./images)
      );

      checks = forAllSystems (pkgs: {
        lint =
          pkgs.runCommand "lint"
            {
              nativeBuildInputs = with pkgs; [
                actionlint
                nixfmt
                shellcheck # for actionlint
                statix
                zizmor
              ];
            }
            ''
              cd ${self}
              find . -name '*.nix' -exec nixfmt --check {} +
              statix check .
              actionlint .github/workflows/*.yml
              zizmor --offline --no-progress --config .github/zizmor.yml .github/workflows
              touch $out
            '';
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = import ./images/sandbox-generic.nix { inherit pkgs; };
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
