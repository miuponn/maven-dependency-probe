#!/bin/bash
# Maven Dependency Probe - Runtime Behavior Group Analysis

set -e

# Determine project root (parent of scripts directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSIONS_FILE="${PROJECT_ROOT}/config/versions.txt"
OUTPUT_DIR="${PROJECT_ROOT}/output"
ANALYSIS_DIR="${PROJECT_ROOT}/analysis"
CONFIG_FILE="${PROJECT_ROOT}/config/runtime-groups.yaml"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

mkdir -p "${ANALYSIS_DIR}"

VERSIONS=()
while IFS= read -r version || [ -n "$version" ]; do
    [[ "$version" =~ ^#.*$ ]] && continue
    [[ -z "$version" ]] && continue
    VERSIONS+=("$version")
done < "${VERSIONS_FILE}"

# helper that cleans the "messy" Maven output into a clean G:A:V:S format
prepare_clean_list() {
    local input=$1
    # 1. Strip ANSI color codes
    # 2. Strip leading whitespace
    # 3. Strip the file path (everything after :compile: or :runtime:)
    sed $'s/\e[[][^m]*m//g' "$input" | \
    sed 's/^[[:space:]]*//; s/:compile:.*//; s/:runtime:.*//; s/:jar:/ /; s/:bundle:/ /'
}

# Extract dependencies matching pattern
extract_group() {
    local version_dir=$1
    local pattern=$2
    local output_file=$3
    
    if [ -f "${version_dir}/dependency-list.txt" ]; then
        # Use cleaner to get "groupId:artifactId version"
        prepare_clean_list "${version_dir}/dependency-list.txt" | \
            grep -E "$pattern" | \
            awk '{print $1":"$2}' | \
            sort -u > "$output_file"
    else
        touch "$output_file"
    fi
}

# generate lockfile for deterministic comparison
generate_lockfile() {
    local version_dir=$1
    local version=$2
    local lockfile="${version_dir}/lockfile.txt"
    
    echo -e "${BLUE}Generating lockfile for ${version}...${NC}"
    
    if [ ! -f "${version_dir}/dependency-list.txt" ]; then
        echo "# No dependency list available" > "$lockfile"
        return
    fi
    
    {
        echo "# Version ${version} - Runtime Dependencies Lockfile"
        echo "# Generated: $(date +"%Y-%m-%d %H:%M:%S")"
        echo ""
        
        # Clean ANSI, remove comments, find scopes, and isolate G:A:V
        sed $'s/\e[[][^m]*m//g' "${version_dir}/dependency-list.txt" | \
            grep -E ":(compile|runtime)" | \
            sed 's/^[[:space:]]*//' | \
            sed -E 's/:jar:([^:]+):(compile|runtime):.*/:\1/' | \
            sort -u
    } > "$lockfile"
}

# Extract group patterns from YAML config
extract_group_patterns() {
    local group_name=$1
    local config_file="${CONFIG_FILE}"
    
    if [ ! -f "$config_file" ]; then
        echo ""
        return
    fi
    
    # Simple YAML parser: find group section and extract patterns
    awk -v group="$group_name" '
        /^  [a-z-]+:/ { current_group = $1; gsub(/:/, "", current_group) }
        current_group == group && /^      - / {
            gsub(/^      - "/, "");
            gsub(/"$/, "");
            print
        }
    ' "$config_file" | tr '\n' '|' | sed 's/|$//'
}

# Process versions
for v in "${VERSIONS[@]}"; do
    version_dir="${OUTPUT_DIR}/${v}"
    if [ ! -d "${version_dir}" ]; then
        echo -e "${YELLOW}⚠ Skipping ${v}: Directory not found${NC}"
        continue
    fi
    
    generate_lockfile "$version_dir" "$v"
    mkdir -p "${version_dir}/groups"
    
    # Read groups from config or use defaults
    if [ -f "${CONFIG_FILE}" ]; then
        # Extract group names from config
        group_names=$(awk '/^  [a-z-]+:/ && !/^  #/ { gsub(/:/, "", $1); print $1 }' "${CONFIG_FILE}" | grep -v "^groups$")
        
        for group_name in $group_names; do
            patterns=$(extract_group_patterns "$group_name")
            if [ -n "$patterns" ]; then
                extract_group "$version_dir" "$patterns" "${version_dir}/groups/${group_name}.txt"
            fi
        done
    else
        # Fallback to hardcoded defaults if no config
        echo -e "${YELLOW}⚠ No config file found, using default groups${NC}"
        extract_group "$version_dir" \
            "io\.netty:|org\.jgroups:|:.*-client-.*:|:.*-hotrod.*:" \
            "${version_dir}/groups/transport-networking.txt"
        
        extract_group "$version_dir" \
            "protostream:|:.*-commons:|jackson-core|jackson-databind|gson|javassist" \
            "${version_dir}/groups/marshalling-serialization.txt"
        
        extract_group "$version_dir" \
            "transaction-api|transaction:|javax\.cache:|jakarta\.cache:|javax\.annotation:|jakarta\.annotation:" \
            "${version_dir}/groups/transactions-specs.txt"
        
        extract_group "$version_dir" \
            "org\.jboss\.logging:|org\.slf4j:|log4j|logback" \
            "${version_dir}/groups/logging.txt"
    fi
done

# generate comparitive markdown report
REPORT="${ANALYSIS_DIR}/runtime-behavior-analysis.md"

{
    echo "# Runtime Behavior Group Analysis"
    echo ""
    echo "**Generated:** $(date +"%Y-%m-%d %H:%M:%S")"
    echo ""

    
    for group in transport-networking marshalling-serialization transactions-specs logging; do
        title=$(echo "$group" | tr '-' ' ' | sed -E 's/(^| )([a-z])/\U \2/g')
        echo "## $title"
        echo ""
        
        header="| Artifact |"
        divider="|----------|"
        for v in "${VERSIONS[@]}"; do
            header="${header} ${v} |"
            divider="${divider}-----------|"
        done
        echo "$header"
        echo "$divider"
        
        # Collect all unique artifacts in this group across all versions
        all_artifacts=$(mktemp)
        for v in "${VERSIONS[@]}"; do
            gfile="${OUTPUT_DIR}/${v}/groups/${group}.txt"
            [ -f "$gfile" ] && awk -F: '{print $1":"$2}' "$gfile" >> "$all_artifacts"
        done
        
        sort -u "$all_artifacts" | while IFS= read -r artifact; do
            row="| ${artifact} |"
            for v in "${VERSIONS[@]}"; do
                gfile="${OUTPUT_DIR}/${v}/groups/${group}.txt"
                ver=$(grep "^${artifact}:" "$gfile" 2>/dev/null | awk -F: '{print $3}' | head -1 || true)
                row="${row} ${ver:- - } |"
            done
            echo "$row"
        done
        rm -f "$all_artifacts"
        echo ""
        
        # Comparison logic for consecutive versions
        echo "### Changes in $title"
        for (( i=0; i<${#VERSIONS[@]}-1; i++ )); do
            v1="${VERSIONS[i]}"
            v2="${VERSIONS[i+1]}"
            f1="${OUTPUT_DIR}/${v1}/groups/${group}.txt"
            f2="${OUTPUT_DIR}/${v2}/groups/${group}.txt"
            
            if [ -f "$f1" ] && [ -f "$f2" ]; then
                diff_out=$(diff -u <(sort "$f1") <(sort "$f2") | grep -E "^[+-][^+-]" || true)
                if [ -n "$diff_out" ]; then
                    echo "**${v1} → ${v2}:**"
                    echo '```diff'
                    echo "$diff_out"
                    echo '```'
                    echo ""
                fi
            fi
        done
        echo "---"
        echo ""
    done
    
    # Lockfile comparison summary
    echo "## Global Dependency Drift (Lockfile Comparison)"
    for (( i=0; i<${#VERSIONS[@]}-1; i++ )); do
        v1="${VERSIONS[i]}"; v2="${VERSIONS[i+1]}"
        l1="${OUTPUT_DIR}/${v1}/lockfile.txt"; l2="${OUTPUT_DIR}/${v2}/lockfile.txt"
        
        if [ -f "$l1" ] && [ -f "$l2" ]; then
            echo "### ${v1} → ${v2}"
            add=$(comm -13 <(grep -v "^#" "$l1" | sort) <(grep -v "^#" "$l2" | sort) | wc -l)
            rem=$(comm -23 <(grep -v "^#" "$l1" | sort) <(grep -v "^#" "$l2" | sort) | wc -l)
            echo "- **Artifacts Added:** ${add}"
            echo "- **Artifacts Removed:** ${rem}"
            echo ""
        fi
    done
} > "$REPORT"

echo -e "${GREEN}✓ Analysis Complete: ${REPORT}${NC}"