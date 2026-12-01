# Tab5OS app SDK

Everything needed to write apps for Tab5OS on the M5Stack Tab5: the `tab5` command, editor types for every `tb.*` module, a project template, examples and docs. You don't need the Tab5OS source.

Apps are Lua 5.4 packages: a folder with a `manifest.toml` and `.lua` files. The Tab5 loads them from `/sd/apps` on the SD card.

## Install

Needs Python 3.11 or newer.

```sh
uv tool install /path/to/tab5-sdk      # or: pipx install /path/to/tab5-sdk
tab5 --version
```

Once the SDK has a public home, the same command takes `git+https://…/tab5-sdk`.

For Lua syntax checks, also install Lua 5.4 (`brew install lua`, `apt install lua5.4`). For completion and type checking in your editor, install the Lua Language Server (the VS Code "Lua" extension by sumneko, or `lua-language-server` for Neovim/Zed).

## Your first app

```sh
tab5 new my-counter --id com.yourname.counter
cd my-counter
tab5 check
```

`tab5 new` writes:

| File | What it is |
|---|---|
| `manifest.toml` | id, name, version, API level, permissions, palette commands |
| `main.lua` | a small working app: a window, saved state, a self-check |
| `.luarc.json` | points your editor at `.tab5/types` |
| `.tab5/types/` | `tb.*` type definitions copied from the SDK (gitignored; any `tab5` command refreshes them after an SDK upgrade, or run `tab5 types`) |
| `.gitignore`, `.tab5ignore`, `README.md` | `.tab5ignore` lists files to leave out of the package |

## Run it on a Tab5

1. On the Tab5, open the command palette and choose **Developer: toggle Wi-Fi dev server**. The status bar shows a 6-digit code.
2. Pair once:
   ```sh
   tab5 pair 123456 --host tab5-xxxx.local
   ```
3. Run with live reload. Every save pushes the changed files and relaunches the app in about a quarter of a second:
   ```sh
   tab5 run --watch
   tab5 logs -f              # your print() output, prefixed [App name]
   tab5 repl                 # Lua inside the running app: inspect and change globals
   tab5 shot                 # screenshot to PNG
   tab5 test                 # run the app's selfcheck command; exits non-zero on FAIL
   ```

Apps you run this way go to `/sd/apps/<id>/`. `tab5 run` tells you if the Tab5 is loading a different copy of the same id, such as a built-in app or an older install.

## Ship it

```sh
tab5 keygen               # once: ~/.config/tab5/keys/developer.key. Back it up
tab5 check
tab5 pack                 # dist/<id>-<version>.tba
tab5 sign                 # dist/<id>-<version>.tba.sig
tab5 install              # copy both to the SD card, then App Manager > Install (Ctrl+I)
```

Keep your key. Updates to an app must be signed with the same key that signed the version users already have.

> **Current firmware:** Tab5OS devices so far trust only the first-party keys built into the firmware. A package signed with your own key installs as *unsigned*: App Manager asks the user before installing it. Devices will trust developer keys (pinned to the app id at first install) once the firmware supports it. Until then, signing still pays off: the app index and future firmware check it.

## Commands

| | |
|---|---|
| `tab5 new DIR [--id ID] [--name NAME]` | Create a project |
| `tab5 check [--strict]` | Manifest fields and limits, permissions, `require` targets, Lua syntax (needs `luac`) |
| `tab5 types` | Refresh `.tab5/types` |
| `tab5 pack [-o OUT]` | Build the `.tba` (zip, reproducible) |
| `tab5 sign [FILE] [--key NAME]`, `tab5 verify FILE [--pub HEX]` | Detached Ed25519 signature (`.tba.sig`) |
| `tab5 keygen [--name NAME]`, `tab5 pubkey` | Signing keys in `~/.config/tab5/keys/` |
| `tab5 pair CODE --host HOST` | Pair with a Tab5's dev server |
| `tab5 run [--watch]` | Push to `/sd/apps/<id>` (removing stale files) and launch |
| `tab5 test [--id ID]` | Run the `selfcheck` command and report its `SELFCHECK` lines |
| `tab5 logs [-f]`, `tab5 repl`, `tab5 eval ID CODE`, `tab5 stop` | Debug |
| `tab5 shot`, `tab5 info`, `tab5 apps` | Device state |
| `tab5 ls / cat / get / put / rm PATH` | Files on the Tab5 (`/sd/...`, `/data/...`) |
| `tab5 install [FILE]` | Copy a package to the SD card for App Manager |

`--host` or `$TAB5_HOST` picks a different Tab5. A pairing made with Tab5OS's own `tools/tbctl` is picked up too.

## Learn the API

- [docs/getting-started.md](docs/getting-started.md): how apps are structured, the lifecycle, permissions, self-checks.
- [docs/api-reference.md](docs/api-reference.md): every `tb.*` module.
- [examples/](examples/):
  - `hello`: the smallest app;
  - `svcdemo`: a headless service woken on a timer;
  - `bgwork`: running off screen;
  - `anim`: canvas animation and sprites.

  Run one with `tab5 run examples/hello`.
- The first-party apps (`tab5-app-*` repos: clock, camera, music, the hardware tools…) are complete, real-world examples.

## API levels

Each Tab5OS firmware supports one app API level. Put the lowest level your app needs in the manifest (`api = 2`). This SDK describes level 2: level 1 plus window `on_resize` / `size()` / `compact()`, `ui.image`, `ui.text{ellipsis}`, `field:set_placeholder`, choice-list dialogs, opening files with other apps (`tb.apps.open`, `[[handlers]]`, `on_command(id, arg)`) and the Home `icon` / `color` keys. The firmware doesn't check `api` yet (and has no `tb.sys.api()`), so on older firmware a level-2 call fails when it runs; keep `api = 1` and avoid those calls if you need to support it.

## For SDK maintainers

The types and the API reference come from Tab5OS. When the firmware's API changes, update them here, bump `API_LEVEL` in `src/tab5/__init__.py` and the version, then tag a release. See [MAINTAINERS.md](MAINTAINERS.md).
