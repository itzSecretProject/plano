<div align="center">

<svg width="80" height="80" viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
  <rect width="80" height="80" rx="18" fill="#0d0d0d"/>
  <rect x="14" y="22" width="32" height="20" rx="3" fill="none" stroke="#00ff88" stroke-width="2"/>
  <line x1="14" y1="50" x2="46" y2="50" stroke="#00ff88" stroke-width="1.5"/>
  <text x="17" y="38" fill="#00ff88" font-family="monospace" font-size="9">_.bat</text>
  <text x="17" y="48" fill="#444" font-family="monospace" font-size="7">_.py</text>
  <rect x="14" y="54" width="52" height="14" rx="2" fill="#111"/>
  <text x="17" y="64" fill="#00ff88" font-family="monospace" font-size="8">$ git clone</text>
  <rect x="57" y="62" width="5" height="8" rx="1" fill="#00ff88" opacity="0.7"/>
</svg>

# Plano

**iOS terminal with real Python 3.13, .bat interpreter and Git — no server needed.**

[![Swift](https://img.shields.io/badge/Swift-5.9-orange?style=flat-square&logo=swift)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-16%2B-blue?style=flat-square&logo=apple)](https://developer.apple.com)
[![Python](https://img.shields.io/badge/Python-3.13-yellow?style=flat-square&logo=python)](https://python.org)
[![libgit2](https://img.shields.io/badge/libgit2-1.9.2-green?style=flat-square)](https://libgit2.org)

</div>

---

Plano is a native iOS app that brings a real terminal experience to iPhone and iPad. Run Windows `.bat` scripts, execute Python 3 code and clone GitHub repositories — all locally, no cloud, no subscription.

The layout is split: code editor on top, terminal on the bottom. Drag the divider to resize. Open a file, edit it, hit play. That's it.

---

## Features

**Shell**
- Unix + DOS command set: `ls`/`dir`, `cd`, `cat`/`type`, `cp`, `mv`, `rm`, `mkdir`, `touch`, `echo`, `set`, `env`
- Environment variables with `%VAR%` and `$VAR` expansion
- Sandboxed filesystem rooted at `/` (maps to `Documents/home`)

**.bat / .cmd interpreter**
- `@echo off/on`, `rem`, `::` comments, `set`, `echo`, `echo.`
- `:label` + `goto`, `if exist`, `if "a"=="b"`, `if not`
- `call`, `pause`, `cls` — delegates unknown commands to the shell

**Python 3.13 — CPython embedded**
- Full CPython 3.13 runtime via [python-apple-support](https://github.com/beeware/python-apple-support) (BeeWare)
- Standard library bundled in the app: `os`, `sys`, `json`, `re`, `math`, `datetime`, `pathlib`...
- Persistent `__main__` module between runs (REPL-style state)
- `stdout` / `stderr` captured line by line into the terminal

**Git — libgit2 1.9.2**
- `git clone` with real transfer progress (10% increments)
- `git status`, `git log`, `git add`, `git commit`, `git push`, `git pull`, `git fetch`
- `git branch`, `git checkout`, `git diff`, `git init`, `git remote`
- HTTPS credential store (UserDefaults, per-host)
- Async operations run off the main thread — no UI freeze during clone

**Editor**
- Syntax-aware monospaced editor
- New file templates for `.bat` and `.py`
- Unsaved changes indicator (orange dot)
- One tap to run the open file

---

## Tech stack

| | |
|---|---|
| Language | Swift 5.9 + SwiftUI |
| Python runtime | CPython 3.13 via python-apple-support (BeeWare) |
| Git | SwiftGitX → libgit2 1.9.2 |
| Project generation | XcodeGen |
| Minimum deployment | iOS 16.0 |

---

## Getting started

**Requirements**
- Xcode 15 or later
- `xcodegen` — `brew install xcodegen`
- The Python XCFramework — download from [python-apple-support releases](https://github.com/beeware/python-apple-support/releases) and place it at `Python/Python.xcframework`

```bash
git clone https://github.com/itzSecretProject/plano
cd plano
xcodegen generate
open Plano.xcodeproj
```

Select a simulator or connected device, press **Run**. Xcode resolves SwiftGitX and libgit2 automatically via SPM.

---

## Usage

```
$ help                         show all commands
$ run hola.bat                 execute a .bat script
$ python script.py             run a Python file
$ git clone https://github.com/user/repo
$ git add . && git commit -m "init"
$ git credential set github.com user:token
$ git push
```

---

## Project structure

```
Sources/
  PlanoApp.swift          app entry point
  FileSystem.swift        sandboxed virtual filesystem
  Shell.swift             command interpreter
  BatchInterpreter.swift  .bat/.cmd execution engine
  PythonRunner.swift      CPython 3.13 bridge (C API)
  GitRunner.swift         libgit2 wrapper via SwiftGitX
  Workspace.swift         app state / view model
  ContentView.swift       split-panel layout
  EditorPane.swift        top editor panel
  TerminalPane.swift      bottom terminal panel
  FileBrowser.swift       file browser sheet
Python/
  Python.xcframework      CPython 3.13 (arm64 + simulator)
project.yml               XcodeGen configuration
```

---

Built by [itzSecretProject](https://github.com/itzSecretProject)
