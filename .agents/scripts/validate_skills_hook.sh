#!/bin/bash

# Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
# for details. All rights reserved. Use of this source code is governed by a
# BSD-style license that can be found in the LICENSE file.

# Read AGY stdin JSON payload
INPUT=$(cat)

# Extract TargetFile from tool call arguments
TARGET_FILE=$(echo "$INPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('toolCall', {}).get('args', {}).get('TargetFile', ''))" 2>/dev/null)

# Check if a skill file was modified
if [[ "$TARGET_FILE" == *"SKILL.md"* ]] || [[ "$TARGET_FILE" == *".agents/skills"* ]]; then
  echo "Skill edit detected: $TARGET_FILE" >&2
  echo "Running skills_lint..." >&2
  
  # Run the skills linter from tool/ directory
  (cd tool && dart run skills_lint)
fi

# PostToolUse expects an empty JSON object on stdout
echo "{}"
