{
  description = "OCI images for agent sandboxes";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      mkImage = pkgs.callPackage ./lib/mk-image.nix { };
    in
    {
      packages.${system} = {
        agent = mkImage {
          name = "sandbox-agent";
          tools = import ./images/agent.nix { inherit pkgs; };
        };
      };

      apps.${system}.update-debian = {
        type = "app";
        program = pkgs.lib.getExe (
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
              shellcheck
              statix
              zizmor
            ];
          }
          ''
            cd ${self}
            find . -name '*.nix' -exec nixfmt --check {} +
            statix check .
            shellcheck tests/*.sh
            actionlint .github/workflows/*.yml
            zizmor --offline --no-progress .github/workflows
            touch $out
          '';

      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = import ./images/agent.nix { inherit pkgs; };
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
