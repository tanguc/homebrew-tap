# tanguc/tap

Homebrew formulas for [ay](#ay) and [monphare](https://github.com/tanguc/monphare) (`brew install tanguc/tap/monphare`).

## ay

[ay](https://github.com/tanguc/ay) starts Claude Code on the AI account you name. It runs on macOS only.

```sh
brew install tanguc/tap/ay
ay login
```

The first `ay login` runs the [AyStack installer](https://github.com/tanguc/ay-shipyard). It asks which account to sign in to, puts `ay`, the gateway it needs (a background service) and the menu bar app ay-bar into your home folder and Applications. After that `ay` is the normal command. It updates itself, so `brew upgrade` changes nothing in a finished setup.

Options of the [installer](https://github.com/tanguc/ay-shipyard/blob/main/docs/options.md) go on a plain first `ay`:

- `ay --no-telemetry`: the installer sends install statistics, which are stored with your IP address. This turns them off, and the error reports of `ay` too. [Every field](https://github.com/tanguc/ay-shipyard#telemetry) is listed there.
- `ay --ask-permissions`: without it, `ay` starts Claude Code with its permission prompts off, so it runs commands and edits files without asking you.
- `ay --dry-run` shows what would happen and changes nothing.

In a script, without a terminal, `ay` doesn't set anything up. It prints the command to use there and exits with 3.

To remove it, run `ay uninstall` first. `brew uninstall` on its own takes away only the launcher:

```sh
ay uninstall
brew uninstall ay
```

`ay uninstall` keeps your settings and sign-ins, `ay uninstall --purge` deletes them too.

### Checks

`.github/scripts/check-ay.sh` runs `brew style`, `brew audit`, `brew test` and the launcher tests, and CI runs it on every change. A daily workflow takes new installer releases into the formula. If you change the launcher and not the version, add a `revision` to the formula, or nobody gets the change.
