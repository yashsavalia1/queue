# Contributing to Queue

Thanks for helping out. Bug fixes, polish and new features are all welcome.

## Before you start

- **Small fixes:** open a pull request directly.
- **New features or bigger changes:** open an issue first so we can agree on the approach before you spend time on it.
- Please follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Setup

You need macOS 13 or later and the Xcode command line tools (`xcode-select --install`).

```bash
git clone https://github.com/<you>/queue.git
cd queue
./build.sh
open ~/Applications/Queue.app
```

`build.sh` puts the built app in `build/` and also installs it to `~/Applications`.

## Working on the UI

Almost everything lives in `index.html`. You don't need to rebuild the app to try UI changes: open the file in a browser and reload after each edit.

```bash
open -a Safari index.html
```

Safari is closest to the app, since both use WebKit. In a browser, tasks are saved to `localStorage` instead of the app's data file, so your real tasks are safe. Run `./build.sh` at the end to check the change in the real app.

## Where things are

- **Statuses:** the `STATUSES` list, the `--<status>` colors at the top of the CSS (light and dark), and the `SHAPES` icons, all in `index.html`.
- **Drag and drop:** the `dragstart`, `dragover` and `dragend` handlers and `flip()` in `index.html`.
- **Keyboard shortcuts:** the `keydown` handlers near the end of `index.html`.
- **Window, menus and saving to disk:** `main.swift`.

### Adding a status

1. Add `{ id, label }` to `STATUSES`. Its position sets its place in the menu and its number key.
2. Add a `--<id>` color in both the light and the dark `:root` blocks.
3. Add its icon to `SHAPES`.
4. If tasks with this status should leave the queue, add its id to `CLOSED`.

There are already 9 statuses on keys `1`–`9`, so a 10th also needs a change to the number-key handling. Never rename an existing status id: saved tasks refer to it.

## Before opening a pull request

- `./build.sh` finishes without errors.
- The page script has no syntax errors:

  ```bash
  sed -n '/<script>/,/<\/script>/p' index.html | sed '1d;$d' > /tmp/page.js && node --check /tmp/page.js
  ```

- You tried the change in the app, in both light and dark mode.
- If you touched ordering, you tried both dragging and the `⌥↑` / `⌥↓` shortcuts.

CI runs the same build and syntax check on every pull request.

## Style

- **No dependencies.** Plain HTML, CSS and JavaScript in `index.html`, plain AppKit and WebKit in Swift.
- Keep the UI in one file unless there's a strong reason to split it.
- Keep comments short and explain why, not what.
- Write commit messages in the imperative, for example "Add a Paused status".

## Reporting bugs

Use the bug report template. Include your macOS version, the steps to reproduce, and what you expected to happen.
