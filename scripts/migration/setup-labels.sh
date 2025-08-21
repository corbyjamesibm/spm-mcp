#!/bin/bash

# Setup labels in target repository to match source repository

TARGET_REPO="cprime-eftm/spm-mcp"

echo "Setting up labels in $TARGET_REPO..."

# Priority labels
gh label create "priority: critical" --repo "$TARGET_REPO" --color "d73a4a" --description "Critical priority issue" 2>/dev/null || echo "Label 'priority: critical' already exists"
gh label create "priority: high" --repo "$TARGET_REPO" --color "ff9800" --description "High priority issue" 2>/dev/null || echo "Label 'priority: high' already exists"
gh label create "priority: medium" --repo "$TARGET_REPO" --color "fbca04" --description "Medium priority issue" 2>/dev/null || echo "Label 'priority: medium' already exists"
gh label create "priority: low" --repo "$TARGET_REPO" --color "0e8a16" --description "Low priority issue" 2>/dev/null || echo "Label 'priority: low' already exists"

# Component labels
gh label create "component: api" --repo "$TARGET_REPO" --color "1d76db" --description "API client related" 2>/dev/null || echo "Label 'component: api' already exists"
gh label create "component: tools" --repo "$TARGET_REPO" --color "1d76db" --description "MCP tools related" 2>/dev/null || echo "Label 'component: tools' already exists"
gh label create "component: operations" --repo "$TARGET_REPO" --color "1d76db" --description "Semantic operations" 2>/dev/null || echo "Label 'component: operations' already exists"

# Workflow labels
gh label create "security" --repo "$TARGET_REPO" --color "d73a4a" --description "Security related issue" 2>/dev/null || echo "Label 'security' already exists"
gh label create "breaking change" --repo "$TARGET_REPO" --color "d73a4a" --description "Breaking change" 2>/dev/null || echo "Label 'breaking change' already exists"
gh label create "dependencies" --repo "$TARGET_REPO" --color "0366d6" --description "Pull requests that update a dependency file" 2>/dev/null || echo "Label 'dependencies' already exists"

# GitHub tracking labels
gh label create "requirement" --repo "$TARGET_REPO" --color "0052CC" --description "User story/requirement tracking" 2>/dev/null || echo "Label 'requirement' already exists"
gh label create "task" --repo "$TARGET_REPO" --color "00AA00" --description "Implementation sub-task" 2>/dev/null || echo "Label 'task' already exists"
gh label create "design" --repo "$TARGET_REPO" --color "9932CC" --description "Architecture/design decision" 2>/dev/null || echo "Label 'design' already exists"
gh label create "ready" --repo "$TARGET_REPO" --color "FFAA00" --description "Ready for implementation" 2>/dev/null || echo "Label 'ready' already exists"

# Automation labels
gh label create "github-automation" --repo "$TARGET_REPO" --color "9932CC" --description "GitHub workflow automation improvements" 2>/dev/null || echo "Label 'github-automation' already exists"
gh label create "technical-debt" --repo "$TARGET_REPO" --color "FFAA00" --description "Technical debt that needs addressing" 2>/dev/null || echo "Label 'technical-debt' already exists"
gh label create "workflow" --repo "$TARGET_REPO" --color "FFAA00" --description "Workflow process improvements" 2>/dev/null || echo "Label 'workflow' already exists"
gh label create "automated" --repo "$TARGET_REPO" --color "0366d6" --description "Automated by bots or GitHub Actions" 2>/dev/null || echo "Label 'automated' already exists"
gh label create "npm" --repo "$TARGET_REPO" --color "0366d6" --description "NPM package related" 2>/dev/null || echo "Label 'npm' already exists"
gh label create "docker" --repo "$TARGET_REPO" --color "0366d6" --description "Docker related" 2>/dev/null || echo "Label 'docker' already exists"
gh label create "github-actions" --repo "$TARGET_REPO" --color "0366d6" --description "GitHub Actions related" 2>/dev/null || echo "Label 'github-actions' already exists"
gh label create "submodules" --repo "$TARGET_REPO" --color "0366d6" --description "Git submodules related" 2>/dev/null || echo "Label 'submodules' already exists"

echo "Label setup complete!"