#!/usr/bin/env bash
# Runs inside the image, as its user.
set -euo pipefail

step() { printf '\n== %s\n' "$*"; }

step "user and folders"
test "$(id -un)" = agent
touch /work/.probe ~/.probe
rm /work/.probe ~/.probe

step "tools"
for tool in cc curl fd file git jq make mise node npm pnpm python3 rg sqlite3 uv yarn; do
  command -v "$tool"
done
git --version

step "a login shell without the image's environment"
# shellcheck disable=SC2016
env -i HOME="$HOME" bash -lc 'command -v node && test -n "$SSL_CERT_FILE"'

step "yarn 4 and vite"
mkdir /work/vite && cd /work/vite
cat > package.json <<'EOF'
{ "name": "probe", "private": true, "type": "module", "packageManager": "yarn@4.9.2" }
EOF
echo 'nodeLinker: node-modules' > .yarnrc.yml
test "$(yarn --version)" = 4.9.2
yarn add vite
echo '<script type="module">console.log(1)</script>' > index.html
yarn vite build
test -f dist/index.html

# Compiles a module that needs a recent libstdc++, and loads it.
native_module() {
  cat > package.json <<'EOF'
{ "name": "addon", "version": "1.0.0", "private": true }
EOF
  cat > binding.gyp <<'EOF'
{ "targets": [{ "target_name": "addon", "sources": ["addon.cc"] }] }
EOF
  cat > addon.cc <<'EOF'
#include <node_api.h>
#include <format>
#include <string>
static napi_value Init(napi_env env, napi_value exports) {
  std::string text = std::format("{:.3f}", 1.4142);
  napi_value value;
  napi_create_string_utf8(env, text.c_str(), text.size(), &value);
  return value;
}
NAPI_MODULE(NODE_GYP_MODULE_NAME, Init)
EOF
  npm install
  test "$(node -p 'require("./build/Release/addon.node")')" = 1.414
}

step "a native module"
mkdir /work/native && cd /work/native
native_module

for version in 24 26; do
  step "node $version from mise"
  mkdir "/work/node-$version" && cd "/work/node-$version"
  echo "$version" > .nvmrc
  mise install
  hash -r
  mise which node | grep "$HOME/.local/share/mise/installs/node/"
  node --version | grep "^v$version\."
  native_module
  mkdir yarn && cd yarn
  cp /work/vite/{package.json,yarn.lock,.yarnrc.yml} .
  yarn install
  yarn node --version | grep "^v$version\."
done

step "back to the node of the image"
cd /work/vite
node -p process.execPath | grep '^/nix/store/'

step "forge"
forge --version

step "uv with a python of its own"
uvx --python 3.12 --managed-python python --version | grep '3\.12'

printf '\nall good\n'
