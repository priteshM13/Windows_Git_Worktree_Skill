# Checklists

## Before you create a worktree

- [ ] The path is short and outside the main checkout.
- [ ] `core.longpaths` is true.
- [ ] `.gitattributes` sets `* text=auto eol=lf`.
- [ ] You know which folders you will junction, and that the branch does not change them.
- [ ] You picked a port and, if you run tests, a scratch database port.

## Before you remove a worktree

- [ ] I recorded entry counts of every real shared folder.
- [ ] I listed every junction in the worktree.
- [ ] Each junction passed two checks (`dir /AL` and `LinkType`).
- [ ] `git status --porcelain` is empty.
- [ ] The branch is merged (or I chose to drop it, and said so).
- [ ] I unlinked each junction without `/s` and without recursion.
- [ ] I recounted. The counts match.
- [ ] I ran `git worktree remove` without `--force`.
- [ ] I ran `git worktree prune`.
- [ ] I stopped the servers and databases I started, by process id.

## Never

- `rm -rf`, `rmdir /s`, `Remove-Item -Recurse` or Explorer on a junction, or on a folder that holds one.
- `git worktree remove --force` to skip an error.
- Two parallel test runs on one database.
