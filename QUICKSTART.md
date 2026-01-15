# Quick Start Guide

## Setup

First, make scripts executable:

```bash
chmod +x run-all.sh scripts/*.sh
```

## Running the Infinispan Example

To analyze Infinispan dependencies:

```bash
# 1. copy the Infinispan template
cp templates/examples/infinispan-probe.xml templates/probe-template.xml

# 2. Set Infinispan versions
cat > config/versions.txt << EOF
10.1.3.Final
13.0.22.Final
14.0.35.Final
15.0.21.Final
16.0.5
EOF

# 3. Run the analysis
./run-all.sh

# 4. View results
cat analysis/runtime-behavior-analysis.md
ls output/*/
```

## What Gets Generated

```
output/
├── 10.1.3.Final/
│   ├── dependency-tree.txt
│   ├── copied-jars.txt
│   ├── lockfile.txt
│   └── groups/
├── 13.0.22.Final/
├── 14.0.35.Final/
├── 15.0.21.Final/
└── 16.0.5/

analysis/
├── runtime-behavior-analysis.md
├── compatibility-matrix.txt
├── diff-*.txt
└── key-changes-*.txt
```

## Customizing for a Project

### 1. Different Artifact

Edit `templates/probe-template.xml`:

```xml
<dependency>
    <groupId>YOUR_GROUP_ID</groupId>
    <artifactId>YOUR_ARTIFACT_ID</artifactId>
    <version>${artifact.version}</version>
</dependency>
```

### 2. Different Versions

Edit `config/versions.txt`:

```
1.0.0
2.0.0
3.0.0
```

### 3. Custom Dependency Groups

Edit `config/runtime-groups.yaml`:

```yaml
groups:
  my-custom-group:
    description: "My dependencies"
    patterns:
      - "com\\.mycompany:"
      - "my-pattern"
```

## Some commands

```bash
# Clean previous results
rm -rf output/ analysis/

# Run full analysis
./run-all.sh

# Run just dependency probe
./scripts/run-probe.sh

# View specific version results
cat output/15.0.21.Final/summary.txt
ls output/15.0.21.Final/groups/

# Compare two versions
diff output/14.0.35.Final/lockfile.txt output/15.0.21.Final/lockfile.txt
```

## Troubleshooting

**Config not found:**
```bash
# Make sure you're in the project root
pwd  # Should show .../maven-probe
ls config/versions.txt  # Should exist
```

**Template not found:**
```bash
# Copy an example template
cp templates/examples/infinispan-probe.xml templates/probe-template.xml
```

**Maven errors:**
```bash
# Check Maven is installed
mvn -v

# Check logs
cat output/15.0.21.Final/mvn-tree.log