# Maven Dependency Probe

A generic, reusable tool for analyzing Maven dependency trees across multiple versions.

## What this probe does:

- outputs transitive dependency resolution
- creates diff reports between versions
- categorize dependencies by type (networking, logging, etc.)
- creates deterministic dependency snapshots (lockfiles)
- track changes across versions with compatibility matrix
- monitor javax to jakarta namespace transitions

## Quick Start

### 1. Setup

```bash
# Copy an example template or create a custom one
cp templates/examples/infinispan-probe.xml templates/probe-template.xml

# Configure versions to test
cat > config/versions.txt << EOF
1.0.0
2.0.0
3.0.0
EOF
```

### 2. Run

```bash
./run-all.sh
```

### 3. Review Results

```bash
# Main analysis report
cat analysis/runtime-behavior-analysis.md

# Version comparison matrix
cat analysis/compatibility-matrix.txt

# Detailed diffs
ls analysis/diff-*.txt
```

## Use Cases

### Infinispan Client Analysis
Track dependency changes in Infinispan client across versions to validate setup scripts.

### Spring Boot Starter Analysis
Monitor transitive dependencies in Spring Boot starters across releases.

### Any Maven Artifact
Analyze any Maven artifact's dependency tree evolution.

## Directory Structure

```
maven-probe/
├── config/
│   ├── versions.txt              # Versions to analyze
│   └── runtime-groups.yaml       # Dependency grouping patterns
├── templates/
│   ├── probe-template.xml        # Your POM template (EDIT THIS)
│   └── examples/                 # Example templates
│       └── infinispan-probe.xml
├── scripts/                      # Probe engine (reusable)
│   ├── run-probe.sh
│   ├── analyze-results.sh
│   └── analyze-runtime-groups.sh
├── output/                       # Generated results (gitignored)
│   └── <version>/
│       ├── dependency-tree.txt
│       ├── copied-jars.txt
│       ├── lockfile.txt
│       └── groups/
└── analysis/                     # Reports (gitignored)
    ├── runtime-behavior-analysis.md
    ├── compatibility-matrix.txt
    └── diff-*.txt
```

## Configuration

### POM Template

Edit `templates/probe-template.xml`:

```xml
<dependency>
    <groupId>YOUR_GROUP_ID</groupId>
    <artifactId>YOUR_ARTIFACT_ID</artifactId>
    <version>${artifact.version}</version>
</dependency>
```

### Versions

Edit `config/versions.txt`:

```
13.0.0.Final
14.0.0.Final
15.0.0.Final
```

### Runtime Groups

Edit `config/runtime-groups.yaml` to customize dependency categorization:

```yaml
groups:
  my-group:
    description: "My custom group"
    patterns:
      - "com\\.mycompany:"
      - "my-pattern"
```

## Generated Reports

**Runtime Behavior Analysis** (`analysis/runtime-behavior-analysis.md`)
- Dependency groups by category
- Version-to-version changes
- Global dependency drift

**Compatibility Matrix** (`analysis/compatibility-matrix.txt`)
- Total JARs per version
- Cleanup targets
- Namespace transitions

**Version Diffs** (`analysis/diff-v1-vs-v2.txt`)
- Dependency tree differences
- JAR list changes
- Cleanup target changes

**Lockfiles** (`output/<version>/lockfile.txt`)
- Deterministic dependency lists for reproducibility

## Advanced Usage

### Custom Cleanup Patterns

Edit `config/runtime-groups.yaml`:

```yaml
cleanup_patterns:
  - "unwanted-lib-.*\\.jar"
  - "test-.*\\.jar"
```

### Namespace Tracking

The probe automatically tracks javax → jakarta transitions. Configure patterns in `config/runtime-groups.yaml`:

```yaml
namespace_patterns:
  javax:
    - "javax\\."
  jakarta:
    - "jakarta\\."
```

### Multiple Artifact Analysis

Create multiple template files and swap them:

```bash
# Analyze artifact A
cp templates/examples/artifact-a.xml templates/probe-template.xml
./run-all.sh

# Analyze artifact B
cp templates/examples/artifact-b.xml templates/probe-template.xml
./run-all.sh
```

## Examples

See [SETUP.md](SETUP.md) for detailed configuration examples including:
- Infinispan Client
- Open Liberty Features
- Spring Boot Starters
- Generic Maven artifacts

## Troubleshooting

**Scripts can't find config files**
- Run `./run-all.sh` from the project root directory

**Maven can't resolve artifact**
- Verify groupId, artifactId, and versions in Maven Central
- Check `output/<version>/mvn-*.log` for errors

**No output generated**
- Ensure `config/versions.txt` has valid versions
- Check Maven and Java are installed: `mvn -v` and `java -version`

## Requirements

- Maven 3.6+
- Java 8 or 11+
- Bash shell

## Design Principles

The probe is designed to be generic and extensible:
- Core scripts in `scripts/` remain product-agnostic
- Product-specific logic goes in `config/` and `templates/`
- Example templates in `templates/examples/`

## See Also

- [SETUP.md](SETUP.md) - Detailed setup instructions
- [QUICKSTART.md](QUICKSTART.md) - Quick reference guide