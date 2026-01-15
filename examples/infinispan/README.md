# Infinispan Example

example configuration for analyzing Infinispan client dependencies.

## Purpose

Validates infinispan-client-setup.sh (Open Liberty and Websphere Liberty helper script) behavior across Infinispan versions by analyzing:
- Transitive dependencies pulled by infinispan-jcache-remote
- Cleanup target identification (jboss-transaction-api, reactive-streams, rxjava)
- Namespace transitions (javax to jakarta)
- Version compatibility

## Quick Start

```bash
# From maven-probe root directory
cd ../..

# Copy Infinispan template
cp templates/examples/infinispan-probe.xml templates/probe-template.xml

# Use Infinispan versions
cp examples/infinispan/versions.txt config/versions.txt

# Make scripts executable
chmod +x run-all.sh scripts/*.sh

# Run analysis
./run-all.sh
```

## Results

Generated in project root:
- output/VERSION/ - Per-version dependency data
- analysis/ - Comparison reports and findings

## Namespace Transition


## Cleanup Targets

The probe identifies JARs that infinispan-client-setup.sh removes:
- jboss-transaction-api*.jar
- reactive-streams-*.jar
- rxjava-*.jar

Check output/VERSION/cleanup-targets.txt for each version.

## Version Selection

Test major versions first to identify breaking changes:
- 10.1.3.Final (baseline)
- 13.0.22.Final (transitioning)
- 14.0.35.Final (transitioning)
- 15.0.21.Final (jakarta, javax deprecated)
- 16.0.5 (jakarta only)

## See Also

- ../../README.md - Main probe documentation
- ../../QUICKSTART.md - Quick setup guide
- ../../SETUP.md - Detailed configuration