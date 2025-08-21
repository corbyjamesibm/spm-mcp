#!/bin/bash

# GitHub Issue Migration Script
# Migrates issues from one repository to another with comments and metadata

SOURCE_REPO="aaronsb/apptio-target-process-mcp"
TARGET_REPO="cprime-eftm/spm-mcp"
ISSUE_MAP_FILE="/tmp/issue-migration-map.json"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}GitHub Issue Migration Script${NC}"
echo "Source: $SOURCE_REPO"
echo "Target: $TARGET_REPO"
echo ""

# Initialize mapping file
echo "{}" > "$ISSUE_MAP_FILE"

# Function to migrate a single issue
migrate_issue() {
    local issue_data="$1"
    local old_number=$(echo "$issue_data" | jq -r '.number')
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
echo "Found $total_issues issues to migrate"
echo ""

# Confirm before proceeding
read -p "Do you want to proceed with migration? (y/N) " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Migration cancelled"
    exit 1
fi

echo ""
echo "Starting migration..."
echo "==================="

# Process each issue
success_count=0
failed_count=0

echo "$issues" | jq -c '.[]' | while read -r issue; do
    if migrate_issue "$issue"; then
        ((success_count++))
    else
        ((failed_count++))
    fi
    echo ""
    
    # Add a small delay to avoid rate limiting
    sleep 1
done

# Print summary
echo "==================="
echo -e "${GREEN}Migration Complete${NC}"
echo "Successfully migrated: $success_count issues"
if [ $failed_count -gt 0 ]; then
    echo -e "${RED}Failed to migrate: $failed_count issues${NC}"
fi

echo ""
echo "Issue number mapping saved to: $ISSUE_MAP_FILE"
echo ""
echo "Note: The following items were NOT migrated and may need manual attention:"
echo "  - Issue assignees (you may need to reassign in the new repo)"
echo "  - Milestones (need to be recreated first)"
echo "  - Project board cards"
echo "  - Issue reactions and votes"
echo ""
echo -e "${YELLOW}Recommendation:${NC} Review the migrated issues in the new repository:"
echo "  https://github.com/$TARGET_REPO/issues"