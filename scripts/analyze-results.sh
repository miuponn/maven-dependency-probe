#!/bin/bash
# Maven Dependency Probe - Analyzes and compares probe results across versions

set -e

# Determine project root (parent of scripts directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSIONS_FILE="${PROJECT_ROOT}/config/versions.txt"
OUTPUT_DIR="${PROJECT_ROOT}/output"
ANALYSIS_DIR="${PROJECT_ROOT}/analysis"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' 

mkdir -p "${ANALYSIS_DIR}"

echo -e "${BLUE}=========================================="
echo "Maven Dependency Version Comparison"
echo "==========================================${NC}"
echo ""

if [ ! -f "${VERSIONS_FILE}" ]; then
    echo -e "${RED}ERROR: versions.txt file not found in ${SCRIPT_DIR}${NC}"
    echo "Please create a versions.txt file with the versions you want to compare"
    exit 1
fi

VERSIONS=()
while IFS= read -r version || [ -n "$version" ]; do
    [[ "$version" =~ ^#.*$ ]] && continue  # Skip comment lines
    [[ -z "$version" ]] && continue # Skip empty lines
    VERSIONS+=("$version") # Add version to array
done < "${VERSIONS_FILE}"

if [ ${#VERSIONS[@]} -eq 0 ]; then
    echo -e "${RED}ERROR: No versions found in ${VERSIONS_FILE}${NC}"
    exit 1
fi


if [ ! -d "${OUTPUT_DIR}" ] || [ -z "$(ls -A ${OUTPUT_DIR} 2>/dev/null)" ]; then
    echo -e "${RED}ERROR: No probe results found in ${OUTPUT_DIR}${NC}"
    echo "Please run ./run-probe.sh first"
    exit 1
fi

compare_versions() {
    local v1=$1
    local v2=$2
    local output_file="${ANALYSIS_DIR}/diff-${v1}-vs-${v2}.txt"
    
    echo -e "${BLUE}Comparing ${v1} vs ${v2}...${NC}"
    
    if [ ! -d "${OUTPUT_DIR}/${v1}" ]; then
        echo -e "${YELLOW}⚠ Version ${v1} not found, skipping comparison${NC}"
        return
    fi
    
    if [ ! -d "${OUTPUT_DIR}/${v2}" ]; then
        echo -e "${YELLOW}⚠ Version ${v2} not found, skipping comparison${NC}"
        return
    fi
    
    {
        echo "=========================================="
        echo "Version ${v1} vs ${v2} Comparison"
        echo "Generated: $(date +"%Y-%m-%d %H:%M:%S")"
        echo "=========================================="
        echo ""
        
        echo "=== SUMMARY COMPARISON ==="
        echo ""
        echo "--- Version ${v1} Summary ---"
        cat "${OUTPUT_DIR}/${v1}/summary.txt" 2>/dev/null || echo "Summary not available"
        echo ""
        echo "--- Version ${v2} Summary ---"
        cat "${OUTPUT_DIR}/${v2}/summary.txt" 2>/dev/null || echo "Summary not available"
        echo ""
        echo ""
        
        echo "=== DEPENDENCY TREE DIFFERENCES ==="
        echo ""
        echo "Legend: Lines starting with '-' are in ${v1} only"
        echo "        Lines starting with '+' are in ${v2} only"
        echo ""
        diff -u "${OUTPUT_DIR}/${v1}/dependency-tree.txt" \
                "${OUTPUT_DIR}/${v2}/dependency-tree.txt" 2>/dev/null || \
            echo "No differences or files not available"
        echo ""
        echo ""
        
        echo "=== JAR LIST DIFFERENCES ==="
        echo ""
        diff -u "${OUTPUT_DIR}/${v1}/copied-jars.txt" \
                "${OUTPUT_DIR}/${v2}/copied-jars.txt" 2>/dev/null || \
            echo "No differences or files not available"
        echo ""
        echo ""
        
        echo "=== CLEANUP TARGET DIFFERENCES ==="
        echo ""
        diff -u "${OUTPUT_DIR}/${v1}/cleanup-targets.txt" \
                "${OUTPUT_DIR}/${v2}/cleanup-targets.txt" 2>/dev/null || \
            echo "No differences or files not available"
        echo ""
        echo ""
        
        echo "=== NAMESPACE DEPENDENCY DIFFERENCES ==="
        echo ""
        diff -u "${OUTPUT_DIR}/${v1}/namespace-deps.txt" \
                "${OUTPUT_DIR}/${v2}/namespace-deps.txt" 2>/dev/null || \
            echo "No differences or files not available"
        echo ""
        
    } > "${output_file}"
    
    echo -e "${GREEN}✓ Saved to: ${output_file}${NC}"
}

extract_key_changes() {
    local v1=$1
    local v2=$2
    local diff_file="${ANALYSIS_DIR}/diff-${v1}-vs-${v2}.txt"
    local summary_file="${ANALYSIS_DIR}/key-changes-${v1}-vs-${v2}.txt"
    
    if [ ! -f "${diff_file}" ]; then
        return
    fi
    
    # Extract added and removed JARs
    local added_jars=$(mktemp)
    local removed_jars=$(mktemp)
    
    grep "^+[^+]" "${diff_file}" | grep "\.jar$" | sed 's/^+//' | tr -d ' ' > "$added_jars"
    grep "^-[^-]" "${diff_file}" | grep "\.jar$" | sed 's/^-//' | tr -d ' ' > "$removed_jars"
    
    {
        echo "Key Changes: ${v1} → ${v2}"
        echo "========================================"
        echo ""
        # Analyze version bumps vs true changes
        echo "=== VERSION BUMPS (Same Artifact, Different Version) ==="
        echo ""
        
        local found_bumps=false

        # Helper function to generate a signature: artifact-name + classifier (removes version)
        # Regex matches a hyphen followed by a digit and any characters up to the next hyphen or the .jar extension.

        get_jar_sig() {
            echo "$1" | sed -E 's/-[0-9][0-9.-]*[A-Za-z0-9]*//'
        }

        while IFS= read -r removed; do
            local sig_removed=$(get_jar_sig "$removed")
            
            # Check if similar artifact exists in added with different version
            while IFS= read -r added; do
                local sig_added=$(get_jar_sig "$added")
                
                # Only consider a jar bumped if the signature (name + arch) matches exactly
                if [ "$sig_removed" = "$sig_added" ]; then
                    echo "  $removed → $added"
                    found_bumps=true
                    # Mark processed
                    echo "$removed" >> "${removed_jars}.processed"
                    echo "$added" >> "${added_jars}.processed"
                    break
                fi
            done < "$added_jars"
        done < "$removed_jars"
        
        [ "$found_bumps" = false ] && echo "  None detected"
        echo
        
        # Analyze artifact renames/replacements
        echo "=== ARTIFACT RENAMES/REPLACEMENTS (Pattern Changes) ==="
        echo ""
        local found_renames=false
        
        # Check for common rename patterns
        while IFS= read -r removed; do
            if grep -q "^${removed}$" "${removed_jars}.processed" 2>/dev/null; then continue; fi
            
            while IFS= read -r added; do
                if grep -q "^${added}$" "${added_jars}.processed" 2>/dev/null; then continue; fi
                
                # Check for javax -> jakarta or jboss -> jakarta
                if [[ ("$removed" == *"javax"* || "$removed" == *"jboss"*) && "$added" == *"jakarta"* ]]; then
                    
                    # Extract the core keyword (e.g., 'transaction' from 'javax.transaction' or 'jboss-transaction')
                    local keyword=$(echo "$removed" | sed -E 's/(javax\.|jboss-)//' | cut -d- -f1)
                    
                    if [[ "$added" == *"$keyword"* ]]; then
                        echo "  [Legacy replacement] $removed → $added"
                        found_renames=true
                        echo "$removed" >> "${removed_jars}.processed"
                        echo "$added" >> "${added_jars}.processed"
                        break
                    fi
                fi
            done < "$added_jars"
        done < "$removed_jars"
        
        if [ "$found_renames" = false ]; then
            echo "  None detected"
        fi
        echo ""
        
        # True additions
        echo "=== TRULY NEW ARTIFACTS ==="
        echo ""
        local found_new=false
        while IFS= read -r added; do
            if ! grep -q "^${added}$" "${added_jars}.processed" 2>/dev/null; then
                echo "  + $added"
                found_new=true
            fi
        done < "$added_jars"
        [ "$found_new" = false ] && echo "  None"
        echo ""

        # --- TRULY REMOVED ---
        echo "=== TRULY REMOVED ARTIFACTS ==="
        echo ""
        local found_removed=false
        while IFS= read -r removed; do
            if ! grep -q "^${removed}$" "${removed_jars}.processed" 2>/dev/null; then
                echo "  - $removed"
                found_removed=true
            fi
        done < "$removed_jars"
        [ "$found_removed" = false ] && echo "  None"
        echo ""

    } > "${summary_file}"
    
    rm -f "$added_jars" "$removed_jars" "${added_jars}.processed" "${removed_jars}.processed"
    echo -e "${GREEN}✓ Key changes extracted to: ${summary_file}${NC}"
}

# Optional: Check for cleanup target consistency
# This function can be customized per project to validate cleanup logic
check_cleanup_consistency() {
    local version=$1
    local version_dir="${OUTPUT_DIR}/${version}"
    local cleanup_report="${ANALYSIS_DIR}/cleanup-check-${version}.txt"
    
    [ ! -d "$version_dir" ] && return
    [ ! -f "${version_dir}/cleanup-targets.txt" ] && return

    {
        echo "Cleanup Target Analysis: ${version}"
        echo "======================================================"
        echo ""
        
        local cleanup_count=$(grep -v "^#" "${version_dir}/cleanup-targets.txt" | wc -l | tr -d ' ')
        echo "Cleanup targets identified: ${cleanup_count}"
        
        if [ "$cleanup_count" -gt 0 ]; then
            echo ""
            echo "Targets:"
            grep -v "^#" "${version_dir}/cleanup-targets.txt"
        fi

    } > "${cleanup_report}"
}

echo -e "${BLUE}Checking cleanup target consistency...${NC}"
for version in "${VERSIONS[@]}"; do
    check_cleanup_consistency "$version"
done

# Compare consecutive versions
echo -e "${YELLOW}Comparing consecutive major versions...${NC}"
echo ""

for (( i=0; i<${#VERSIONS[@]}-1; i++ )); do
    V_CURRENT="${VERSIONS[i]}"
    V_NEXT="${VERSIONS[i+1]}"

    compare_versions "${V_CURRENT}" "${V_NEXT}"
    extract_key_changes "${V_CURRENT}" "${V_NEXT}"
    echo ""
done

# Comprehensive namespace analysis
echo -e "${BLUE}Analyzing namespace transitions (javax vs jakarta)...${NC}"
{
    echo "=========================================="
    echo "Namespace Analysis Across All Versions"
    echo "Generated: $(date +"%Y-%m-%d %H:%M:%S")"
    echo "=========================================="
    echo ""
    echo "This analysis tracks javax.* and jakarta.* dependencies"
    echo "to identify the namespace transition point."
    echo ""
    
    for version in "${VERSIONS[@]}"; do
        version_dir="${OUTPUT_DIR}/${version}"
        if [ -d "${version_dir}" ]; then
            echo "--- ${version} ---"
            if [ -f "${version_dir}/namespace-deps.txt" ]; then
                cat "${version_dir}/namespace-deps.txt"
            else
                echo "No namespace analysis available"
            fi
            echo ""
        fi
    done
    
    echo ""
    echo "=== ANALYSIS SUMMARY ==="
    echo ""
    echo "javax.* packages typically appear in versions 12 and below"
    echo "jakarta.* packages typically appear in versions 13+"
    echo ""
    echo "Key transition artifacts to watch:"
    echo "  - javax.transaction → jakarta.transaction"
    echo "  - javax.cache → jakarta.cache (if applicable)"
    echo "  - javax.annotation → jakarta.annotation"
    echo ""
    
} > "${ANALYSIS_DIR}/namespace-analysis.txt"

echo -e "${GREEN}✓ Namespace analysis saved to: ${ANALYSIS_DIR}/namespace-analysis.txt${NC}"
echo ""

# version compatibility matrix
echo -e "${BLUE}Generating version compatibility matrix...${NC}"
{
    echo "=========================================="
    echo "Version Compatibility Matrix"
    echo "=========================================="
    echo ""
    
    printf "%-20s | %-15s | %-15s | %-20s\n" "Version" "Total JARs" "Cleanup Targets" "Namespace"
    echo "-----------|-----------------|-----------------|---------------------"
    
    for version in "${VERSIONS[@]}"; do
        version_dir="${OUTPUT_DIR}/${version}"
        if [ -d "${version_dir}" ] && [ -f "${version_dir}/summary.txt" ]; then
            total_jars=$(grep "Total JARs:" "${version_dir}/summary.txt" | cut -d: -f2 | tr -d ' ')
            cleanup=$(grep "Cleanup Targets:" "${version_dir}/summary.txt" | cut -d: -f2 | tr -d ' ')
            namespace=$(grep "Namespace Dependencies:" "${version_dir}/summary.txt" | cut -d: -f2 | tr -d ' ')
            
            # Namespace type
            if [ -f "${version_dir}/namespace-deps.txt" ]; then
                if grep -q "jakarta\." "${version_dir}/namespace-deps.txt" 2>/dev/null; then
                    ns_type="jakarta"
                elif grep -q "javax\." "${version_dir}/namespace-deps.txt" 2>/dev/null; then
                    ns_type="javax"
                else
                    ns_type="none"
                fi
            else
                ns_type="unknown"
            fi
            
            printf "%-20s | %-15s | %-15s | %-20s\n" "$version" "$total_jars" "$cleanup" "$ns_type"
        fi
    done
    
} > "${ANALYSIS_DIR}/compatibility-matrix.txt"

echo -e "${GREEN}✓ Compatibility matrix saved to: ${ANALYSIS_DIR}/compatibility-matrix.txt${NC}"
echo ""

# Runtime behavior group analysis
echo -e "${BLUE}Analyzing runtime behavior groups...${NC}"
"${SCRIPT_DIR}/analyze-runtime-groups.sh"
echo ""


echo ""
echo -e "${BLUE}=========================================="
echo "Analysis Complete!"
echo "==========================================${NC}"
echo ""
echo -e "${GREEN}Generated files:${NC}"
echo "  • Diff reports: ${ANALYSIS_DIR}/diff-*-vs-*.txt"
echo "  • Key changes: ${ANALYSIS_DIR}/key-changes-*.txt"
echo "  • Namespace analysis: ${ANALYSIS_DIR}/namespace-analysis.txt"
echo "  • Compatibility matrix: ${ANALYSIS_DIR}/compatibility-matrix.txt"
echo "  • Runtime behavior analysis: ${ANALYSIS_DIR}/runtime-behavior-analysis.md"
echo "  • Lockfiles: output/*/lockfile.txt"
echo ""
echo -e "${BLUE}Next steps:${NC}"
echo "  1. Review ${ANALYSIS_DIR}/runtime-behavior-analysis.md for critical runtime changes"
echo "  2. Check ${ANALYSIS_DIR}/findings-report.md for complete analysis"
echo "  3. Compare lockfiles (output/*/lockfile.txt) for dependency drift"
echo "  4. Make decisions on script enhancements vs documentation"
echo "  5. Update infinispan-client-setup.sh accordingly"
echo ""