# CmdShift

A lightweight macOS menu bar utility that switches your input source (language) when you press and release **Left Command + Left Shift**.

## Features
- Detects a clean **Command + Left Shift** press-and-release chord without interfering with `Cmd+Shift+<key>` shortcuts, mouse clicks, or other modifiers.
- Switches macOS keyboard input sources directly via `TISSelectInputSource` (with synthetic `Control + Space` fallback).
- Menu bar status indicator, **Enabled** toggle, **Launch at Login** (`SMAppService.mainApp`), and **Test Language Switch** action.

## Installation (Release Package)
1. Download or copy `build/CmdShift.app` (or unzip `build/CmdShift-1.0.0.zip`) into `/Applications/`.
2. Open `/Applications/CmdShift.app`.
3. Grant **Accessibility** and **Input Monitoring** permissions in **System Settings → Privacy & Security**.
4. Optionally enable **Launch at Login** from the menu bar icon.

## Build & Test from Source
```bash
swift test
./build.sh
```
This outputs `build/CmdShift.app`.
