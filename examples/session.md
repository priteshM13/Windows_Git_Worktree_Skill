# Example session

All names are invented. The main checkout is `C:\work\shop`. The task is a branch called `fix/cart-total`.

## Create

```bash
cd /c/work/shop
git worktree add ../shop-cart -b fix/cart-total
cmd //c "mklink /J C:\work\shop-cart\node_modules C:\work\shop\node_modules"
```

The branch changes no dependency, so sharing `node_modules` is safe.

## Run with its own port and database

```bash
initdb -D C:/scratch/pg-cart -U postgres -E UTF8 --locale=C
pg_ctl -D C:/scratch/pg-cart -o "-p 55501" -l C:/scratch/pg-cart.log start
cd /c/work/shop-cart
PORT=3002 DATABASE_URL=postgresql://postgres@localhost:55501/shop_test npm test
pg_ctl -D C:/scratch/pg-cart stop
```

## Remove

After the pull request merges:

```powershell
# 1. Count the real folder
(Get-ChildItem C:\work\shop\node_modules -Recurse -Force).Count     # 41218

# 2. Dry run
.\scripts\remove-worktree.ps1 -Path C:\work\shop-cart
# junction: C:\work\shop-cart\node_modules -> C:\work\shop\node_modules (target entries: 41218)
# Dry run. Add -Apply to do it.

# 3. Apply
.\scripts\remove-worktree.ps1 -Path C:\work\shop-cart -Apply
# targets intact: 1
# removed: C:\work\shop-cart

# 4. Recount, then delete the branch
(Get-ChildItem C:\work\shop\node_modules -Recurse -Force).Count     # 41218
git branch -d fix/cart-total
```

## A refusal

```
git status is NOT clean in C:\work\shop-cart. Refusing:
   M src\cart.js
Commit, stash or discard the changes first.
```

Fix the cause. Do not add a force flag.
