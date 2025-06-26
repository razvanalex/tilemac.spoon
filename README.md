# TileMac.spoon

## IPC

TileMac.spoon supports both Hammerspoon URL events and the `hs.ipc` command-line interface for external control.

### URL Event Usage

You can control TileMac from outside Hammerspoon using custom URLs:

- Enable:  `open "hammerspoon://tilemac?action=enable"`
- Disable: `open "hammerspoon://tilemac?action=disable"`
- Toggle:  `open "hammerspoon://tilemac?action=toggle"`
- Status:  `open "hammerspoon://tilemac?action=status"`

These URLs can be run from Terminal, scripts, or browser bookmarks.

### IPC Command-Line Usage

If you have `hs.ipc` installed, you can use the `hs` CLI to control TileMac:

- Enable:  `hs tilemac enable`
- Disable: `hs tilemac disable`
- Toggle:  `hs tilemac toggle`
- Status:  `hs tilemac status`

The CLI returns the current status or confirmation message.

### Requirements
- Hammerspoon with `hs.ipc` extension enabled (see Hammerspoon docs)
- TileMac.spoon loaded in your Hammerspoon config
