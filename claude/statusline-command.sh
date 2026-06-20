#!/bin/sh
input=$(cat)

# Git branch
branch=$(git -C "$(echo "$input" | jq -r '.workspace.current_dir')" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)

# Model display name
model=$(echo "$input" | jq -r '.model.display_name')

# Context usage
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

# Build output
out=""

if [ -n "$branch" ]; then
  out="$branch"
fi

if [ -n "$model" ] && [ "$model" != "null" ]; then
  [ -n "$out" ] && out="$out  |  "
  out="${out}${model}"
fi

if [ -n "$used" ]; then
  [ -n "$out" ] && out="$out  |  "
  out="${out}ctx: $(printf '%.0f' "$used")%"
fi

echo "$out"
