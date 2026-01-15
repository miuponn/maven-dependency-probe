#!/bin/bash
# Maven Dependency Probe: Runs dependency analysis for each version

set -e

# Determine project root (parent of scripts directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUTPUT_DIR="${PROJECT_ROOT}/output"
VERSIONS_FILE="${PROJECT_ROOT}/config/versions.txt"
TEMPLATE_POM="${PROJECT_ROOT}/templates/probe-template.xml"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

check_prerequisites() {
    echo -e "${BLUE}Checking prerequisites...${NC}"
    if ! command -v mvn &> /dev/null; then echo -e "${RED}ERROR: Maven not found${NC}"; exit 1; fi
    if ! command -v java &> /dev/null; then echo -e "${RED}ERROR: Java not found${NC}"; exit 1; fi
    if [ ! -f "${VERSIONS_FILE}" ]; then echo -e "${RED}ERROR: versions.txt not found${NC}"; exit 1; fi
    if [ ! -f "${TEMPLATE_POM}" ]; then echo -e "${RED}ERROR: probe-template.xml not found${NC}"; exit 1; fi
    echo -e "${GREEN}✓ Prerequisites met${NC}\n"
}

mkdir -p "${OUTPUT_DIR}"
check_prerequisites

echo -e "${BLUE}=========================================="
echo "Maven Dependency Probe"
echo "==========================================${NC}\n"

total_versions=0
successful_versions=0
failed_versions=0

while IFS= read -r version || [ -n "$version" ]; do
    [[ "$version" =~ ^#.*$ ]] && continue
    [[ -z "$version" ]] && continue
    
    total_versions=$((total_versions + 1))
    
    echo -e "${YELLOW}=========================================="
    echo "Testing version: ${version}"
    echo "==========================================${NC}"
    
    version_dir="${OUTPUT_DIR}/${version}"
    mkdir -p "${version_dir}"
    
    (
        # Replace version placeholder in template
        sed "s/VERSION_PLACEHOLDER/${version}/g" "${TEMPLATE_POM}" > "${version_dir}/pom.xml"
        cd "${version_dir}"
        
        version_success=true
        TARGET_JAR_DIR="./target/jars"
        
        echo -e "${BLUE}Generating dependency trees...${NC}"
        mvn dependency:tree -DoutputFile=dependency-tree-verbose.txt -Dverbose=true > mvn-tree.log 2>&1 || version_success=false
        mvn dependency:tree -DoutputFile=dependency-tree.txt > mvn-tree-resolved.log 2>&1 || version_success=false
        
        echo -e "${BLUE}Listing dependencies...${NC}"
        mvn dependency:list -DoutputFile=dependency-list.txt -DoutputAbsoluteArtifactFilename=true -DincludeScope=runtime > mvn-list.log 2>&1 || version_success=false
        
        echo -e "${BLUE}Copying dependencies...${NC}"
        mvn dependency:copy-dependencies -DoutputDirectory="./jars" -DincludeScope=runtime > mvn-copy.log 2>&1 || version_success=false
        
        # Cataloging
        jar_count=0
        if [ -d "${TARGET_JAR_DIR}" ]; then
            ls -1 "${TARGET_JAR_DIR}" | sort > copied-jars.txt
            jar_count=$(wc -l < copied-jars.txt | tr -d ' ')
            
            # Use cleanup patterns from config if available, otherwise use defaults
            if [ -f "${PROJECT_ROOT}/config/runtime-groups.yaml" ] && grep -q "cleanup_patterns:" "${PROJECT_ROOT}/config/runtime-groups.yaml"; then
                # Extract patterns from YAML and convert escaped backslashes
                patterns=$(grep -A 10 "cleanup_patterns:" "${PROJECT_ROOT}/config/runtime-groups.yaml" | \
                    grep "^  -" | \
                    sed 's/^  - "//' | \
                    sed 's/"$//' | \
                    sed 's/\\\\/\\/g' | \
                    tr '\n' '|' | \
                    sed 's/|$//')
                if [ -n "$patterns" ]; then
                    grep -E "$patterns" copied-jars.txt > cleanup-targets.txt 2>/dev/null || echo "# No cleanup targets found" > cleanup-targets.txt
                else
                    echo "# No cleanup patterns configured" > cleanup-targets.txt
                fi
            else
                # Default patterns for backward compatibility
                grep -E "(jboss-transaction-api.*\.jar|reactive-streams-.*\.jar|rxjava-.*\.jar)" copied-jars.txt > cleanup-targets.txt 2>/dev/null || echo "# No cleanup targets found" > cleanup-targets.txt
            fi
        else
            echo "# No JARs directory found" > copied-jars.txt
            echo "# No JARs directory found" > cleanup-targets.txt
        fi
        cleanup_count=$(grep -v "^#" cleanup-targets.txt | wc -l | tr -d ' ')

        # Namespace check
        if [ -f "dependency-list.txt" ]; then
            grep -iE "javax\.|jakarta\." dependency-list.txt > namespace-deps.txt 2>/dev/null || echo "# No javax/jakarta dependencies found" > namespace-deps.txt
        else
            echo "# No dependency-list.txt found" > namespace-deps.txt
        fi
        namespace_count=$(grep -v "^#" namespace-deps.txt | wc -l | tr -d ' ')
        
        cat > summary.txt << EOF
Infinispan Version: ${version}
Test Date: $(date +"%Y-%m-%d %H:%M:%S")
Total JARs: ${jar_count}
Cleanup Targets: ${cleanup_count}
Namespace Dependencies: ${namespace_count}
Status: $([ "$version_success" = true ] && echo "SUCCESS" || echo "FAILED")
EOF
        [ "$version_success" = true ]
    ) && {
        successful_versions=$((successful_versions + 1))
        echo -e "${GREEN}✓ Completed analysis for version ${version}${NC}"
    } || {
        failed_versions=$((failed_versions + 1))
        echo -e "${RED}✗ Analysis failed for version ${version}${NC}"
    }
    
    echo ""
done < "${VERSIONS_FILE}"

# Final summary
echo -e "${BLUE}=========================================="
echo "Probe Execution Summary"
echo "==========================================${NC}"
echo -e "Total versions tested: ${total_versions}"
echo -e "${GREEN}Successful: ${successful_versions}${NC}"
[ "$failed_versions" -gt 0 ] && echo -e "${RED}Failed: ${failed_versions}${NC}"

echo -e "\n${BLUE}Next steps:${NC}"
echo "  1. Run ./analyze-results.sh to compare versions"
echo "  2. Review analysis/findings-report.md"
echo "  3. Check output/*/summary.txt for quick overview" 
echo ""

[ "$failed_versions" -gt 0 ] && exit 1
exit 0