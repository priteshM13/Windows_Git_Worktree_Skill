<#
.SYNOPSIS
  Remove a git worktree on Windows without deleting the real folders its junctions point at.

.DESCRIPTION
  Default is a dry run. It lists every junction under the worktree (with target and entry count),
  checks git status, and prints the steps. With -Apply it unlinks each junction (non-recursive),
  checks every target is intact, then runs `git worktree remove` without --force.
  -SelfTest builds a throwaway repo under $env:TEMP and checks the whole flow.
  Needs Windows (it makes junctions with cmd mklink), Windows PowerShell 5.1 or later, and git 2.28 or later (self-test uses git init -b). It imports no modules.

.EXAMPLE
  .\remove-worktree.ps1 -Path C:\work\myrepo-feature
  .\remove-worktree.ps1 -Path C:\work\myrepo-feature -Apply
  .\remove-worktree.ps1 -SelfTest
#>
[CmdletBinding()]
param(
  [string]$Path,
  [switch]$Apply,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

function Get-Junctions([string]$Root) {
  # Directory reparse points anywhere under $Root. Each is a junction or a symlink.
  # Get-ChildItem does not follow them, so it never walks into a real folder.
  $found = @()
  foreach ($item in (Get-ChildItem -LiteralPath $Root -Recurse -Force -Directory -ErrorAction SilentlyContinue)) {
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      $found += $item
    }
  }
  return $found
}

function Get-EntryCount([string]$Dir) {
  if (-not (Test-Path -LiteralPath $Dir)) { return -1 }
  return @(Get-ChildItem -LiteralPath $Dir -Recurse -Force -ErrorAction SilentlyContinue).Count
}

function Test-IsJunction([string]$P) {
  # Check 2 of 2 (check 1 is the ReparsePoint attribute in Get-Junctions).
  $item = Get-Item -LiteralPath $P -Force
  return ($item.LinkType -eq 'Junction')
}

function Remove-WorktreeSafely([string]$WtPath, [bool]$DoApply) {
  if (-not (Test-Path -LiteralPath $WtPath)) { throw "Path not found: $WtPath" }
  $WtPath = (Resolve-Path -LiteralPath $WtPath).Path.TrimEnd('\')
  Push-Location -LiteralPath $WtPath
  try {
    $status = @(git status --porcelain)
    $gitDir = (git rev-parse --git-dir)
    $commonDir = (git rev-parse --git-common-dir)
    $commonAbs = (Resolve-Path -LiteralPath $commonDir).Path   # resolved against the worktree
  } finally { Pop-Location }
  if ($gitDir -eq $commonDir) { throw "$WtPath is the main checkout, not a linked worktree. Refusing." }
  if ($status.Count -gt 0) {
    Write-Host "git status is NOT clean in $WtPath. Refusing:"
    $status | ForEach-Object { Write-Host "  $_" }
    throw 'Commit, stash or discard the changes first.'
  }
  Write-Host "git status: clean"

  $junctions = Get-Junctions $WtPath
  $plan = @()
  foreach ($j in $junctions) {
    if (-not (Test-IsJunction $j.FullName)) {
      throw "$($j.FullName) is a reparse point but not a junction (symlink?). Review it by hand."
    }
    $target = @($j.Target)[0]
    $count = Get-EntryCount $target
    Write-Host ("junction: {0} -> {1} (target entries: {2})" -f $j.FullName, $target, $count)
    $plan += [pscustomobject]@{ Link = $j.FullName; Target = $target; Count = $count }
  }
  if ($plan.Count -eq 0) { Write-Host 'No junctions found.' }

  Write-Host 'Steps:'
  foreach ($p in $plan) { Write-Host "  1. unlink (non-recursive): $($p.Link)" }
  Write-Host "  2. verify every target still exists with the same entry count"
  Write-Host "  3. git worktree remove `"$WtPath`"   (no --force)"
  if (-not $DoApply) { Write-Host 'Dry run. Add -Apply to do it.'; return }

  foreach ($p in $plan) {
    # Non-recursive: removes the link, never the target's files.
    [System.IO.Directory]::Delete($p.Link)
    Write-Host "unlinked: $($p.Link)"
  }
  foreach ($p in $plan) {
    $now = Get-EntryCount $p.Target
    if ($now -ne $p.Count) { throw "Target changed: $($p.Target) had $($p.Count) entries, now $now. Stop and investigate." }
  }
  Write-Host "targets intact: $($plan.Count)"
  $main = Split-Path -Parent $commonAbs
  Push-Location -LiteralPath $main
  try {
    git worktree remove $WtPath
    if ($LASTEXITCODE -ne 0) { throw 'git worktree remove failed (it refuses when files are left). Not forcing.' }
    git worktree prune
  } finally { Pop-Location }
  Write-Host "removed: $WtPath"
}

function Invoke-SelfTest {
  $root = Join-Path $env:TEMP ("wt-selftest-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
  $repo = Join-Path $root 'repo'
  $wt = Join-Path $root 'repo-feature'
  $real = Join-Path $root 'real_node_modules'
  New-Item -ItemType Directory -Path $repo, $real | Out-Null
  try {
    'a' | Set-Content (Join-Path $real 'a.txt')
    'b' | Set-Content (Join-Path $real 'b.txt')
    $before = Get-EntryCount $real
    Push-Location $repo
    try {
      git init -q -b main
      git config user.name selftest
      git config user.email selftest@example.invalid
      'x' | Set-Content readme.txt
      'node_modules/' | Set-Content .gitignore
      git add readme.txt .gitignore
      git commit -q -m init
      git worktree add -q -b feature $wt
    } finally { Pop-Location }
    cmd /c mklink /J "$wt\node_modules" "$real" | Out-Null
    if (-not (Test-Path -LiteralPath "$wt\node_modules\a.txt")) { throw 'self-test setup failed: junction does not work' }

    Remove-WorktreeSafely $wt $false          # dry run changes nothing
    if (-not (Test-Path -LiteralPath $wt)) { throw 'FAIL: dry run removed the worktree' }
    Remove-WorktreeSafely $wt $true

    if (Test-Path -LiteralPath $wt) { throw 'FAIL: worktree folder still exists' }
    if (-not (Test-Path -LiteralPath (Join-Path $real 'a.txt'))) { throw 'FAIL: target file a.txt is gone' }
    if ((Get-EntryCount $real) -ne $before) { throw 'FAIL: target entry count changed' }
    Write-Host 'OK: junction removed, target and its files intact, worktree removed.'
  } finally {
    # Clean up the throwaway folders: unlink any junction first, then delete.
    if (Test-Path -LiteralPath "$wt\node_modules") { [System.IO.Directory]::Delete("$wt\node_modules") }
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
  }
}

if ($SelfTest) { Invoke-SelfTest; exit 0 }
if (-not $Path) { Write-Host 'Usage: remove-worktree.ps1 -Path <worktree> [-Apply] | -SelfTest'; exit 2 }
Remove-WorktreeSafely $Path ([bool]$Apply)
