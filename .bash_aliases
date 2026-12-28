#!/bin/bash

# Usage: list_funcs [--funcs | --aliases] [file]    (default: ~/.bash_aliases)
# List each function and alias in a file along with the comment lines
# directly above it. Use --funcs or --aliases to show only one category.
list_funcs() {
    local file="" funcs=0 aliases=0

    while (( $# )); do
        case "$1" in
            --funcs)   funcs=1 ;;
            --aliases) aliases=1 ;;
            -*)
                echo "list_funcs: unknown option: $1" >&2
                echo "Usage: list_funcs [--funcs | --aliases] [file]" >&2
                return 1
                ;;
            *) file="$1" ;;
        esac
        shift
    done

    file="${file:-$HOME/.bash_aliases}"
    if (( ! funcs && ! aliases )); then funcs=1; aliases=1; fi

    if [[ ! -r "$file" ]]; then
        echo "list_funcs: cannot read $file" >&2
        return 1
    fi

    awk -v funcs="$funcs" -v aliases="$aliases" '
        function entry(name) {
            return name "\n" (doc == "" ? "    (no description)\n" : doc) "\n"
        }
        # Collect consecutive unindented comment lines
        /^#/ {
            line = $0
            sub(/^#+ ?/, "", line)
            doc = doc "    " line "\n"
            next
        }
        # Match "alias name=..."
        /^alias[ \t]+[^ \t=]+=/ {
            name = $0
            sub(/^alias[ \t]+/, "", name)
            sub(/=.*$/, "", name)
            alias_out = alias_out entry(name)
            doc = ""
            next
        }
        # Match "name() {", "function name {" and "function name() {"
        /^(function[ \t]+[^ \t(){}]+|[^ \t(){}=$"]+[ \t]*\(\))[ \t]*(\(\))?[ \t]*([{(#].*)?$/ {
            name = $0
            sub(/^function[ \t]+/, "", name)
            sub(/[ \t({].*$/, "", name)
            func_out = func_out entry(name)
        }
        # Anything else, including a blank line, breaks the association
        { doc = "" }
        END {
            if (funcs)   printf "=== Functions ===\n%s", (func_out == "" ? "(none)\n\n" : func_out)
            if (aliases) printf "=== Aliases ===\n%s", (alias_out == "" ? "(none)\n\n" : alias_out)
        }
    ' "$file"
}

# Usage: git_acp [commit message]
# Git add, commit, and push to current branch
git_acp() {
        git add -A
        git commit -m "$1"
        git push
}

# Useage: tm [session_name]    (default: lists active tmux sessions)
# tm <session_name> connects to "session_name" if it exists.  If not, starts a new session
# named "session_name" 
tm() {
    if [ $# -eq 0 ]; then
        tmux ls
    else
        tmux new-session -A -s "$1"
    fi
}

# Useage: del_zi  [path]    (default: current directory)
# Recursively search for and delete Zone.Identifier files in [path]
del_zi () {
    local start_dir="${1:-.}"

    if [[ ! -d "$start_dir" ]]; then
        echo "Error: '$start_dir' is not a directory"
        return 1
    fi

    echo "Removing Zone.Identifier files under: $start_dir"
    find "$start_dir" -type f -name '*:Zone.Identifier' -print -delete
    echo "Done."
}

# Useage: findgrep [dir] [pattern]
# Looks for instances of [pattern] in the file and directory names in [dir]
findgrep() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: findgrep <dir> <pattern>" >&2
        return 2
    fi

    local dir="$1"
    local pattern="$2"

    find "$dir" 2>&1 \
    | grep -v "Permission denied" \
    | grep -- "$pattern"
}

# Show only the current working directory in the prompt
alias short_prompt="export PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\W\[\033[00m\]\$ '"

# Show the full file path in the prompt
alias long_prompt="export PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '"

# Mount the r drive
# alias mount_r="sudo mount -t drvfs R: /mnt/r -o uid=$(id -u),gid=$(id -g)"
alias mount_r="sudo mount -t drvfs R: /mnt/r -o uid=$(id -u),gid=$(id -g)"

# default to python3 when calling python
alias python='python3'

# Useage: git_clone --help
# Tools to clone a repo using a https token
git_clone() {
    # Config file path (modify as needed)
    local config_file="$HOME/.git_clone_config"
    
    # Initialize variables with fallback defaults
    local username=""
    local token=""
    local git_host="gitlab.com"
    local git_account=""
    local repo_name=""
    
    # Load config file if it exists
    if [[ -f "$config_file" ]]; then
        # Source the config file safely
        while IFS='=' read -r key value; do
            # Skip empty lines and comments
            [[ -z "$key" || "$key" =~ ^[[:space:]]*# ]] && continue
            
            key=$(echo "$key" | tr '[:lower:]' '[:upper:]')
            case "$key" in
                USERNAME)
                    username="$value"
                    ;;
                TOKEN)
                    token="$value"
                    ;;
                GIT_HOST)
                    git_host="$value"
                    ;;
                GIT_ACCOUNT)
                    git_account="$value"
                    ;;
            esac
        done < "$config_file"
    fi
    
    # Function to display help
    local show_help=false
    show_git_clone_usage() {
        echo "Usage: git_clone [options] <repository-name>"
        echo ""
        echo "Options:"
        echo "  -u, --username USER     Git username (overrides config file)"
        echo "  -t, --token TOKEN       Git token (overrides config file)"
        echo "  -h, --host HOST         Git host (default: gitlab.com)"
        echo "  -a, --account ACCOUNT   Git account/organization name"
        echo "  --init-config           Create a default config file at $config_file"
        echo "  --update-token          Update the remote URL for the current repository"
        echo "  --update-token-command  Print the remote update command instead of running it"
        echo "  --help                  Show this help message"
        echo ""
        echo "Config file format ($config_file):"
        echo "  USERNAME=your_git_username"
        echo "  TOKEN=your_git_token"
        echo "  GIT_HOST=gitlab.com"
        echo "  GIT_ACCOUNT=your_git_account_or_organization"
    }
    
    # Parse command-line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -u|--username)
                username="$2"
                shift 2
                ;;
            -t|--token)
                token="$2"
                shift 2
                ;;
            -h|--host)
                git_host="$2"
                shift 2
                ;;
            -a|--account)
                git_account="$2"
                shift 2
                ;;
            --init-config)
                if [[ -f "$config_file" ]]; then
                    echo "Config file already exists at $config_file"
                    echo "Edit it manually to change values."
                else
                    echo "Creating default config file at $config_file"
                    cat > "$config_file" << EOF
# Git Clone Configuration File
# Remove the # to uncomment and set your values

# USERNAME=your_git_username
# TOKEN=your_git_token
# GIT_HOST=gitlab.com
# GIT_ACCOUNT=your_git_account_or_organization
EOF
                    echo "Config file created. Edit $config_file with your values."
                fi
                return 0
                ;;
            --update-token|--update-token-command)
                # Determine mode: apply change or just print the command
                local print_only="false"
                if [[ "$1" == "--update-token-command" ]]; then
                    print_only="true"
                fi

                # Check if we're in a git repository
                if ! git rev-parse --git-dir > /dev/null 2>&1; then
                    echo "Error: Not in a git repository" >&2
                    return 1
                fi

                # Get current remote URL
                local current_url
                current_url=$(git config --get remote.origin.url)

                if [[ -z "$current_url" ]]; then
                    echo "Error: No origin remote found" >&2
                    return 1
                fi

                # Check if current URL uses HTTPS with credentials
                if [[ ! "$current_url" =~ ^https://[^@]+@[^/]+/.+ ]]; then
                    echo "Error: Current remote URL doesn't use HTTPS with credentials format" >&2
                    echo "Current URL: $current_url" >&2
                    return 1
                fi

                # Load token (and optional username) from config
                local new_token=""
                local new_username=""
                if [[ -f "$config_file" ]]; then
                    while IFS='=' read -r key value; do
                        # Skip empty lines and comments
                        [[ -z "$key" || "$key" =~ ^[[:space:]]*# ]] && continue
                        key=$(echo "$key" | tr '[:lower:]' '[:upper:]')
                        case "$key" in
                            TOKEN)
                                new_token="$value"
                                ;;
                            USERNAME)
                                new_username="$value"
                                ;;
                        esac
                    done < "$config_file"
                fi

                if [[ -z "$new_token" ]]; then
                    echo "Error: TOKEN is not set in $config_file" >&2
                    return 1
                fi

                # Parse the current URL into parts
                # Matches: https://user[:whatever]@host/path
                if [[ "$current_url" =~ ^https://([^:@]+)(:[^@]*)?@([^/]+)/(.*)$ ]]; then
                    local current_user="${BASH_REMATCH[1]}"
                    local host="${BASH_REMATCH[3]}"
                    local path="${BASH_REMATCH[4]}"
                    local final_user="${new_username:-$current_user}"

                    local new_url="https://${final_user}:${new_token}@${host}/${path}"

                    if [[ "$print_only" == "true" ]]; then
                        # Just show the command that would be run
                        echo "git remote set-url origin \"$new_url\""
                    else
                        # Update the remote URL
                        if git remote set-url origin "$new_url"; then
                            echo "Successfully updated remote origin URL with new token"
                        else
                            echo "Error: Failed to update remote URL" >&2
                            return 1
                        fi
                    fi
                else
                    echo "Error: Could not parse current remote URL format" >&2
                    echo "Current URL: $current_url" >&2
                    return 1
                fi
                return 0
                ;;
            --help)
                show_help=true
                shift
                ;;
            -*)
                echo "Error: Unknown option $1" >&2
                echo "Use --help for usage information" >&2
                return 1
                ;;
            *)
                if [[ -z "$repo_name" ]]; then
                    repo_name="$1"
                else
                    echo "Error: Multiple repository names provided" >&2
                    echo "Use --help for usage information" >&2
                    return 1
                fi
                shift
                ;;
        esac
    done
    
    # If help requested, display and exit
    if [[ "$show_help" == true ]]; then
        show_git_clone_usage
        return 0
    fi
    
    # Validate required parameters
    if [[ -z "$repo_name" ]]; then
        echo "Error: Repository name is required" >&2
        echo "Use --help for usage information" >&2
        return 1
    fi
    
    if [[ -z "$username" ]]; then
        echo "Error: USERNAME not set. Set it in $config_file or use -u flag" >&2
        return 1
    fi
    
    if [[ -z "$token" ]]; then
        echo "Error: TOKEN not set. Set it in $config_file or use -t flag" >&2
        return 1
    fi
    
    if [[ -z "$git_account" ]]; then
        echo "Error: GIT_ACCOUNT not set. Set it in $config_file or use -a flag" >&2
        return 1
    fi
    
    # Construct and execute the git clone command
    local clone_url="https://${username}:${token}@${git_host}/${git_account}/${repo_name}.git"
    
    echo "Cloning repository: $repo_name"
    echo "From: $git_host/$git_account/$repo_name"
    
    git clone "$clone_url"
}

# Usage: auto_unzip [path]    (default: current directory)
# Recursively find .zip and .rar files under path, extract each to a folder of
# the same name alongside it, and delete the archive only if extraction
# succeeded. Multi-part .rar sets are extracted and deleted as one archive.
auto_unzip() {
    local dir="${1:-.}" archive dest tool stem err rc f missing=""
    local part_re='^(.*)\.[pP][aA][rR][tT]0*([0-9]+)\.[rR][aA][rR]$'
    local -a archives files
    local -A first_part

    if [[ ! -d "$dir" ]]; then
        echo "auto_unzip: not a directory: $dir" >&2
        return 1
    fi

    # Build the list up front so newly extracted files don't affect the search.
    # -H follows the given path if it is a symlink.
    mapfile -d '' -t archives < <(find -H "$dir" -type f \( -iname '*.zip' -o -iname '*.rar' \) -print0 | sort -z)

    if (( ${#archives[@]} == 0 )); then
        echo "No .zip or .rar files found in $dir"
        return 0
    fi

    # Note which multi-part sets (name.part1.rar, name.part2.rar, ...) have a part 1
    for archive in "${archives[@]}"; do
        if [[ "$archive" =~ $part_re ]] && (( 10#${BASH_REMATCH[2]} == 1 )); then
            first_part["${BASH_REMATCH[1]}"]=1
        fi
    done

    for archive in "${archives[@]}"; do
        dest="${archive%.*}"
        files=("$archive")      # everything to delete on success

        case "${archive,,}" in
            *.zip) tool=unzip ;;
            *)     tool=unrar ;;
        esac

        if [[ "$tool" == unrar ]]; then
            if [[ "$archive" =~ $part_re ]]; then
                stem="${BASH_REMATCH[1]}"
                if (( 10#${BASH_REMATCH[2]} != 1 )); then
                    # Later parts are handled along with part 1
                    [[ -n "${first_part["$stem"]}" ]] || echo "[SKIPPED] $archive: part 1 not found"
                    continue
                fi
                dest="$stem"
                files=()
                for f in "${archives[@]}"; do
                    [[ "$f" =~ $part_re && "${BASH_REMATCH[1]}" == "$stem" ]] && files+=("$f")
                done
            else
                # Older multi-part naming: name.rar, name.r00, name.r01, ...
                for f in "$dest".[rRsS][0-9][0-9]; do
                    [[ -f "$f" ]] && files+=("$f")
                done
            fi
        fi

        if ! command -v "$tool" >/dev/null; then
            if [[ "$missing" != *"$tool"* ]]; then
                echo "auto_unzip: '$tool' is not installed. Install it with: sudo apt-get install $tool" >&2
                missing+=" $tool"
            fi
            echo "[SKIPPED] $archive: '$tool' is not installed"
            continue
        fi

        if [[ -e "$dest" ]]; then
            echo "[SKIPPED] $archive: $dest already exists"
            continue
        fi

        # Test integrity first, then extract. An empty password (-P '' / -p-)
        # makes protected archives fail instead of prompting.
        # For unzip, exit code 1 means warnings only (e.g. chmod not permitted).
        err=""
        rc=2
        if [[ "$tool" == unzip ]]; then
            if unzip -tqq -P '' "$archive"; then
                err=$(unzip -q -P '' "$archive" -d "$dest" 2>&1); rc=$?
            fi
        else
            if err=$(unrar t -idq -p- "$archive" 2>&1); then
                err=$(unrar x -idq -p- -o- "$archive" "$dest/" 2>&1) && rc=0
            fi
        fi
        if (( rc > 1 )) && [[ -n "$err" ]]; then echo "$err" >&2; fi

        if (( rc <= 1 )); then
            echo "[SUCCESS] Extracted $archive -> $dest"
            for f in "${files[@]}"; do
                if command rm -f -- "$f"; then
                    echo "[DELETED] $f"
                else
                    echo "[WARNING] Could not delete $f"
                fi
            done
        else
            echo "[FAILED]  Could not extract $archive (archive kept)"
        fi
    done

    [[ -z "$missing" ]]
}

