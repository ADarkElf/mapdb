# Elanthia Online Map Database

[![Release](https://img.shields.io/github/v/release/elanthia-online/mapdb)](https://github.com/elanthia-online/mapdb/releases)

Lich's map database for GemStone IV and DragonRealms, kept as one directory per room so that map
fixes are ordinary pull requests. Tooling: [cartographer](https://github.com/elanthia-online/cartographer).

## Layout

```
gs/rooms/<id>/room.json                     one room, in Lich's own format
gs/rooms/<id>/wayto/stringproc-<to>.rb      the Ruby for a StringProc wayto
gs/rooms/<id>/timeto/stringproc-<to>.rb     the Ruby for a StringProc timeto
gs/images/<name>                            a map image, named by rooms' "image" field
dr/rooms/..., dr/images/...                 the same layout for DragonRealms
```

`room.json` is exactly what Lich's `Room#to_json` writes, plus a final newline: keys in Lich's order,
`wayto`/`timeto` sorted by room id, `tags` sorted, empty fields dropped. A StringProc (`";e <code>"`)
is stored as a reference to its file (room 20498):

```json
{
  "id": 20498,
  "title": [
    "[Arctic Waters]"
  ],
  "description": [
    "Beyond the murkiness of the tempest, the shore of an island comes into view. An electrical storm of red lightning plagues the sky above the isle."
  ],
  "paths": [
    "Obvious paths: south"
  ],
  "location": "the Pinefar Trading Post",
  "wayto": {
    "20497": "/rooms/20498/wayto/stringproc-20497.rb",
    "20499": "go shore"
  },
  "timeto": {
    "20497": 2,
    "20499": 2
  }
}
```

The `.rb` file holds the code exactly as Lich runs it. It is never reformatted, so reviewers read
what players will run.

## Using the map

Each [release](https://github.com/elanthia-online/mapdb/releases) has:

| Asset | For |
|---|---|
| `mapdb-gs.json`, `mapdb-dr.json` | Lich. The whole map in Lich's native format, StringProcs inline; Lich loads it as `data/<game>/map-<epoch>.json`. |
| `mapdb-gs-userland.json` + `stringprocs-gs.tar.gz`, `mapdb-dr-userland.json` + `stringprocs-dr.tar.gz` | Clients that resolve StringProcs themselves (VellumFE). StringProcs are `;e Cartographer.evaluate_script('wayto/room-<from>-to-<to>.rb')` references to files in the tarball. Lich can't load this format. |

The newest release's assets are always at a fixed address:

```
https://github.com/elanthia-online/mapdb/releases/latest/download/<asset>
```

A release is published only after all its assets are attached, so these URLs never point at a
half-uploaded release. Both games share one version, so a release can change one game's map and
leave the other's byte for byte the same. To download only when a map changed, compare the asset's
`digest` (`sha256:…`) from `GET https://api.github.com/repos/elanthia-online/mapdb/releases/latest`
with the one you saved, rather than comparing version numbers.

Map images are not release assets. Fetch the ones you don't have yet one at a time, at the tag of
the release your map came from, so the pictures match the map:

```
https://raw.githubusercontent.com/elanthia-online/mapdb/<tag>/<game>/images/<image>
```

`<game>` is `gs` or `dr`, and `<image>` is a room's `image` field, URL-encoded (some names have
spaces and commas). Lich looks for the files in `maps/` (`MAP_DIR`), one directory for both games.
A name always means the same picture, so a file you already have never needs downloading again.

Releases before the DragonRealms map was added (v0.3.0 and earlier) had only `mapdb.json` and
`stringprocs.tar.gz`, the GS userland pair. Those names are gone; use `mapdb-gs-userland.json`
and `stringprocs-gs.tar.gz`.

## Changing the map

1. Fork, branch, and edit files under `gs/rooms/` or `dr/rooms/`. Map images go in `gs/images/`
   or `dr/images/`; see [Map images](#map-images).
2. Keep the files canonical. Check with the cartographer release CI uses (the tag below matches
   `CARTOGRAPHER_REF` in `.github/workflows/validate.yml`):

   ```sh
   git clone --branch v1.0.1 --depth 1 https://github.com/elanthia-online/cartographer ../cartographer
   ruby ../cartographer/exe/cartographer check gs
   ruby ../cartographer/exe/cartographer check --dr dr
   ```

   `check --fix gs` rewrites the rooms it reports in canonical form. **It also deletes any file
   in a room's directory that the room's `wayto` or `timeto` doesn't refer to**, including a new
   StringProc you haven't linked from `room.json` yet. Link new StringProcs first, or commit your
   work so it can be recovered, before running it. Then run `check` again.

   Ruby 4.0 or newer; cartographer needs no gems.
3. Open a pull request with a [Conventional Commits](https://www.conventionalcommits.org/) title,
   e.g. `fix(rooms): correct wayto for room 12345`.

Every pull request is validated: the whole tree must be canonical and build into a valid map, and
for pull requests that change files under `gs/rooms` or `dr/rooms`, the bot posts the results as a comment. The
rooms you add or edit must be canonical and must pass every check: field types, StringProcs that parse, `wayto` and
`timeto` listing the same rooms, `wayto` leading to rooms that exist, no `uid` on two rooms.
Deleting a room fails while another room still leads to it. Only problems your change introduces
count; older problems in a room you edit don't block you.

StringProcs are Ruby that runs on every player's machine, so changes to them need a maintainer's
review.

### Map images

A room points at its map with two fields: `image` is a file name in `<game>/images/`, and
`image_coords` is the room's box on that picture. Room 228 in GemStone, for example:

```json
"image": "wl-wehnimers-1264234799.png",
"image_coords": [277, 615, 313, 651],
```

To add or replace a map, put the picture in `<game>/images/` and set `image` on its rooms in the
same pull request. Give a replacement a new name (the old maps end in the time they were made)
instead of overwriting the file: clients only download names they don't have, so a new name is how
players get the new picture. Don't reuse a deleted image's name either; the check can't see those.
A name can't be used by both games, because Lich keeps both games' images in one directory.

Every pull request checks both image directories:

| | |
|---|---|
| Fails | A file that is not a PNG, GIF or JPEG, by name or by content. A file over 5 MB. Two names that differ only by case. A picture under a name that already had a different one. A name the other game uses. A room whose `image` has no file. |
| Warns | An image no room uses. An image of one type under another type's extension. |

The check compares bytes and never decodes a picture.

## Releases

[release-please](https://github.com/googleapis/release-please) opens a release PR from conventional
commits on `main`. When it merges, the release assets above are built with cartographer and
attached.

## License

BSD 3-Clause, the same as lich-5 and cartographer. See [LICENSE](LICENSE).
