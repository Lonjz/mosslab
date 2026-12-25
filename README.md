# mosslab

Uninstall Mac apps completely. Dragging an app to the Trash leaves its caches, settings and background agents behind. mosslab finds them, shows why each one matched and moves everything to the Trash together.

It comes as a Mac app and a command line tool. Both use the same engine.

| Light | Dark |
|---|---|
| ![Scan results in light mode](docs/results-light.png) | ![Scan results in dark mode](docs/results-dark.png) |

## Install

You need macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`). You don't need Xcode.

```sh
scripts/build-app.sh
cp -R dist/mosslab.app /Applications/
```

To add the command line tool, open Settings in mosslab and click **Copy Install Command**. Paste it into Terminal. You can also run it yourself:

```sh
sudo mkdir -p /usr/local/bin
sudo ln -sf /Applications/mosslab.app/Contents/Helpers/mosslab /usr/local/bin/mosslab
```

## Settings

Click the gear next to the search box or press <kbd>⌘</kbd> <kbd>,</kbd>.

| Light | Dark |
|---|---|
| ![Settings in light mode](docs/settings-light.png) | ![Settings in dark mode](docs/settings-dark.png) |

| Setting | What it's for |
|---|---|
| Full Disk Access | Lets mosslab see every file and size |
| Finder | Moves files that need your password |
| Appearance | System, Light or Dark |
| Command line tool | Shows whether `mosslab` is installed for Terminal |
| Removal records | Opens the list of what was moved and where it came from |

Reopen mosslab after allowing Full Disk Access. The command line tool uses your terminal's access instead.

### Unknown sizes

A size shows as `unknown` when macOS won't let mosslab look inside a folder. A `+` means only part of it could be read. Full Disk Access should fix most of these.

## Command line

```sh
mosslab list                 # installed apps
mosslab scan fernwriter      # show leftovers and change nothing
mosslab remove fernwriter    # show leftovers and ask before moving them
```

Use an app's name, path or bundle ID. Put names with spaces in quotes.

| Option | Works with | What it does |
|---|---|---|
| `--json` | `list`, `scan` | Prints JSON for scripts |
| `--include-possible` | `remove` | Also removes possible matches not shared with other apps |
| `--yes` | `remove` | Skips the confirmation question |

## How matching works

Names alone are risky. `com.example.paint` is also the start of `com.example.paint2`, and apps from one company often share folders. mosslab sorts what it finds into two groups.

**Strong matches** are ticked for you:

| Label | Meaning |
|---|---|
| same bundle ID | Named after the app's bundle ID |
| starts with bundle ID | The bundle ID plus a suffix |
| app helper | Named after a helper inside the app |
| app group | A group container listed in the app's signature |
| background agent | Starts a program inside the app |

**Possible matches** are left unticked:

| Label | Meaning |
|---|---|
| same name | Only shares the app's name |
| shared with | Another installed app also uses it |

A file that fits another installed app better isn't listed. mosslab never touches Apple's apps and files or follows symbolic links.

## What happens when you remove an app

1. mosslab asks the app to quit. Nothing is removed if it's still open after 15 seconds.
2. The app's launch agents are unloaded.
3. The app moves to the Trash. Its other files are left alone if this fails.
4. The leftovers follow. A second scan looks for anything new.

Nothing is deleted permanently. Each removal saves a record in `~/Library/Application Support/mosslab/receipts`.

## Limits

- Leftovers with unrelated names are missed.
- System-wide background services can run until you restart.
- The app is signed only for local use. macOS may ask for permissions again after a rebuild.

## Development

```sh
swift run mosslab list            # command line tool
swift run MosslabApp              # app without packaging
swift test
swift format lint -r Sources Tests scripts Package.swift
scripts/make-icon.sh              # redraw the icon
```

| Folder | Contents |
|---|---|
| `Sources/MosslabCore` | Finding apps, matching files and removing them |
| `Sources/mosslab` | Command line tool |
| `Sources/MosslabApp` | SwiftUI app |

Tests use a fake Library and a fake Trash in a temporary folder. They never touch your real files.
