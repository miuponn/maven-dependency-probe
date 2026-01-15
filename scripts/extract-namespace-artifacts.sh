#!/bin/bash
# Maven Dependency Probe - Extract namespace-related artifacts from version directories

set -e

# Determine project root (parent of scripts directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSIONS_FILE="${PROJECT_ROOT}/config/versions.txt"
OUTPUT_DIR="${PROJECT_ROOT}/output"

if [ ! -f "${VERSIONS_FILE}" ]; then
    echo "ERROR: versions.txt not found."
    exit 1
fi

VERSIONS=()
while IFS= read -r v || [ -n "$v" ]; do
    [[ "$v" =~ ^#.*$ ]] && continue
    [[ -z "$v" ]] && continue
    VERSIONS+=("$v")
done < "${VERSIONS_FILE}"

# Extract version from artifacts
get_artifact_version() {
    local lockfile=$1
    local pattern=$2
    if [ -f "$lockfile" ]; then
        grep -E "$pattern" "$lockfile" | head -1 | awk -F: '{print $3}'
    fi
}

# Helper to check the trio of legacy/modern/jboss
resolve_ns() {
    local lockfile=$1
    local javax_p=$2
    local jakarta_p=$3
    local jboss_p=$4

    local v_jak=$(get_artifact_version "$lockfile" "$jakarta_p")
    local v_jax=$(get_artifact_version "$lockfile" "$javax_p")
    local v_jbs="-"
    [ -n "$jboss_p" ] && v_jbs=$(get_artifact_version "$lockfile" "$jboss_p")

    if [ -n "$v_jak" ]; then echo "jakarta:$v_jak";
    elif [ -n "$v_jax" ]; then echo "javax:$v_jax";
    elif [ -n "$v_jbs" ] && [ "$v_jbs" != "-" ]; then echo "jboss:$v_jbs";
    else echo "-"; fi
}

echo "Namespace Artifact Versions Across All Versions"
echo "================================================"
echo ""

# generate console table
fmt_string="%-20s"
for v in "${VERSIONS[@]}"; do fmt_string+=" | %-22s"; done
fmt_string+="\n"

printf "$fmt_string" "Artifact" "${VERSIONS[@]}"
divider="--------------------"
for v in "${VERSIONS[@]}"; do divider+="|-----------------------"; done
echo "$divider"

# Define rows: Name | javax_regex | jakarta_regex | jboss_regex
rows=(
    "transaction-api|javax\.transaction:javax\.transaction-api|jakarta\.transaction:jakarta\.transaction-api|jboss-transaction-api"
    "cache-api|javax\.cache:cache-api|jakarta\.cache:jakarta\.cache-api|"
    "annotation-api|javax\.annotation:javax\.annotation-api|jakarta\.annotation:jakarta\.annotation-api|"
)

for row in "${rows[@]}"; do
    IFS='|' read -r name jax jak jbs <<< "$row"
    printf "%-20s |" "$name"
    for v in "${VERSIONS[@]}"; do
        val=$(resolve_ns "${OUTPUT_DIR}/${v}/lockfile.txt" "$jax" "$jak" "$jbs")
        printf " %-22s |" "$val"
    done
    echo ""
done

echo ""
echo "For findings-report.md 'Affected Artifacts' table:"
echo "---------------------------------------------------"
echo ""

# generate markdown table
md_header="| Artifact |"
md_divider="|----------|"
for v in "${VERSIONS[@]}"; do
    md_header+=" ${v} |"
    md_divider+="------------|"
done
echo "$md_header Notes |"
echo "$md_divider-------|"

# Row Notes
declare -A notes
notes["transaction-api"]="Namespace transition"
notes["cache-api"]="JCache API"
notes["annotation-api"]="Common Annotations"

for row in "${rows[@]}"; do
    IFS='|' read -r name jax jak jbs <<< "$row"
    printf "| %-15s |" "$name"
    for v in "${VERSIONS[@]}"; do
        val=$(resolve_ns "${OUTPUT_DIR}/${v}/lockfile.txt" "$jax" "$jak" "$jbs")
        printf " %s |" "$val"
    done
    echo " ${notes[$name]} |"
done

echo ""
echo "Copy the Markdown table above into your findings-report.md"