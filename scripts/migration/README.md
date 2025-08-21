# GitHub Issue Migration Tools

This directory contains scripts for migrating GitHub issues between repositories, particularly useful when forking or moving projects.

## Tools Available

### 1. `migrate-issues.sh`
Full migration script that transfers all issues from source to target repository.
- Migrates issue content, labels, and state
- Preserves comments with attribution
- Creates issue number mapping file

**Usage:**
```bash
./scripts/migration/migrate-issues.sh
```

### 2. `setup-labels.sh`
Creates all necessary labels in the target repository before migration.
- Sets up priority labels (critical, high, medium, low)
- Creates component labels (api, tools, operations)
- Adds workflow and automation labels

**Usage:**
```bash
./scripts/migration/setup-labels.sh
```

### 3. `continue-migration.sh`
Resumes an interrupted migration process.
- Detects already migrated issues
- Continues from where it left off
- Useful for large migrations that timeout

**Usage:**
```bash
./scripts/migration/continue-migration.sh
```

### 4. `migrate-remaining.sh`
Enhanced migration script with better error handling.
- Auto-creates missing labels
- Handles edge cases gracefully
- Provides detailed progress reporting

**Usage:**
```bash
./scripts/migration/migrate-remaining.sh
```

## Migration Process

For a complete migration, follow these steps:

1. **Set up labels in target repository:**
   ```bash
   ./scripts/migration/setup-labels.sh
   ```

2. **Run the migration:**
   ```bash
   ./scripts/migration/migrate-issues.sh
   ```

3. **If migration is interrupted, continue with:**
   ```bash
   ./scripts/migration/migrate-remaining.sh
   ```

## Configuration

All scripts are configured to migrate from:
- **Source:** `aaronsb/apptio-target-process-mcp`
- **Target:** `cprime-eftm/spm-mcp`

To migrate between different repositories, edit the `SOURCE_REPO` and `TARGET_REPO` variables at the top of each script.

## What Gets Migrated

✅ **Included:**
- Issue titles and descriptions
- Issue state (open/closed)
- Labels (with auto-creation)
- Comments (with author attribution)
- Links to original issues
- Creation timestamps

❌ **Not Included:**
- Issue assignees
- Milestones
- Project board associations
- Reactions and votes

## Requirements

- GitHub CLI (`gh`) installed and authenticated
- Write access to target repository
- Read access to source repository

## Output

- Issues are created in target repository with migration metadata
- Issue number mapping saved to `/tmp/issue-migration-map.json`
- Progress and errors displayed in terminal

## Notes

- Scripts include rate limiting delays to avoid API throttling
- Comments are preserved with original author attribution
- Closed issues are automatically closed after migration
- Labels are auto-created if they don't exist in target repo