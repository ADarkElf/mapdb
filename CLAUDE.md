# CLAUDE.md

Guidance for Claude Code in this repository. README.md describes the layout and the workflow.

## What this is

Lich's GemStone IV map database, one directory per room under `gs/rooms/<id>/`. The tooling lives
in [cartographer](https://github.com/elanthia-online/cartographer) (Ruby, standard library only),
and its README is the reference for the format.

## Rules

- **Never hand-format room files.** They must be byte for byte what cartographer writes (Lich's
  own `Room#to_json` plus a final newline). After editing, run `check gs`. `check --fix gs`
  rewrites what it reports, but it also **deletes every file in a room's directory that its
  `wayto` or `timeto` doesn't refer to**, so link new StringProcs (or commit) first. Then
  `check gs` must say all rooms are canonical.
- **Never reformat StringProc code** (`gs/rooms/*/wayto|timeto/*.rb`). It runs on players' machines;
  change it only on purpose, and expect maintainer review.
- The repo has ~36,000 rooms. Search with `rg` and narrow by room id; don't load everything.

## Commands

```sh
C="ruby ../cartographer/exe/cartographer"   # cartographer at the release CI pins
$C check gs                                  # canonical form
$C build -i gs -o /tmp/mapdb-gs.json         # Lich's map
$C validate -i /tmp/mapdb-gs.json            # whole-map checks (old problems are warnings)
git diff --name-only -z main -- gs/rooms | $C validate-files --base <main checkout>/gs --files-from -
```

## CI

- `validate.yml` (pull_request, untrusted, read-only): validates the changed rooms against the
  base branch with a pinned cartographer commit, checks and builds the whole tree (on every PR, so
  a `CARTOGRAPHER_REF` bump is tested), and uploads the results.
- `validation-comment.yml` (workflow_run, trusted): posts them, treating them as untrusted text.
  Its logic is in `.github/scripts/validation-comment.cjs`.
- `release-please.yaml`: release PRs, and the release assets.

`CARTOGRAPHER_REF` is pinned in both `validate.yml` and `release-please.yaml`, and README.md's
`git clone --branch` names the same release; change all three together.
