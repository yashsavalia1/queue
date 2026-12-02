# Queue

[![CI](https://github.com/yashsavalia1/queue/actions/workflows/ci.yml/badge.svg)](https://github.com/yashsavalia1/queue/actions/workflows/ci.yml)

A small native macOS todo app built around one idea: your tasks are a queue. The top task is what you're doing **now**, the next one is **next**, and you reorder by dragging. Statuses work like Linear's.

![Queue in dark mode](docs/screenshot.png)

## Features

- **One ordered queue.** The first task is tagged Now and the second Next. Drag rows, or use the keyboard, to change the order.
- **9 statuses:** Backlog, Todo, In Design, In Progress, In Review, Paused, Blocked, Done and Canceled. Done and Canceled tasks move to a collapsible Closed section.
- **Keyboard first.** Every action has a shortcut (see below).
- **Light and dark mode**, following your system setting.
- **Local and private.** Tasks are saved to a JSON file on your Mac. No account, no network, no dependencies.

## Install

Queue is built from source, which takes about a minute. You need macOS 13 or later and the Xcode command line tools.

```bash
xcode-select --install   # only if `swiftc --version` fails
git clone https://github.com/yashsavalia1/queue.git
cd queue
./build.sh
open ~/Applications/Queue.app
```

`build.sh` compiles the app, signs it for your machine and installs it to `~/Applications/Queue.app`. Run it again after pulling changes.

There is no prebuilt download yet. The app isn't notarized by Apple, so macOS would block a downloaded copy; building it yourself avoids that.

## Using it

| Key | What it does |
|---|---|
| `↵` in the add box | Add a task to the end of the queue |
| `⌘↵` in the add box | Add a task to the top |
| Drag, or `⌥↑` / `⌥↓` | Move a task up or down |
| `⇧⌥↑` / `⇧⌥↓` | Move a task to the top or bottom |
| `1`–`9` | Set the selected task's status |
| `S`, or click the status icon | Open the status menu |
| `↵`, or double-click | Rename |
| `⌘⌫`, or the × button | Delete |
| `↑` / `↓` | Move the selection |
| `N` or `/` | Jump to the add box |

| Key | Status | Stays in the queue? |
|---|---|---|
| 1 | Backlog | Yes |
| 2 | Todo | Yes |
| 3 | In Design | Yes |
| 4 | In Progress | Yes |
| 5 | In Review | Yes |
| 6 | Paused | Yes |
| 7 | Blocked | Yes |
| 8 | Done | No, moves to Closed |
| 9 | Canceled | No, moves to Closed |

A task moved back out of Closed goes to the end of the queue.

## Where your tasks live

Tasks are saved to `~/Library/Application Support/Queue/tasks.json` on every change. If that file is ever unreadable, Queue moves it aside as `tasks.corrupt-<timestamp>.json` and starts empty, rather than overwriting it.

## How it's built

The whole interface is one HTML file shown in a native macOS window. There is no framework and no build step for the UI.

| File | What it is |
|---|---|
| `index.html` | The entire UI: markup, styles and script. It also runs in a plain browser, saving to `localStorage`. |
| `main.swift` | The native window and menus. It passes saved tasks into the page and writes them back to disk. |
| `icon.swift` | Draws the app icon during the build. |
| `Info.plist` | App bundle metadata. |
| `build.sh` | Builds, signs and installs the app. |

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, how to work on the UI in a browser, and what to check before opening a pull request.

## License

[MIT](LICENSE)
