# Plano

A terminal for iPhone and iPad. It runs Windows `.bat` scripts, Python 3.13 and Git on the device, with no server behind it.

The screen is split in two: a text editor on top and the terminal below, with a divider you can drag.

## What it does

- Shell with both Unix and DOS names for the basics: `ls`/`dir`, `cd`, `cat`/`type`, `cp`/`copy`, `mv`/`move`, `rm`/`del`, `mkdir`, `touch`, `set`, `env`. Variables expand as `%VAR%` or `$VAR`. Everything lives in a sandboxed folder inside the app's Documents.
- `.bat` / `.cmd` interpreter: `@echo off`, `rem` and `::`, `set`, labels with `goto`, `if exist`, `if "a"=="b"`, `if not`, `call`, `pause`, `cls`. Any other line goes to the shell.
- Python: CPython 3.13 embedded through the C API, using BeeWare's [python-apple-support](https://github.com/beeware/python-apple-support). `__main__` is kept between runs, and stdout and stderr show up in the terminal.
- Git through [SwiftGitX](https://github.com/ibrahimcetin/SwiftGitX) (libgit2): `clone`, `status`, `log`, `add`, `commit`, `branch`, `checkout`, `diff`, `init`, `remote`, `push`, `pull`, `fetch`. Clone, push, pull and fetch run off the main thread. HTTPS tokens are saved per host with `git credential set`.
- At launch it checks for jailbreak files, an attached debugger, injected dylibs and a modified bundle.

```
run hola.bat
python script.py
git clone https://github.com/user/repo
git credential set github.com user:token
git push
```

## Build

You need Xcode 15+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and `Python.xcframework` from the [python-apple-support releases](https://github.com/beeware/python-apple-support/releases), placed at `Python/Python.xcframework` (it is not in the repo).

```bash
git clone https://github.com/itzSecretProject/plano
cd plano
xcodegen generate
open Plano.xcodeproj
```

Swift packages resolve on the first build. Targets iOS 16.

## Files

```
Sources/
  Shell.swift             command parser
  BatchInterpreter.swift  .bat / .cmd runner
  PythonRunner.swift      CPython bridge
  GitRunner.swift         git commands
  FileSystem.swift        sandboxed file system
  SecurityGuard.swift     launch-time integrity checks
  Workspace.swift         app state
  ContentView.swift       split layout
  EditorPane.swift        editor
  TerminalPane.swift      terminal
  FileBrowser.swift       file picker
project.yml               XcodeGen config
```
