#!/usr/bin/env bash
# Creates the private GitHub repo "ALabFailureAnalysis" and pushes this folder.
# Run from inside this folder. Requires git, and either the GitHub CLI (gh) logged in,
# or an empty repo already created on github.com.
set -e
REPO="ALabFailureAnalysis"

git init
git add .
echo "Files to be committed (check there is no data):"
git status --short
git commit -m "Machine failure analysis: SQL (Notebook 01), notebook (Notebook 02) and report"
git branch -M main

if command -v gh >/dev/null 2>&1; then
  gh repo create "$REPO" --private --source=. --remote=origin --push
else
  echo
  echo "GitHub CLI not found. Create an empty private repo named $REPO on github.com, then run:"
  echo "  git remote add origin https://github.com/vrnv1v2/$REPO.git"
  echo "  git push -u origin main"
fi
