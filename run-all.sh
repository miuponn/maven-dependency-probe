#!/bin/bash
# Maven Dependency Probe - Complete Analysis Pipeline

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BLUE='\033[0;34m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}╔════════════════════════════════════════════════════════╗"
echo -e "║   Maven Dependency Probe - Full Analysis Pipeline     ║"
echo -e "╚════════════════════════════════════════════════════════╝${NC}\n"

# Check if config exists
if [ ! -f "${SCRIPT_DIR}/config/versions.txt" ]; then
    echo -e "${RED}ERROR: config/versions.txt not found${NC}"
    echo "Please create config/versions.txt with versions to analyze"
    exit 1
fi

if [ ! -f "${SCRIPT_DIR}/templates/probe-template.xml" ]; then
    echo -e "${RED}ERROR: templates/probe-template.xml not found${NC}"
    echo "Please create a POM template in templates/"
    exit 1
fi

# 1. Run the Maven Probe
echo -e "${BLUE}[Step 1/3] Running Dependency Probe${NC}"
echo -e "${YELLOW}→ Downloading JARs and generating dependency trees...${NC}"
bash "${SCRIPT_DIR}/scripts/run-probe.sh"
echo ""

# 2. Run Group Analysis (Generates Lockfiles & Group MD)
echo -e "${BLUE}[Step 2/3] Analyzing Runtime Groups${NC}"
echo -e "${YELLOW}→ Categorizing dependencies and generating lockfiles...${NC}"
bash "${SCRIPT_DIR}/scripts/analyze-runtime-groups.sh"
echo ""

# 3. Run Comparison
echo -e "${BLUE}[Step 3/3] Generating Comparison Reports${NC}"
echo -e "${YELLOW}→ Creating diffs and analysis reports...${NC}"
bash "${SCRIPT_DIR}/scripts/analyze-results.sh"
echo ""

echo -e "${GREEN}╔════════════════════════════════════════════════════════╗"
echo -e "║              ✓ ALL TASKS COMPLETE!                     ║"
echo -e "╚════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE} Generated Reports:${NC}"
echo -e "   • Runtime Analysis:    ${GREEN}analysis/runtime-behavior-analysis.md${NC}"
echo -e "   • Compatibility Matrix: ${GREEN}analysis/compatibility-matrix.txt${NC}"
echo -e "   • Version Diffs:        ${GREEN}analysis/diff-*.txt${NC}"
echo -e "   • Lockfiles:            ${GREEN}output/*/lockfile.txt${NC}"
echo ""