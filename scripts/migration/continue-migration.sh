#!/bin/bash

# Continue migration from a specific issue number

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
NC='\033[0m' # No Color

echo -e "${GREEN}Continuing GitHub Issue Migration${NC}"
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
echo ""

# Function to check if issue is already migrated
is_migrated() {
    local issue_num="$1"
    echo "$migrated_issues" | grep -q "^${issue_num}$"
}

# Function to migrate a single issue (same as before)
migrate_issue() {
    local issue_data="$1"
    local old_number=$(echo "$issue_data" | jq -r '.number')
    
    # Check if already migrated
    if is_migrated "$old_number"; then
        echo -e "${YELLOW}Skipping issue #$old_number (already migrated)${NC}"
        return 0
    fi
    
    local title=$(echo "$issue_data" | jq -r '.title')
    local body=$(echo "$issue_data" | jq -r '.body // ""')
    local state=$(echo "$issue_data" | jq -r '.state')
    local labels=$(echo "$issue_data" | jq -r '.labels[].name' | tr '\n' ',' | sed 's/,$//')
    local author=$(echo "$issue_data" | jq -r '.author.login')
    local created_at=$(echo "$issue_data" | jq -r '.createdAt')
    
    echo -e "${YELLOW}Migrating issue #$old_number: $title${NC}"
    
    # Add migration note to body
    migration_note="---\n_Migrated from [${SOURCE_REPO}#${old_number}](https://github.com/${SOURCE_REPO}/issues/${old_number})_\n_Original author: @${author}_\n_Original created: ${created_at}_\n\n---\n\n"
    
    # Escape the body for JSON
    full_body="${migration_note}${body}"
    full_body=$(echo "$full_body" | jq -Rs .)
    
    # Create the issue in the target repo
    echo "  Creating issue in target repository..."
    new_issue_response=$(gh issue create \
        --repo "$TARGET_REPO" \
        --title "$title" \
        --body "$(echo "$full_body" | jq -r .)" \
        --label "$labels" 2>&1)
    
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
            echo "  Closing issue #$new_number (was closed in original repo)..."
            gh issue close --repo "$TARGET_REPO" "$new_number" \
                --comment "This issue was closed in the original repository."
            echo -e "  ${GREEN}✓ Closed issue #$new_number${NC}"
        fi
        
        # Migrate comments for this issue
        migrate_comments "$old_number" "$new_number"
        
        return 0
    else
        echo -e "  ${RED}✗ Failed to create issue${NC}"
        echo "  Error: $new_issue_response"
        return 1
    fi
}

# Function to migrate comments for an issue
migrate_comments() {
    local old_issue="$1"
    local new_issue="$2"
    
    echo "  Checking for comments on issue #$old_issue..."
    
    # Get comments from the original issue
    comments=$(gh issue view "$old_issue" \
        --repo "$SOURCE_REPO" \
        --json comments \
        --jq '.comments[]' 2>/dev/null)
    
    if [ -z "$comments" ]; then
        echo "  No comments to migrate"
        return 0
    fi
    
    # Process each comment
    echo "$comments" | jq -c '.' | while read -r comment; do
        comment_author=$(echo "$comment" | jq -r '.author.login')
        comment_body=$(echo "$comment" | jq -r '.body')
        comment_created=$(echo "$comment" | jq -r '.createdAt')
        
        # Add attribution to comment
        migrated_comment="_Originally posted by @${comment_author} on ${comment_created}_\n\n---\n\n${comment_body}"
        
        echo "  Migrating comment from @$comment_author..."
        gh issue comment "$new_issue" \
            --repo "$TARGET_REPO" \
            --body "$migrated_comment"
        
        if [ $? -eq 0 ]; then
            echo -e "  ${GREEN}✓ Comment migrated${NC}"
        else
            echo -e "  ${RED}✗ Failed to migrate comment${NC}"
        fi
    done
}

# Main migration process
echo "Fetching all issues from source repository..."
issues=$(gh issue list \
    --repo "$SOURCE_REPO" \
    --state all \
    --limit 1000 \
    --json number,title,state,body,labels,assignees,milestone,createdAt,closedAt,author)

total_issues=$(echo "$issues" | jq '. | length')
remaining_count=0

# Count remaining issues
echo "$issues" | jq -c '.[]' | while read -r issue; do
    issue_num=$(echo "$issue" | jq -r '.number')
    if ! is_migrated "$issue_num"; then
        ((remaining_count++))
    fi
done

echo "Total issues in source: $total_issues"
echo "Already migrated: $(echo "$migrated_issues" | wc -l)"
echo "Remaining to migrate: $((total_issues - $(echo "$migrated_issues" | wc -l)))"
echo ""

# Confirm before proceeding
read -p "Do you want to continue migration? (y/N) " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Migration cancelled"
    exit 1
fi

echo ""
echo "Continuing migration..."
echo "==================="

# Process remaining issues
success_count=0
failed_count=0
skipped_count=0

echo "$issues" | jq -c '.[]' | while read -r issue; do
    issue_num=$(echo "$issue" | jq -r '.number')
    
    if is_migrated "$issue_num"; then
        ((skipped_count++))
    else
        if migrate_issue "$issue"; then
            ((success_count++))
        else
            ((failed_count++))
        fi
        echo ""
        
        # Add a small delay to avoid rate limiting
        sleep 1
    fi
done

# Print summary
echo "==================="
echo -e "${GREEN}Migration Complete${NC}"
echo "Skipped (already migrated): $skipped_count issues"
echo "Successfully migrated: $success_count issues"
if [ $failed_count -gt 0 ]; then
    echo -e "${RED}Failed to migrate: $failed_count issues${NC}"
fi

echo ""
echo "Issue number mapping saved to: $ISSUE_MAP_FILE"
echo ""
echo -e "${YELLOW}Review the migrated issues at:${NC}"
echo "  https://github.com/$TARGET_REPO/issues"