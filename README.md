# Windows Git Worktree Skill

An agent skill for git worktrees on Windows. It helps you run work in parallel without wiping your files.

Worktrees let several agents or tasks work on one repository at the same time. On Windows, people share `node_modules` between worktrees with directory junctions. That is fast. It is also risky: a normal recursive delete can follow the junction and delete the real files. This skill teaches the safe way to set up, run and remove worktrees. It includes a PowerShell script that removes a worktree safely.

## Who it is for

- AI agents (Claude Code and others) that work in parallel on Windows.
- Developers who use `git worktree` on Windows.

## What it covers

- Create a worktree and share heavy folders with junctions. Also, when not to share.
- Give each worktree its own ports and its own scratch database.
- Remove a worktree safely. This is the core of the skill.
- CRLF, long paths, leftover node processes and file locks.

## Install

### With npx skills

```bash
npx skills add priteshM13/Windows_Git_Worktree_Skill
```

Update later with `npx skills update`.

### As a Claude Code plugin

```
/plugin marketplace add priteshM13/Windows_Git_Worktree_Skill
/plugin install windows-git-worktree@windows-git-worktree-skill
```

### By cloning

```bash
git clone https://github.com/priteshM13/Windows_Git_Worktree_Skill
cp -r Windows_Git_Worktree_Skill/skills/windows-git-worktree ~/.claude/skills/
```

## Use it

Ask in your own words. For example:

- "Create a worktree for this fix and share node_modules."
- "Run tests in three worktrees at once."
- "Remove the worktree for the merged branch."

The agent follows the rules in `skills/windows-git-worktree/SKILL.md`. For removal it unlinks each junction first and checks that the real folders are intact.

## The removal script

`skills/windows-git-worktree/scripts/remove-worktree.ps1` works in Windows PowerShell 5.1 and needs only git.

```powershell
.\skills\windows-git-worktree\scripts\remove-worktree.ps1 -Path C:\work\myrepo-feature          # dry run
.\skills\windows-git-worktree\scripts\remove-worktree.ps1 -Path C:\work\myrepo-feature -Apply   # remove
.\skills\windows-git-worktree\scripts\remove-worktree.ps1 -SelfTest                             # test on a throwaway repo
```

The dry run is the default. It lists each junction with its target, shows the git status result and prints the steps. With `-Apply` it unlinks the junctions without recursion, checks that every target keeps the same number of entries, then runs `git worktree remove` without `--force`. It refuses to run when `git status` is not clean.

The self-test builds a repo, a worktree and a junction in your temp folder. It removes the worktree and checks that the junction target and its files still exist. It prints `OK` when it passes.

## What is in this repository

| Path | What it holds |
|---|---|
| `skills/windows-git-worktree/SKILL.md` | The skill: rules, create, run, remove |
| `skills/windows-git-worktree/references/pitfalls.md` | Why junction deletes are risky, and other Windows problems |
| `skills/windows-git-worktree/references/checklist.md` | Checklists for create and remove |
| `skills/windows-git-worktree/examples/session.md` | An example session with invented names |
| `skills/windows-git-worktree/scripts/remove-worktree.ps1` | The safe removal script |

## Licence

MIT. See [LICENSE](LICENSE).

## Contribute

Open an issue or a pull request. Please:

- keep examples generic
- test script changes with `-SelfTest` in Windows PowerShell 5.1
- never add a step that deletes recursively before it unlinks the junctions
