# containers

OCI images for agent sandboxes, built with Nix on top of Debian slim, for amd64 and arm64.

| Image | What is in it |
| --- | --- |
| `ghcr.io/tarik02/containers/sandbox-generic` | Git, SSH, OpenSSL, search and archive tools, Node 26, Yarn and pnpm by corepack, Python, uv, mise, a C compiler, Forge CLI |

The user is `agent` (1000), projects go to `/work`. Keep `/home/agent` on a volume to
keep caches and what mise has installed. A project with a `.nvmrc` or `mise.toml`
needs `mise install` once; until then it runs on the Node of the image.

## Versions

| Tag | What it is |
| --- | --- |
| `1.2.3`, `latest` | A release, made by hand: `gh workflow run release.yml -f version=1.2.3` |
| `nightly-20261227-abcdef0`, `nightly` | Every push to master |
| `pr-12` | A pull request, until it is closed |

Pin a version or a dated nightly; `latest`, `nightly` and `pr-12` move. All images share one version:

- major: a project may have to change, such as for a new major Node, or a tool that is gone
- minor: a new tool or image
- patch: updates and fixes

## Work on it

```sh
nix build .#sandbox-generic && ./result | docker load
docker run --rm --init -v "$PWD/tests/sandbox-generic:/tests:ro" sandbox-generic:latest node --test "/tests/*.test.ts"

nix build .#checks.x86_64-linux.lint
nix fmt **/*.nix
```

A tool goes into `images/sandbox-generic.nix`. A new image is `images/<name>.nix`, with its tests in
`tests/<name>/`.

Pull requests are squashed, and their titles become the release notes:
`feat(sandbox-generic): add ffmpeg`, with `feat`, `fix`, `chore`, `ci`, `docs`, `refactor`, `revert` or `test`.
