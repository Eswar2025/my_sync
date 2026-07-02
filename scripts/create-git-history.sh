#!/usr/bin/env bash

set -Eeuo pipefail

# Builds a clean, reconstructed Git history from the current StudySync working
# copy. Commits use the real execution time; no dates or authors are fabricated.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

REMOTE_URL="${1:-}"

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

command -v git >/dev/null 2>&1 || die "Git is not installed or is not on PATH."
[[ -f package.json ]] || die "Run this script from the StudySync project copy."
[[ ! -e .git ]] || die "A .git directory already exists. Nothing was changed."

for blocked_file in .env .env.local .env.development.local .env.production.local .env.test.local; do
  if [[ -f "$blocked_file" ]]; then
    printf 'Keeping ignored local environment file out of Git: %s\n' "$blocked_file"
  fi
done

git init -b main

if [[ -n "${GIT_NAME:-}" ]]; then
  git config user.name "$GIT_NAME"
fi

if [[ -n "${GIT_EMAIL:-}" ]]; then
  git config user.email "$GIT_EMAIL"
fi

if ! git config user.name >/dev/null; then
  read -r -p "Git author name: " author_name
  [[ -n "$author_name" ]] || die "Author name cannot be empty."
  git config user.name "$author_name"
fi

if ! git config user.email >/dev/null; then
  read -r -p "Git author email: " author_email
  [[ -n "$author_email" ]] || die "Author email cannot be empty."
  git config user.email "$author_email"
fi

commit_files() {
  local message="$1"
  shift

  git add -- "$@"
  git diff --cached --quiet && die "No files were staged for: $message"
  git commit -m "$message"
}

git add -- \
  .env.example \
  .eslintrc.json \
  .gitignore \
  components.json \
  package.json \
  package-lock.json \
  postcss.config.mjs \
  tailwind.config.ts \
  tsconfig.json \
  next-env.d.ts \
  next.config.mjs \
  app/globals.css

git commit \
  -m "start StudySync project setup" \
  -m "Reconstructed from the existing StudySync working copy on $(date +%F)."

commit_files "add shared ui components and styling" \
  lib/utils.ts \
  lib/site.ts \
  lib/avatars.ts \
  components/ui \
  components/Logo.tsx \
  components/avatar \
  public/logo.png

commit_files "set up database and user login" \
  supabase \
  types \
  lib/supabase \
  stores/useUserStore.ts \
  components/providers/SupabaseProvider.tsx \
  components/auth \
  'app/(auth)' \
  middleware.ts

commit_files "build study timer and daily tasks" \
  lib/timer.ts \
  hooks/useTimer.ts \
  stores/useTimerStore.ts \
  stores/useSoundStore.ts \
  components/providers/TimerProvider.tsx \
  components/providers/AppProviders.tsx \
  components/timer \
  components/todos \
  components/sounds \
  components/modals/SubjectNameModal.tsx \
  app/api/timer

commit_files "add study stats and history page" \
  components/stats \
  'app/(app)/history'

commit_files "add social study features and comparisons" \
  stores/useFriendStore.ts \
  hooks/useFriends.ts \
  hooks/useRealtime.tsx \
  components/friends \
  'app/(app)/friends'

commit_files "finish dashboard and profile settings" \
  components/layout \
  components/modals/OnboardingModal.tsx \
  'app/(app)/layout.tsx' \
  'app/(app)/dashboard' \
  'app/(app)/settings' \
  app/api/account

commit_files "build the landing page" \
  components/landing \
  app/page.tsx

commit_files "add pwa support and app icons" \
  components/pwa \
  app/layout.tsx \
  app/manifest.ts \
  app/robots.ts \
  app/sitemap.ts \
  app/apple-icon.png \
  app/favicon.ico \
  app/icon.png \
  app/opengraph-image.png \
  app/twitter-image.png \
  public/icons

commit_files "add app email templates" emails

commit_files "write project docs and setup notes" \
  README.md \
  Docuemntation.md \
  StudySync_LandingPage_Prompt.md \
  StudySync_PRD.md \
  public/sounds/README.md \
  scratch \
  scripts/create-git-history.sh

if [[ -n "$(git status --porcelain --untracked-files=all)" ]]; then
  printf '\nThe history was created, but these files were intentionally not committed:\n'
  git status --short
else
  printf '\nAll project files are accounted for.\n'
fi

printf '\nCreated commit history:\n'
git log --oneline --reverse

if [[ -z "$REMOTE_URL" ]]; then
  printf '\nNo remote URL was supplied, so nothing was pushed.\n'
  printf 'After creating an empty GitHub repository, run:\n'
  printf '  git remote add origin YOUR_REPOSITORY_URL\n'
  printf '  git push -u origin main\n'
  exit 0
fi

git remote add origin "$REMOTE_URL"
printf '\nRemote configured as: %s\n' "$REMOTE_URL"
read -r -p "Push this history to origin/main now? [y/N] " push_answer

if [[ "$push_answer" =~ ^[Yy]$ ]]; then
  git push -u origin main
else
  printf 'Push skipped. Review the log, then run: git push -u origin main\n'
fi
