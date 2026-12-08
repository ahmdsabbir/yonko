# Contributing to yonko

Thanks for helping. yonko puts a look on top of someone's existing Hyprland
setup, so the bar for changes is: **it must never surprise the user, and
`uninstall.sh` must put their system back exactly as it was.** A PR is merged
only when it follows the rules below. If one doesn't fit your change, say so
in the PR and why: that's a conversation, not an automatic no.

## Before you start

1. **Open an issue first** for anything bigger than a fix: a new tool, a new
   package, or any change to the look (fonts, colors, spacing, bar layout).
   The look is deliberate (monochrome, text-only, small), so look changes
   are agreed before code is written.
2. **One change per PR.** A wallpaper feature, a Bluetooth tool and a font
   switch are three PRs. Unrelated cleanups go in their own PR too.
3. **Start from current `main`, and stay on it.** Rebase before asking for
   review. A PR with merge conflicts isn't reviewed.

## The user's system

4. **Ask before touching what the user already has.** Never uninstall,
   disable or replace a user's package, app, service or config without
   asking. Use the installer's existing choice (keep ours / keep yours /
   keep both, see `decide_job` in `install.sh`), not a new prompt of your own.
5. **Record every change, undo every change.** Anything the installer does
   to the system (package installed or removed, unit enabled or disabled,
   file or folder created, file moved aside, default app changed) is written
   to `~/.local/state/yonko/changes.log` with `record`, and `uninstall.sh`
   reverts it. If uninstall can't undo it, it doesn't go in.
6. **Extras are opt-in, and today's behavior stays the default.** A new
   optional feature (wallpapers, a second monitor tool...) is asked once,
   remembered in `~/.local/state/yonko/<name>`, and settable with a flag
   (`--name value`). The default answer keeps things as they are now. A run
   with no terminal, or with `--yes`, never turns on something new.
7. **Hyprland itself is never installed, removed or reconfigured** outside
   `hypr/.config/hypr`. Users bring their own Hyprland.

## Packages and downloads

8. **Prefer distro packages**, in every package list in `distros/`
   (`distros/ubuntu.txt`, `distros/fedora.txt`, ...): same feature on all
   of them, or say why not.
9. **Downloads are pinned and verified:** an exact version, and its sha256
   checked before anything is installed or run. No `curl | sh`, no "latest".
10. **No new background processes unless opt-in.** No polling scripts, no
    daemons that run whether or not the feature is used. Static Waybar
    modules over polling ones.

## Files

11. **Nothing edits the repo at runtime.** Scripts and menus write to
    `~/.local/state/yonko` or to generated files outside the repo (see
    `yonko-displays.lua`, `hyprpaper.conf`). A user's local edits block
    `yonko-update`, so the repo must stay clean on their machine.
12. **`user.lua` belongs to the user.** Never overwrite or edit it.
13. **Colors come from the theme**, never hardcoded: add to the palettes in
    `hypr/.config/hypr/themes/` and the templates `yonko-theme` renders, so
    light and dark both work.

## Conventions

14. **Scripts are `bin/.local/bin/yonko-<name>`**, with a header comment:
    what it does, `Usage:` lines, and what it needs. Bash or Python 3 only.
    `--help` prints the header.
15. **Keybinds:** pick a free one (check `modules/keybinds.lua`), and give it
    a description `"Category: what it does"` so it shows in the cheat sheet
    (`yonko-keys`). Pop-up windows get a float rule in `modules/rules.lua`.
16. **User-facing settings show up in the settings menu.** A new choice gets
    a row in `yonko-settings` and a `get` / `set` key. If you add an app
    alternative, update the app tables in both `install.sh` and
    `yonko-settings`.
17. **Rofi menus look like the others:** same `-theme-str`, a placeholder
    that says what to do, Back / Esc goes up a level.

## Docs and testing

18. **Update the README** in the same PR: keybinding table, scripts table,
    install steps / options, and a section if it's a new feature.
19. **Test, and say how.** At least:
    - `bash -n` on changed shell scripts (and `shellcheck` if you have it),
    - `Hyprland --verify-config` after config changes,
    - `./install.sh --dry-run`, then a real install **and** `./uninstall.sh`,
      checking the system is back as it was,
    - on Ubuntu and Fedora, or name the one you tested on.

    The PR description lists what you tested and on what.
20. **Clean commits:** clear messages saying what and why, your real name
    and email as author, no reformatting of lines you didn't change.
21. **Changelog:** add a line for anything users notice under
    `## Unreleased` in `CHANGELOG.md`. Don't change `VERSION`: the
    maintainer sets the version (and the `vX.Y.Z` tag) when releasing.
