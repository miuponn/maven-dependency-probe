# Usage Examples

Practical examples for using the Maven Dependency Probe.

## Example 1: Basic Workflow

```bash
# 1. Configure your artifact
cp templates/examples/infinispan-probe.xml templates/probe-template.xml

# 2. Set versions to analyze
cat > config/versions.txt << EOF
13.0.0.Final
14.0.0.Final
15.0.0.Final
EOF

# 3. Run analysis
./run-all.sh

# 4. Review results
cat analysis/runtime-behavior-analysis.md
cat analysis/key-changes-*.txt
```

## Example 2: Validating Cleanup Targets

Check if cleanup patterns still match across versions:

```bash
for version_dir in output/*/; do
    version=$(basename "$version_dir")
    echo "=== $version ==="
    cat "$version_dir/cleanup-targets.txt"
    echo ""
done
```

If cleanup targets disappear in newer versions, update config/runtime-groups.yaml patterns.

## Example 3: Tracking Namespace Transitions

Monitor javax to jakarta migrations:

```bash
# View namespace analysis
cat analysis/namespace-analysis.txt

# Check specific version
grep -i "javax\|jakarta" output/13.0.0.Final/namespace-deps.txt
grep -i "javax\|jakarta" output/15.0.0.Final/namespace-deps.txt
```

## Example 4: Identifying Breaking Changes

```bash
# View key changes between versions
cat analysis/key-changes-v14-vs-v15.txt

# Focus on added/removed JARs
grep "^[+-].*\.jar$" analysis/diff-v14-vs-v15.txt
```

## Example 5: Custom Analysis Script

Create project-specific analysis:

```bash
cat > custom-analysis.sh << 'EOF'
#!/bin/bash

echo "Custom Analysis Report"
echo "====================="

for version_dir in output/*/; do
    version=$(basename "$version_dir")
    jar_count=$(wc -l < "$version_dir/copied-jars.txt")
    
    echo "$version: $jar_count JARs"
    
    # Check for specific patterns
    if grep -q "jakarta\." "$version_dir/namespace-deps.txt" 2>/dev/null; then
        echo "  - Uses Jakarta EE"
    fi
done
EOF

chmod +x custom-analysis.sh
./custom-analysis.sh
```

## Example 6: CI/CD Integration

```yaml
# .github/workflows/dependency-probe.yml
name: Dependency Analysis

on:
  schedule:
    - cron: '0 0 * * 0'  # Weekly

jobs:
  analyze:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Setup Java
        uses: actions/setup-java@v3
        with:
          java-version: '11'
      
      - name: Run probe
        run: ./run-all.sh
      
      - name: Upload results
        uses: actions/upload-artifact@v3
        with:
          name: analysis-results
          path: analysis/
```

## Tips

**Focus on differences:**
```bash
grep "^[+-]" analysis/diff-*.txt | grep "\.jar$"
```

**Search for patterns:**
```bash
grep -i "transaction" analysis/diff-*.txt
grep -i "netty" analysis/diff-*.txt
```

**Compare lockfiles:**
```bash
diff output/14.0.0.Final/lockfile.txt output/15.0.0.Final/lockfile.txt
```

## Common Patterns

**Cleanup targets missing in new version:**
- Check if dependencies were removed or renamed
- Update cleanup patterns in config/runtime-groups.yaml

**Namespace transition detected:**
- Document version where transition occurs
- Update compatibility requirements

**Major version bump:**
- Review upstream release notes
- Test for breaking changes