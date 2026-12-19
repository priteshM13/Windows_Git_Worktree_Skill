# Windows pitfalls

## Why a junction delete is dangerous

A junction is a folder that points at another folder. Tools disagree about what a delete does to it.

| Action | What happens |
|---|---|
| `rmdir <junction>` (no `/s`) | Removes the link only. Safe. |
| `[System.IO.Directory]::Delete(<junction>)` | Removes the link only. Safe. |
| `rmdir /s /q <junction>` | Can delete the real files, depending on the Windows version and the tool. |
| `rm -rf`, `Remove-Item -Recurse` | Can follow the link and delete the real files. |
| File Explorer delete | Can delete the real files. |
| Any recursive delete of a parent folder | Reaches the junction inside it. Same risk. |

You cannot know which tool version is safe. So never rely on it. Unlink first, always.

## Tell a junction from a folder

- `cmd //c "dir /AL /B <dir>"` lists only reparse points (junctions and symlinks) in `<dir>`. `dir` marks them `<JUNCTION>` or `<SYMLINKD>`.
- `(Get-Item -Force <path>).LinkType` prints `Junction`, `SymbolicLink` or nothing.
- `(Get-Item -Force <path>).Target` prints where it points.
- In Git Bash, `find <dir> -type l` finds them. It may not list every junction on older Git for Windows, so use the other checks too.

A symlink (`SymbolicLink`) needs the same care. The script stops when it finds one, so you can decide by hand.

## Git Bash and cmd

- Git Bash rewrites arguments that start with `/`. Call cmd as `cmd //c "..."`.
- Quote every Windows path. Use backslashes inside the quoted cmd string.
- Heredocs and backslashes can change in transit. When a command gets long, write a `.ps1` file and run it.

## Entry counts

Count with `(Get-ChildItem -LiteralPath <dir> -Recurse -Force).Count` before and after. A shared `node_modules` has tens of thousands of entries. Counting takes a few seconds. It is cheap next to a reinstall.

## CRLF and LF

Windows editors often write CRLF. Put this in `.gitattributes`:

```
* text=auto eol=lf
```

Git then stores LF. A working file that a tool rewrote with CRLF can still show as modified with an empty `git diff --ignore-cr-at-eol`. Leave such files out of the commit, or run your formatter to rewrite them.

## Long paths

Windows limits paths to 260 characters unless long paths are on. Run `git config core.longpaths true`. Put worktrees in a short folder such as `C:\work`. Deep `node_modules` trees are the usual cause.

## Processes that stay alive

Stopping a task in a terminal or an agent tool often stops the `npm` wrapper only. The `node` child keeps running and holds ports and files.

```powershell
Get-NetTCPConnection -LocalPort 3002 -State Listen | Select-Object OwningProcess
Stop-Process -Id <pid>
```

If `Get-NetTCPConnection` shows nothing, try `curl http://localhost:3002`. Stop only processes you started.

## File locks

`git worktree remove` fails when a process has a file open: an editor, a terminal whose current folder is inside the worktree, a test runner, a virus scanner. Close or `cd` out. Do not use `--force` to get around it.

## Scratch database on Windows

- Use `initdb -E UTF8 --locale=C`. The Windows default code page (WIN1252) cannot store some characters. Tests then fail for no real reason.
- One cluster per agent, on its own port. Do not share the folder.
- Stop it with `pg_ctl stop` and delete the data folder when done.
- Connection strings: use the port you chose, never the default 5432 of a real server.

## When a worktree will not remove

1. Is `git status` clean in it? Commit, stash or discard first.
2. Is a process using it? Close it.
3. Does it hold untracked files that git refuses to drop (`contains modified or untracked files`)? Read the list. Do not force.
4. The folder is gone but git still lists it? `git worktree prune`.
