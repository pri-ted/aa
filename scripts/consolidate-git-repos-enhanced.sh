#!/bin/bash

# ============================================================================
# Git Subdirectory Consolidation Script (Enhanced)
# ============================================================================
# Purpose: Recursively find all Git repositories and push them to a single repo
# Features: Dry-run mode, history preservation, detailed logging
# ============================================================================

set -e  # Exit on error

# ============================================================================
# Configuration
# ============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Default values
TARGET_REPO_URL=""
TARGET_BRANCH="main"
BASE_DIR="."
DRY_RUN=false
PRESERVE_HISTORY=false
LOG_FILE=""
EXCLUDE_PATTERNS=()

# ============================================================================
# Functions
# ============================================================================

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
    [ -n "$LOG_FILE" ] && echo "[INFO] $(date -u +"%Y-%m-%d %H:%M:%S") $1" >> "$LOG_FILE"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
    [ -n "$LOG_FILE" ] && echo "[SUCCESS] $(date -u +"%Y-%m-%d %H:%M:%S") $1" >> "$LOG_FILE"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    [ -n "$LOG_FILE" ] && echo "[WARNING] $(date -u +"%Y-%m-%d %H:%M:%S") $1" >> "$LOG_FILE"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    [ -n "$LOG_FILE" ] && echo "[ERROR] $(date -u +"%Y-%m-%d %H:%M:%S") $1" >> "$LOG_FILE"
}

print_dryrun() {
    echo -e "${MAGENTA}[DRY-RUN]${NC} $1"
    [ -n "$LOG_FILE" ] && echo "[DRY-RUN] $(date -u +"%Y-%m-%d %H:%M:%S") $1" >> "$LOG_FILE"
}

print_usage() {
    cat << 'EOF'
Usage: consolidate-git-repos.sh [OPTIONS] <target-repo-url>

Options:
  -b, --branch BRANCH        Target branch name (default: main)
  -d, --directory DIR        Base directory to search (default: current)
  -n, --dry-run             Show what would be done without making changes
  -p, --preserve-history    Preserve full git history (uses subtree merge)
  -l, --log FILE            Write detailed log to file
  -e, --exclude PATTERN     Exclude repos matching pattern (can be used multiple times)
  -h, --help                Show this help message

Arguments:
  target-repo-url           Required. URL of the target repository

Examples:
  # Basic usage
  ./consolidate-git-repos.sh git@github.com:user/consolidated.git

  # With options
  ./consolidate-git-repos.sh \
    --branch develop \
    --directory ./my-repos \
    --exclude "*/vendor/*" \
    --exclude "*/node_modules/*" \
    --log consolidation.log \
    git@github.com:user/consolidated.git

  # Dry run to see what would happen
  ./consolidate-git-repos.sh --dry-run git@github.com:user/consolidated.git

  # Preserve full git history (creates larger repo but keeps all commits)
  ./consolidate-git-repos.sh --preserve-history git@github.com:user/consolidated.git

Notes:
  - All subdirectories containing .git folders will be found
  - Each repo will be added as a subdirectory in the target repo
  - By default, only current state is copied (no history)
  - Use --preserve-history to keep full commit history (much slower)
  - Exclude patterns use shell globbing syntax
EOF
}

should_exclude() {
    local path="$1"
    for pattern in "${EXCLUDE_PATTERNS[@]}"; do
        if [[ "$path" == $pattern ]]; then
            return 0  # Should exclude
        fi
    done
    return 1  # Should not exclude
}

# ============================================================================
# Parse Arguments
# ============================================================================

while [[ $# -gt 0 ]]; do
    case $1 in
        -b|--branch)
            TARGET_BRANCH="$2"
            shift 2
            ;;
        -d|--directory)
            BASE_DIR="$2"
            shift 2
            ;;
        -n|--dry-run)
            DRY_RUN=true
            shift
            ;;
        -p|--preserve-history)
            PRESERVE_HISTORY=true
            shift
            ;;
        -l|--log)
            LOG_FILE="$2"
            shift 2
            ;;
        -e|--exclude)
            EXCLUDE_PATTERNS+=("$2")
            shift 2
            ;;
        -h|--help)
            print_usage
            exit 0
            ;;
        *)
            if [ -z "$TARGET_REPO_URL" ]; then
                TARGET_REPO_URL="$1"
            else
                print_error "Unknown argument: $1"
                print_usage
                exit 1
            fi
            shift
            ;;
    esac
done

# ============================================================================
# Validation
# ============================================================================

if [ -z "$TARGET_REPO_URL" ]; then
    print_error "Target repository URL is required"
    print_usage
    exit 1
fi

if ! command -v git &> /dev/null; then
    print_error "Git is not installed"
    exit 1
fi

if [ ! -d "$BASE_DIR" ]; then
    print_error "Base directory does not exist: $BASE_DIR"
    exit 1
fi

# Initialize log file
if [ -n "$LOG_FILE" ]; then
    mkdir -p "$(dirname "$LOG_FILE")"
    echo "=== Git Consolidation Log ===" > "$LOG_FILE"
    echo "Started: $(date -u +"%Y-%m-%d %H:%M:%S UTC")" >> "$LOG_FILE"
    echo "Target: $TARGET_REPO_URL" >> "$LOG_FILE"
    echo "Branch: $TARGET_BRANCH" >> "$LOG_FILE"
    echo "Base Dir: $BASE_DIR" >> "$LOG_FILE"
    echo "Dry Run: $DRY_RUN" >> "$LOG_FILE"
    echo "Preserve History: $PRESERVE_HISTORY" >> "$LOG_FILE"
    echo "" >> "$LOG_FILE"
fi

# ============================================================================
# Main Logic
# ============================================================================

print_info "Starting Git subdirectory consolidation"
print_info "Target Repository: $TARGET_REPO_URL"
print_info "Target Branch: $TARGET_BRANCH"
print_info "Base Directory: $BASE_DIR"
print_info "Dry Run: $DRY_RUN"
print_info "Preserve History: $PRESERVE_HISTORY"
if [ ${#EXCLUDE_PATTERNS[@]} -gt 0 ]; then
    print_info "Exclude Patterns: ${EXCLUDE_PATTERNS[*]}"
fi
echo ""

if [ "$DRY_RUN" = true ]; then
    print_dryrun "Running in DRY-RUN mode - no changes will be made"
    echo ""
fi

# Create temporary working directory
TEMP_DIR=$(mktemp -d -t git-consolidate-XXXXXXXXXX)
print_info "Created temporary directory: $TEMP_DIR"

# Setup target repository
if [ "$DRY_RUN" = false ]; then
    print_info "Setting up target repository..."
    cd "$TEMP_DIR"

    if git ls-remote "$TARGET_REPO_URL" &> /dev/null; then
        print_info "Target repository exists, cloning..."
        git clone "$TARGET_REPO_URL" target-repo
        cd target-repo
        git checkout "$TARGET_BRANCH" 2>/dev/null || git checkout -b "$TARGET_BRANCH"
    else
        print_warning "Target repository doesn't exist, will create on first push"
        mkdir target-repo
        cd target-repo
        git init
        git checkout -b "$TARGET_BRANCH"
    fi

    TARGET_REPO_PATH=$(pwd)
fi

# Find all Git repositories
print_info "Scanning for Git repositories in: $BASE_DIR"
cd "$BASE_DIR"
BASE_DIR_ABS=$(pwd)

# Find all directories containing .git (excluding the target repo itself)
mapfile -t ALL_GIT_REPOS < <(find . -name ".git" -type d | sed 's|/.git$||' | grep -v "^.$" | sort)

# Filter excluded patterns
GIT_REPOS=()
for repo in "${ALL_GIT_REPOS[@]}"; do
    repo_path="${repo#./}"
    if should_exclude "$repo_path"; then
        print_warning "Excluding: $repo_path (matches exclude pattern)"
    else
        GIT_REPOS+=("$repo")
    fi
done

if [ ${#GIT_REPOS[@]} -eq 0 ]; then
    print_warning "No Git repositories found after filtering"
    rm -rf "$TEMP_DIR"
    exit 0
fi

print_success "Found ${#GIT_REPOS[@]} Git repositories to process"
echo ""

# Process each repository
PROCESSED=0
SKIPPED=0
FAILED=0

for repo in "${GIT_REPOS[@]}"; do
    repo_path="${repo#./}"
    
    print_info "Processing: $repo_path"
    
    cd "$BASE_DIR_ABS/$repo_path"
    
    # Get current branch
    current_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")
    
    # Check if repo has commits
    if ! git rev-parse HEAD &> /dev/null; then
        print_warning "  Skipping - no commits found"
        ((SKIPPED++))
        continue
    fi
    
    # Get repo stats
    commit_count=$(git rev-list --count HEAD)
    last_commit=$(git log -1 --format="%h - %s (%ar)" 2>/dev/null || echo "unknown")
    
    print_info "  Branch: $current_branch | Commits: $commit_count"
    print_info "  Last commit: $last_commit"
    
    if [ "$DRY_RUN" = true ]; then
        print_dryrun "  Would add to: $repo_path"
        if [ "$PRESERVE_HISTORY" = true ]; then
            print_dryrun "  Would preserve $commit_count commits"
        else
            print_dryrun "  Would copy current state only"
        fi
        ((PROCESSED++))
        echo ""
        continue
    fi
    
    # Copy to target repository
    cd "$TARGET_REPO_PATH"
    
    if [ "$PRESERVE_HISTORY" = true ]; then
        # Preserve full history using subtree merge
        print_info "  Preserving full history..."
        
        # Add remote
        remote_name="temp-$(echo "$repo_path" | tr '/' '-')"
        git remote add "$remote_name" "$BASE_DIR_ABS/$repo_path" 2>/dev/null || true
        
        # Fetch
        git fetch "$remote_name" "$current_branch"
        
        # Create subdirectory and merge
        git merge -s ours --no-commit --allow-unrelated-histories "$remote_name/$current_branch"
        git read-tree --prefix="$repo_path/" -u "$remote_name/$current_branch"
        
        # Commit
        commit_msg="Add $repo_path (with full history)

Source: $repo_path
Original Branch: $current_branch
Commits Preserved: $commit_count
Consolidated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
"
        git commit -m "$commit_msg"
        
        # Remove remote
        git remote remove "$remote_name"
        
        print_success "  Preserved history and committed"
    else
        # Copy current state only
        print_info "  Copying current state..."
        
        cd "$BASE_DIR_ABS/$repo_path"
        
        # Create archive
        git ls-files -z | tar --null -T - -czf "$TEMP_DIR/repo-${PROCESSED}.tar.gz"
        
        cd "$TARGET_REPO_PATH"
        
        # Create directory and extract
        mkdir -p "$repo_path"
        tar -xzf "$TEMP_DIR/repo-${PROCESSED}.tar.gz" -C "$repo_path"
        
        # Commit
        git add "$repo_path"
        
        commit_msg="Add $repo_path

Source: $repo_path
Original Branch: $current_branch
Last Commit: $last_commit
Consolidated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
"
        
        if git diff --cached --quiet; then
            print_warning "  No changes to commit (already exists or empty)"
            ((SKIPPED++))
        else
            git commit -m "$commit_msg"
            print_success "  Committed to target repository"
            ((PROCESSED++))
        fi
        
        # Cleanup
        rm -f "$TEMP_DIR/repo-${PROCESSED}.tar.gz"
    fi
    
    echo ""
done

# Push to remote
if [ "$DRY_RUN" = false ] && [ $PROCESSED -gt 0 ]; then
    cd "$TARGET_REPO_PATH"
    
    print_info "Pushing to remote repository..."
    
    if git push -u origin "$TARGET_BRANCH" 2>&1; then
        print_success "Successfully pushed to $TARGET_REPO_URL"
    else
        print_error "Failed to push to remote repository"
        print_info "Target repository is ready locally at: $TARGET_REPO_PATH"
        print_info "You can manually push with: cd $TARGET_REPO_PATH && git push -u origin $TARGET_BRANCH"
        FAILED=$((FAILED + 1))
    fi
fi

# Cleanup
if [ "$DRY_RUN" = false ]; then
    print_info "Cleaning up temporary directory..."
    cd /
    rm -rf "$TEMP_DIR"
fi

# Summary
echo ""
print_success "=========================================="
print_success "Consolidation Complete"
print_success "=========================================="
print_info "Processed: $PROCESSED repositories"
if [ $SKIPPED -gt 0 ]; then
    print_warning "Skipped: $SKIPPED repositories"
fi
if [ $FAILED -gt 0 ]; then
    print_error "Failed: $FAILED operations"
fi
print_info "Target: $TARGET_REPO_URL ($TARGET_BRANCH)"
if [ "$DRY_RUN" = true ]; then
    print_dryrun "This was a dry run - no changes were made"
fi
if [ -n "$LOG_FILE" ]; then
    print_info "Log written to: $LOG_FILE"
fi
echo ""