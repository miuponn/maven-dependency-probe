# Setup Guide

## Quick Setup

### 1. Configure Your Artifact

Edit `templates/probe-template.xml` and replace the placeholder dependency:

```xml
<dependency>
    <groupId>YOUR_GROUP_ID</groupId>
    <artifactId>YOUR_ARTIFACT_ID</artifactId>
    <version>${artifact.version}</version>
</dependency>
```

**Or** copy an example template:

```bash
# For Infinispan
cp templates/examples/infinispan-probe.xml templates/probe-template.xml

# For Open Liberty
cp templates/examples/openliberty-probe.xml templates/probe-template.xml
```

### 2. Configure Versions

Edit `config/versions.txt` and list the versions you want to analyze:

```
13.0.0.Final
14.0.0.Final
15.0.0.Final
16.0.0.Final
```

### 3. Configure Runtime Groups (Optional)

Edit `config/runtime-groups.yaml` to customize dependency grouping patterns for your project.

### 4. Run the Probe

```bash
./run-all.sh
```

## Example Configurations

### Infinispan Client

**templates/probe-template.xml:**
```xml
<dependency>
    <groupId>org.infinispan</groupId>
    <artifactId>infinispan-jcache-remote</artifactId>
    <version>${artifact.version}</version>
</dependency>
```

**config/versions.txt:**
```
10.1.3.Final
13.0.22.Final
14.0.35.Final
15.0.21.Final
16.0.5
```

### Spring Boot Starter

**templates/probe-template.xml:**
```xml
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-web</artifactId>
    <version>${artifact.version}</version>
</dependency>
```

**config/versions.txt:**
```
2.7.0
3.0.0
3.1.0
3.2.0
```


## Directory Structure

```
maven-probe/
├── config/
│   ├── versions.txt           # Versions to analyze
│   └── runtime-groups.yaml    # Dependency grouping patterns
├── templates/
│   ├── probe-template.xml     # Your POM template (EDIT THIS)
│   └── examples/              # Example templates
├── scripts/                   # Probe engine (don't edit)
├── output/                    # Generated results
└── analysis/                  # Comparison reports
```

## Generated Output

After running `./run-all.sh`:

**output/version/** - Per-version results
- `dependency-tree.txt` - Full dependency graph
- `copied-jars.txt` - List of all JARs
- `lockfile.txt` - Deterministic dependency list
- `groups/` - Dependencies categorized by type

**analysis/** - Comparison reports
- `runtime-behavior-analysis.md` - Main report
- `compatibility-matrix.txt` - Version comparison matrix
- `diff-*.txt` - Detailed version diffs

## Customizing Runtime Groups

Edit `config/runtime-groups.yaml` to define custom grouping patterns:

```yaml
groups:
  my-custom-group:
    description: "My custom dependency group"
    patterns:
      - "com\\.mycompany:"
      - "my-artifact-pattern"
```

## Troubleshooting

**Scripts can't find config files**
- Run `./run-all.sh` from the project root directory

**Maven can't resolve artifact**
- Verify groupId, artifactId, and versions in Maven Central
- Check your repository configuration

**No output generated**
- Review `output/<version>/mvn-*.log` files for Maven errors
- Ensure versions.txt contains valid versions