## What and why

<!-- One change per PR. Link the issue if there is one (required for new
tools, new packages and look changes). -->

## Tested on

<!-- Ubuntu / Fedora version, Hyprland version, and what you ran. -->

## Checklist

See [CONTRIBUTING.md](../CONTRIBUTING.md) for the full rules.

- [ ] Based on current `main`, no merge conflicts
- [ ] One change only (no unrelated cleanups)
- [ ] Nothing of the user's is removed, disabled or replaced without asking
- [ ] Every system change is recorded and undone by `uninstall.sh` (tested)
- [ ] New features are opt-in; the default keeps today's behavior
- [ ] Downloads (if any) are pinned and sha256-checked
- [ ] Nothing writes to the repo at runtime; `user.lua` untouched
- [ ] Colors from the theme, not hardcoded
- [ ] Scripts named `yonko-*` with a `Usage:` header; keybinds described
- [ ] New settings appear in `yonko-settings`
- [ ] README updated
- [ ] `CHANGELOG.md`: a line under "Unreleased" (don't change `VERSION`)
- [ ] `bash -n` / `Hyprland --verify-config` / `./install.sh --dry-run` pass
