# Contributing

Changes go through pull requests to `main`. A PR can merge once its `ci` check is green, which takes all seven builds,
the Intel Mac run and **lint**, and every review thread is resolved. The README's
[Changes and releases](README.md#changes-and-releases) section has the full rules and the release steps.

Lint is a set of [pre-commit](https://pre-commit.com) hooks. CI runs exactly the same hooks, so running them
locally first means no surprises on the PR.

## What gets checked

| Files | Tool | Fixes for you? |
|---|---|---|
| everything | trailing whitespace, final newline, LF line endings, merge markers, files over 512 KB | mostly yes |
| `*.yml`, `*.yaml` | YAML syntax | no |
| `*.py` | [ruff](https://docs.astral.sh/ruff/) lint and format (`ruff.toml`: 120 columns) | yes |
| `*.sh` | [shellcheck](https://www.shellcheck.net/) | no |
| `*.c` | [clang-format](https://clang.llvm.org/docs/ClangFormat.html), style in `.clang-format` | yes |
| `*.md` | [markdownlint-cli2](https://github.com/DavidAnson/markdownlint-cli2), rules in `.markdownlint-cli2.yaml` | no |
| everything | [typos](https://github.com/crate-ci/typos) spell checker, word list in `_typos.toml` | no (reports only) |
| `.github/workflows/*` | [actionlint](https://github.com/rhysd/actionlint) | no |

`.build/`, `dist/` and `results/` (SDL's sources, build output, raw hardware logs) are left alone.

## Set up once

You need **pre-commit** and **actionlint**. pre-commit fetches every other tool itself, at the version pinned in
`.pre-commit-config.yaml`, so they match CI.

| | pre-commit | actionlint |
|---|---|---|
| macOS | `brew install pre-commit` | `brew install actionlint` |
| Linux / Raspberry Pi OS | `pipx install pre-commit` (or `uv tool install pre-commit`) | [download script](https://github.com/rhysd/actionlint/blob/main/docs/install.md) or `go install github.com/rhysd/actionlint/cmd/actionlint@latest` |
| Windows | `pipx install pre-commit` (or `uv tool install pre-commit`) | `scoop install actionlint`, or a binary from its [releases](https://github.com/rhysd/actionlint/releases) on `PATH` |

Then, in your clone:

```sh
pre-commit install          # run the hooks on the files you change, at every git commit
pre-commit run --all-files  # first run: installs the tools (a minute or two), then checks everything
```

markdownlint runs on Node, which pre-commit downloads for itself if you don't have it.

## Day to day

With the hook installed, `git commit` checks the files you're committing. If a hook **fixed** something
(whitespace, ruff, clang-format), the commit stops so you can look. Run `git add` on the changes and commit again.
If a hook **reports** something, fix it and commit again.

Before you open or update a PR, check everything as CI will:

```sh
pre-commit run --all-files
```

Other handy commands:

```sh
pre-commit run typos --all-files            # one hook only
pre-commit run --files src/sdl3probe.c      # some files only
SKIP=markdownlint-cli2 git commit ...       # skip a hook for one commit (CI still runs it)
pre-commit autoupdate --freeze              # bump the pinned tool versions (do this in its own PR)
```

### When a check is wrong

- **typos** flags a real name or word: add it to `[default.extend-words]` in `_typos.toml`, as `ser = "ser"` is
  there for pyserial's port object.
- **markdownlint** rule doesn't suit the docs: turn it off in `.markdownlint-cli2.yaml` with a comment saying why.
- **shellcheck** false positive: put `# shellcheck disable=SCxxxx` on the line above, with the reason (see
  `scripts/build-in-container.sh` for an example).
- **clang-format** layout reads badly: wrap the lines in `// clang-format off` / `// clang-format on`, sparingly.

### Editors

`.editorconfig` sets UTF-8, LF, final newlines and 4-space indents for C, Python and shell; most editors pick it up
on their own. For format-on-save, point your editor at the same tools: the ruff extension for Python, and
clang-format for C, which reads `.clang-format`.

## Building and testing

The README covers building for each platform: [Build it yourself](README.md#build-it-yourself). If you change the
probe or the build scripts, say in the PR which platforms you built and ran it on, and whether a gamepad was
attached. CI builds and starts the probe on every platform, but has no gamepad to test with.
