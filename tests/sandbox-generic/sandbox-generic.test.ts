// Runs inside the image, as its user: node --test
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";

type Fixture = "native-addon" | "vite";

/** A folder in /work, and what is run in it. Every command gets a shell of its own. */
class Project {
  readonly path = mkdtempSync("/work/test-");

  constructor(fixture?: Fixture) {
    if (fixture !== undefined) {
      cpSync(join(import.meta.dirname, "fixtures", fixture), this.path, { recursive: true });
    }
  }

  write(file: string, content: string): void {
    writeFileSync(join(this.path, file), content);
  }

  has(file: string): boolean {
    return existsSync(join(this.path, file));
  }

  run(command: string, env: NodeJS.ProcessEnv = process.env): string {
    const result = spawnSync("/bin/bash", ["-c", command], { cwd: this.path, encoding: "utf8", env });
    assert.equal(result.status, 0, `${command}\n${result.stdout}\n${result.stderr}`);
    return result.stdout.trim();
  }
}

const loadAddon = `node -p 'require("./build/Release/addon.node")'`;

test("runs as agent, who can write to /work and home", () => {
  const project = new Project();
  assert.equal(project.run("id -un"), "agent");
  project.run("touch /work/probe ~/probe && rm /work/probe ~/probe");
});

test("has its tools", () => {
  const tools =
    "ast-grep cc curl fd file forge git jq make mise node npm openssl pnpm python3 rg sqlite3 ssh ssh-agent ssh-keygen uv yarn zstd";
  new Project().run(`for tool in ${tools}; do command -v $tool || { echo "no $tool"; exit 1; }; done`);
});

test("git is on the default system PATH", () => {
  const project = new Project();
  assert.match(project.run("git --version", { PATH: "/usr/bin:/bin:/usr/sbin:/sbin" }), /^git version /);
});

test("a login shell works without the environment of the image", () => {
  const project = new Project();
  const env = { HOME: homedir() };
  assert.equal(project.run("bash -lc 'command -v node'", env), "/opt/tools/bin/node");
  project.run(`bash -lc 'test -f "$SSL_CERT_FILE"'`, env);
});

test("yarn 4 installs vite, which builds", () => {
  const project = new Project("vite");
  assert.equal(project.run("yarn --version"), "4.9.2");
  project.run("yarn install");
  project.run("yarn vite build");
  assert.ok(project.has("dist/index.html"));
});

test("compiles a native addon on the node of the image", () => {
  const project = new Project("native-addon");
  assert.match(project.run("node -p process.execPath"), /^\/nix\/store\//);
  project.run("npm install");
  assert.equal(project.run(loadAddon), "1.414");
});

for (const version of ["24", "26"]) {
  const expected = new RegExp(`^v${version}\\.`);

  test(`node ${version} from mise compiles a native addon`, () => {
    const project = new Project("native-addon");
    project.write(".nvmrc", version);
    project.run("mise install");
    assert.ok(project.run("node -p process.execPath").startsWith(join(homedir(), ".local/share/mise")));
    assert.match(project.run("node --version"), expected);
    project.run("npm install");
    assert.equal(project.run(loadAddon), "1.414");
  });

  test(`yarn runs on node ${version} from mise`, () => {
    const project = new Project("vite");
    project.write(".nvmrc", version);
    project.run("mise install");
    project.run("yarn install");
    assert.match(project.run("yarn node --version"), expected);
  });
}

test("forge starts", () => {
  assert.match(new Project().run("forge --version"), /^\d+\.\d+\.\d+$/m);
});

test("uv brings a python of its own", () => {
  assert.match(new Project().run("uvx --managed-python --python 3.12 python --version"), /^Python 3\.12\./);
});
