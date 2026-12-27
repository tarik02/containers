# containers

OCI images for agent sandboxes, built with Nix on top of Debian slim.

| Image | What is in it |
| --- | --- |
| `ghcr.io/tarik02/sandbox-agent` | Git, search and archive tools, Node 26, Yarn and pnpm by corepack, Python, uv, mise, a C compiler, Forge CLI |

Use the `sha-<commit>` tags; `latest` moves with every update.

The user is `agent` (1000), projects go to `/work`. Keep `/home/agent` on a volume to
keep caches and what mise has installed. A project with a `.nvmrc` or `mise.toml`
needs `mise install` once; until then it runs on the Node of the image.

## Work on it

```sh
nix build .#agent && ./result | docker load
docker run --rm --init -v "$PWD/tests:/tests:ro" sandbox-agent:latest bash /tests/agent.sh

nix build .#checks.x86_64-linux.lint
nix fmt **/*.nix
nix run .#update-debian
```

A tool goes into `images/agent.nix`. A new image needs a file in `images/`, a test in
`tests/`, a line in `flake.nix` and one in the matrix of `images.yml`.
