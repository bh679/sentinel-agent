#!/usr/bin/env bash
# fetch-data.sh — The Sentinel data collector
# Gathers Claude Code session data (local) and GitHub activity (API)
# Outputs:
#   /tmp/sentinel-sessions.json — local session inventory
#   /tmp/sentinel-github.json  — GitHub repo activity

set -euo pipefail

CONSUMERS_FILE="${GITHUB_WORKSPACE:-$(pwd)}/consumers.json"
SESSIONS_OUT="/tmp/sentinel-sessions.json"
GITHUB_OUT="/tmp/sentinel-github.json"

###############################################################################
# 1. Local Claude Code sessions
###############################################################################
# In GitHub Actions, ~/.claude/projects/ won't exist — sessions data would
# need to be pushed to this repo or fetched from an artifact.
# Locally (workflow_dispatch or manual run), scan the real directory.

CLAUDE_PROJECTS_DIR="$HOME/.claude/projects"

echo "=== Scanning local Claude Code sessions ==="

if [ -d "$CLAUDE_PROJECTS_DIR" ]; then
  # Build a JSON array of session directories
  sessions="[]"
  for project_dir in "$CLAUDE_PROJECTS_DIR"/*/; do
    [ -d "$project_dir" ] || continue
    project_name=$(basename "$project_dir")

    for session_dir in "$project_dir"*/; do
      [ -d "$session_dir" ] || continue
      session_id=$(basename "$session_dir")

      # Read session title if available
      title=""
      if [ -f "$session_dir/.title" ]; then
        title=$(cat "$session_dir/.title" 2>/dev/null || echo "")
      fi

      # Get last modified time
      last_modified=$(stat -f "%Sm" -t "%Y-%m-%dT%H:%M:%S" "$session_dir" 2>/dev/null || \
                      stat -c "%y" "$session_dir" 2>/dev/null | cut -d. -f1 || echo "unknown")

      # Check for worktree
      worktree=""
      if [ -f "$session_dir/.worktree" ]; then
        worktree=$(cat "$session_dir/.worktree" 2>/dev/null || echo "")
      fi

      sessions=$(echo "$sessions" | jq --arg sid "$session_id" \
        --arg pname "$project_name" \
        --arg title "$title" \
        --arg lm "$last_modified" \
        --arg wt "$worktree" \
        '. + [{
          "session_id": $sid,
          "project_dir": $pname,
          "title": $title,
          "last_modified": $lm,
          "worktree": (if $wt == "" then null else $wt end)
        }]')
    done
  done

  echo "$sessions" | jq '.' > "$SESSIONS_OUT"
  echo "Found $(echo "$sessions" | jq length) sessions"
else
  echo "No local Claude projects directory found — writing empty sessions"
  echo "[]" > "$SESSIONS_OUT"
fi

###############################################################################
# 2. GitHub activity across monitored repos
###############################################################################

echo "=== Fetching GitHub activity ==="

repos=$(jq -r '.[].repo' "$CONSUMERS_FILE")
github_data="[]"

for repo in $repos; do
  echo "  Fetching: $repo"

  # Recent commits (last 7 days)
  recent_commits=$(gh api "repos/$repo/commits?per_page=10&since=$(date -u -v-7d '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date -u -d '7 days ago' '+%Y-%m-%dT%H:%M:%SZ')" --jq 'length' 2>/dev/null || echo "0")

  # Open PRs
  open_prs=$(gh api "repos/$repo/pulls?state=open&per_page=100" --jq 'length' 2>/dev/null || echo "0")

  # Active branches (pushed to in last 7 days)
  active_branches=$(gh api "repos/$repo/branches?per_page=100" --jq '[.[].name]' 2>/dev/null || echo "[]")

  # Last commit date
  last_commit=$(gh api "repos/$repo/commits?per_page=1" --jq '.[0].commit.committer.date // "unknown"' 2>/dev/null || echo "unknown")

  # Recent workflow runs
  recent_runs=$(gh api "repos/$repo/actions/runs?per_page=5" --jq '[.workflow_runs[] | {name: .name, status: .status, conclusion: .conclusion, created_at: .created_at}]' 2>/dev/null || echo "[]")

  github_data=$(echo "$github_data" | jq --arg repo "$repo" \
    --argjson commits "$recent_commits" \
    --argjson prs "$open_prs" \
    --argjson branches "$active_branches" \
    --arg last "$last_commit" \
    --argjson runs "$recent_runs" \
    '. + [{
      "repo": $repo,
      "recent_commits_7d": $commits,
      "open_prs": $prs,
      "active_branches": $branches,
      "last_commit": $last,
      "recent_workflow_runs": $runs
    }]')
done

echo "$github_data" | jq '.' > "$GITHUB_OUT"
echo "Fetched data for $(echo "$github_data" | jq length) repos"

echo "=== Fetch complete ==="
echo "Sessions: $SESSIONS_OUT"
echo "GitHub:   $GITHUB_OUT"
