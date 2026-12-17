# CLAUDE.md

Guidance for Claude Code in this repository. README.md describes the layout and the workflow.

## What this is

Lich's map database for GemStone IV and DragonRealms, one directory per room under `gs/rooms/<id>/`
and `dr/rooms/<id>/`. The tooling lives
in [cartographer](https://github.com/elanthia-online/cartographer) (Ruby, standard library only),
and its README is the reference for the format.

## Rules

- **Never hand-format room files.** They must be byte for byte what cartographer writes (Lich's
  own `Room#to_json` plus a final newline). After editing, run `check gs` (`check --dr dr`). `check --fix`
  rewrites what it reports, but it also **deletes every file in a room's directory that its
  `wayto` or `timeto` doesn't refer to**, so link new StringProcs (or commit) first. Then
  `check` must say all rooms are canonical.
- **Never reformat StringProc code** (`<game>/rooms/*/wayto|timeto/*.rb`). It runs on players' machines;
  change it only on purpose, and expect maintainer review.
- Map images in `<game>/images/` are binary (`.gitattributes`). Never rename one without updating
  every room whose `image` names it, and never put a new picture under an old name: clients only
  download names they don't have.
- The repo has ~37,000 GS rooms and ~19,000 DR rooms. Search with `rg` and narrow by room id; don't load everything.

## Commands

```sh
C="ruby ../cartographer/exe/cartographer"   # cartographer at the release CI pins
$C check gs                                  # canonical form (DR: $C check --dr dr)
$C build -i gs -o /tmp/mapdb-gs.json         # Lich's map
$C validate -i /tmp/mapdb-gs.json            # whole-map checks (old problems are warnings)
git diff --name-only -z main -- gs/rooms | $C validate-files --base <main checkout>/gs --files-from -
# DR takes --dr on every command, and dr/ in place of gs/.
```

## CI

- `validate.yml` (pull_request, untrusted, read-only): validates the changed rooms against the
  base branch with a pinned cartographer commit, checks and builds both games' trees (on every PR, so
  a `CARTOGRAPHER_REF` bump is tested), and uploads the results.
- `validation-comment.yml` (workflow_run, trusted): posts them, treating them as untrusted text.
  Its logic is in `.github/scripts/validation-comment.cjs`.
- `release-please.yaml`: release PRs, and the release assets.
- `.github/scripts/check-images.rb`: run by `validate.yml` on `<game>/images` against the built map.
  Every room's `image` must be a file there; files must be PNG, GIF or JPEG under 5 MB. A file can't
  be overwritten with another picture, and a name can't be used by both games.

`CARTOGRAPHER_REF` is pinned in both `validate.yml` and `release-please.yaml`, and README.md's
`git clone --branch` names the same release; change all three together.
