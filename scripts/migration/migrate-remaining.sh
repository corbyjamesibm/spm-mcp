#!/bin/bash

# Migrate remaining issues with better error handling

SOURCE_REPO="aaronsb/apptio-target-process-mcp"
TARGET_REPO="cprime-eftm/spm-mcp"
ISSUE_MAP_FILE="/tmp/issue-migration-map.json"

# Check if mapping file exists, if not create it
if [ ! -f "$ISSUE_MAP_FILE" ]; then
    echo "{}" > "$ISSUE_MAP_FILE"
fi

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}GitHub Issue Migration - Remaining Issues${NC}"
echo "Source: $SOURCE_REPO"
echo "Target: $TARGET_REPO"
echo ""

# Get all already migrated issue numbers
echo "Checking already migrated issues..."
migrated_issues=$(gh issue list --repo "$TARGET_REPO" --state all --limit 1000 --json body | \
    jq -r '.[].body' | \
    grep -oE "Migrated from \[${SOURCE_REPO}#[0-9]+\]" | \
    grep -oE "#[0-9]+" | \
    sed 's/#//' | \
    sort -n)

echo "Already migrated: $(echo "$migrated_issues" | wc -l) issues"

# Function to check if issue is already migrated
is_migrated() {
    local issue_num="$1"
    echo "$migrated_issues" | grep -q "^${issue_num}$"
}

# Function to ensure label exists
ensure_label() {
    local label="$1"
    # Try to create the label, ignore if it exists
    gh label create "$label" --repo "$TARGET_REPO" --color "c0c0c0" --description "Auto-created during migration" 2>/dev/null
}

# Function to migrate a single issue with better error handling
migrate_issue() {
    local issue_data="$1"
    local old_number=$(echo "$issue_data" | jq -r '.number')
    
    # Check if already migrated
    if is_migrated "$old_number"; then
        echo -e "${BLUE}✓ Issue #$old_number already migrated${NC}"
        return 0
    fi
    
    local title=$(echo "$issue_data" | jq -r '.title')
    local body=$(echo "$issue_data" | jq -r '.body // ""')
    local state=$(echo "$issue_data" | jq -r '.state')
    local author=$(echo "$issue_data" | jq -r '.author.login')
    local created_at=$(echo "$issue_data" | jq -r '.createdAt')
    
    echo -e "${YELLOW}Migrating issue #$old_number: $title${NC}"
    
    # Get labels and ensure they exist
    local labels=$(echo "$issue_data" | jq -r '.labels[].name')
    local label_list=""
    
    if [ ! -z "$labels" ]; then
        echo "  Checking labels..."
        while IFS= read -r label; do
            ensure_label "$label"
            if [ -z "$label_list" ]; then
                label_list="$label"
            else
                label_list="${label_list},${label}"
            fi
        done <<< "$labels"
    fi
    
    # Add migration note to body
    migration_note="---\n_Migrated from [${SOURCE_REPO}#${old_number}](https://github.com/${SOURCE_REPO}/issues/${old_number})_\n_Original author: @${author}_\n_Original created: ${created_at}_\n\n---\n\n"
    
    # Escape the body for JSON
    full_body="${migration_note}${body}"
    full_body=$(echo "$full_body" | jq -Rs .)
    
    # Create the issue in the target repo
    echo "  Creating issue in target repository..."
    
    # Build the command with labels if they exist
    if [ ! -z "$label_list" ]; then
        new_issue_response=$(gh issue create \
            --repo "$TARGET_REPO" \
            --title "$title" \
            --body "$(echo "$full_body" | jq -r .)" \
            --label "$label_list" 2>&1)
    else
        new_issue_response=$(gh issue create \
            --repo "$TARGET_REPO" \
            --title "$title" \
            --body "$(echo "$full_body" | jq -r .)" 2>&1)
    fi
    
    if [ $? -eq 0 ]; then
        # Extract new issue number from response
        new_number=$(echo "$new_issue_response" | grep -oE '[0-9]+$')
        echo -e "  ${GREEN}✓ Created as issue #$new_number${NC}"
        
        # Save mapping
        jq --arg old "$old_number" --arg new "$new_number" \
           '.[$old] = $new' "$ISSUE_MAP_FILE" > "$ISSUE_MAP_FILE.tmp" && \
           mv "$ISSUE_MAP_FILE.tmp" "$ISSUE_MAP_FILE"
        
        # If the original issue was closed, close the new one too
        if [ "$state" = "CLOSED" ]; then
            echo "  Closing issue #$new_number..."
            gh issue close --repo "$TARGET_REPO" "$new_number" \
                --comment "This issue was closed in the original repository." 2>/dev/null
            echo -e "  ${GREEN}✓ Closed issue #$new_number${NC}"
        fi
        
        # Migrate comments (simplified, no nested function)
        echo "  Checking for comments..."
        gh issue view "$old_number" --repo "$SOURCE_REPO" --json comments --jq '.comments[]' 2>/dev/null | \
        jq -c '.' | while read -r comment; do
            if [ ! -z "$comment" ]; then
                comment_author=$(echo "$comment" | jq -r '.author.login')
                comment_body=$(echo "$comment" | jq -r '.body')
                comment_created=$(echo "$comment" | jq -r '.createdAt')
                
                migrated_comment="_Originally posted by @${comment_author} on ${comment_created}_\n\n---\n\n${comment_body}"
                
                gh issue comment "$new_number" --repo "$TARGET_REPO" --body "$migrated_comment" 2>/dev/null
                echo -e "    ${GREEN}✓ Comment migrated${NC}"
            fi
        done
        
        return 0
    else
        echo -e "  ${RED}✗ Failed to create issue${NC}"
        echo "  Error: $new_issue_response"
        return 1
    fi
}

# Main migration process
echo ""
echo "Fetching remaining issues to migrate..."

# Get all issues from source
all_issues=$(gh issue list \
    --repo "$SOURCE_REPO" \
    --state all \
    --limit 1000 \
    --json number,title,state,body,labels,assignees,milestone,createdAt,closedAt,author)

total_issues=$(echo "$all_issues" | jq '. | length')

# Count remaining
remaining=0
echo "$all_issues" | jq -c '.[]' | while read -r issue; do
    issue_num=$(echo "$issue" | jq -r '.number')
    if ! is_migrated "$issue_num"; then
        ((remaining++))
    fi
done

echo ""
echo "Total issues in source: $total_issues"
echo "Already migrated: $(echo "$migrated_issues" | wc -l)"
echo -e "${YELLOW}Remaining to migrate: $((total_issues - $(echo "$migrated_issues" | wc -l)))${NC}"
echo ""

# Process remaining issues
echo "Starting migration of remaining issues..."
echo "======================================="
echo ""

success_count=0
failed_count=0
skipped_count=0

echo "$all_issues" | jq -c '.[]' | while read -r issue; do
    if migrate_issue "$issue"; then
        ((success_count++))
    else
        ((failed_count++))
    fi
    
    # Small delay to avoid rate limiting
    sleep 0.5
done

echo ""
echo "======================================="
echo -e "${GREEN}Migration Complete!${NC}"
echo ""
echo "Results:"
echo "  Already migrated: $(echo "$migrated_issues" | wc -l)"
echo "  Newly migrated: Check the repository"
echo ""
echo -e "${YELLOW}Review all issues at:${NC}"
echo "  https://github.com/$TARGET_REPO/issues"
echo ""
echo "Mapping file: $ISSUE_MAP_FILE"