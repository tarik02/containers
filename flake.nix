{
  description = "OCI images for agent sandboxes";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      mkImage = pkgs.callPackage ./lib/mk-image.nix { };
    in
    {
      # images/<name>.nix is the image sandbox-<name>.
      packages.${system} = lib.mapAttrs' (
        file: _:
        let
          name = lib.removeSuffix ".nix" file;
        in
        lib.nameValuePair name (mkImage {
          name = "sandbox-${name}";
          tools = import (./images + "/${file}") { inherit pkgs; };
        })
      ) (builtins.readDir ./images);

      apps.${system}.update-debian = {
        type = "app";
        program = lib.getExe (
          pkgs.writeShellApplication {
            name = "update-debian";
            runtimeInputs = [ pkgs.nix-prefetch-docker ];
            text = ''
              new=$(nix-prefetch-docker --quiet --os linux --arch amd64 \
                --image-name debian --image-tag trixie-slim)
              printf '%s\n' "$new" > debian.nix
            '';
          }
        );
        meta.description = "Move the Debian base image to its newest digest";
      };

      checks.${system}.lint =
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

      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = import ./images/agent.nix { inherit pkgs; };
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
