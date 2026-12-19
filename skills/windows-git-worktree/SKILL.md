---
name: windows-git-worktree
description: "Use when you create, run parallel work in, or remove git worktrees on Windows, especially when you share node_modules or other heavy folders with directory junctions, run several agents or dev servers side by side, or are about to delete a worktree or a folder that may hold a junction. Covers junction setup, per-worktree ports and scratch databases, safe removal (a wrong delete can wipe the real shared files), CRLF, long paths and file locks. Not for Linux or macOS, where symlinks and rm behave differently."
license: MIT
metadata:
  version: 0.1.0
---

# Git worktrees on Windows

A git worktree is a second working folder for the same repository. You use it to run work in parallel: one branch per agent or per task. On Windows, two things go wrong. Heavy folders such as `node_modules` take minutes to install in each worktree. And a junction you use to share them can make a delete destroy the real files.

This skill gives you a safe way to do both.

## When to use this skill

- You create a worktree for a task or an agent.
- You want several worktrees to run at the same time (tests, dev servers, databases).
- You are about to remove a worktree, or delete any folder that may contain a junction.

## Rules you must follow

1. **Never delete a junction, or a folder that holds one, with a recursive delete.** `rmdir /s`, `rm -rf`, `Remove-Item -Recurse` and Explorer can follow the junction and delete the real files. Unlink first. See "Remove a worktree safely".
2. **Two independent checks before any delete**, then recount afterwards.
3. **Never use `git worktree remove --force`** to get past an error. Find out why it failed.
4. **Stop the services you started** (by process id), and only those.

## Create a worktree

```bash
git worktree add ../myrepo-feature -b feature/short-name
```

Keep worktrees next to the main checkout, with short paths. Run `git config core.longpaths true` once.

### Share heavy folders with junctions

A junction is a directory link. It costs nothing and needs no admin rights (a symlink does).

```bash
# From Git Bash. Quote every Windows path. Use // so Git Bash does not rewrite /c.
cmd //c "mklink /J C:\work\myrepo-feature\node_modules C:\work\myrepo\node_modules"
```

In PowerShell: `cmd /c mklink /J "<link>" "<target>"`.

Junction the folders that are slow to rebuild and read-only in practice: `node_modules`, a generated client, a build cache.

**Do not share when the branch changes what the folder holds.** If the branch edits the lockfile, adds a dependency, or changes the schema or code that generates a client, install for real in that worktree. A shared folder would change the main checkout too.

## Run worktrees side by side

Each worktree needs its own:

- **Ports.** Give each dev server a different port, for example 3001, 3002, 3003. Set it by environment variable, not by editing a tracked file.
- **Database.** Parallel test runs that share one database wipe each other's data. Give each agent a scratch database cluster on its own port. For PostgreSQL:

```bash
initdb -D C:/scratch/pg-agent1 -U postgres -E UTF8 --locale=C
pg_ctl -D C:/scratch/pg-agent1 -o "-p 55501" -l C:/scratch/pg-agent1.log start
# run the tests with the connection string that uses port 55501
pg_ctl -D C:/scratch/pg-agent1 stop
```

Always set `-E UTF8`. On Windows, the default code page can be WIN1252. That gives false test failures with accented or emoji text. Stop the cluster when you finish, and delete its folder.

- **Log and output folders**, if your tools write to a fixed path.

## Remove a worktree safely

This is the part that matters. Do the steps in order.

1. **Count the real folders.** For each shared folder in the main checkout, record the entry count (`(Get-ChildItem <dir> -Recurse -Force).Count`).
2. **Find every junction** in the worktree:
   - `cmd //c "dir /AL /S /B C:\work\myrepo-feature"`, or
   - `find /c/work/myrepo-feature -type l` in Git Bash.
3. **Confirm each one with two independent checks.**
   - `dir /AL` lists it as `<JUNCTION>`.
   - `(Get-Item -Force <path>).LinkType -eq 'Junction'` in PowerShell.
   If the two disagree, stop and look.
4. **Check the state.** `git status --porcelain` prints nothing, and the branch is merged (`git branch --merged main`).
5. **Unlink each junction without recursion.**
   - `cmd //c "rmdir C:\work\myrepo-feature\node_modules"` (no `/s`), or
   - `[System.IO.Directory]::Delete('<path>')` in PowerShell.
6. **Recount the real folders.** The counts must equal step 1. If not, stop.
7. `git worktree remove C:\work\myrepo-feature` (no `--force`).
8. `git worktree prune`, then `git branch -d feature/short-name`.

`scripts/remove-worktree.ps1` does steps 2 to 8 for you:

```powershell
.\scripts\remove-worktree.ps1 -Path C:\work\myrepo-feature          # dry run
.\scripts\remove-worktree.ps1 -Path C:\work\myrepo-feature -Apply   # do it
.\scripts\remove-worktree.ps1 -SelfTest                             # prove it on a throwaway repo
```

It refuses if `git status` is not clean. Read the dry run output before you use `-Apply`.

## Other Windows problems

See `references/pitfalls.md` for detail.

- **CRLF and LF.** Add `.gitattributes` with `* text=auto eol=lf`. Without it, tools that write CRLF make files look modified.
- **Long paths.** `git config core.longpaths true`. Keep worktree paths short.
- **A stopped npm task leaves node running.** Stopping the task does not stop its child. Find the process id and stop that.
- **File locks.** An editor, a virus scanner or a running node process can lock a file and make `git worktree remove` fail. Close it. Do not force.

## Output format

When you report, say which worktrees you created or removed, which junctions you found, the two checks for each, and the before and after entry counts.
