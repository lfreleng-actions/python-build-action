<!--
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: 2025 The Linux Foundation
-->

# 🐍 Build Python Project

Builds a Python project, uploads/stores artefacts in GitHub.

Supports these optional features:

- GitHub Attestations (Build Provenance)
- SigStore Signing    (Signing of Build Artefacts)

## python-build-action

## Usage Example

### Minimal Example

<!-- markdownlint-disable MD013 -->
<!-- markdownlint-disable MD046 -->

```yaml
name: Build Python Project

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: 'Checkout repository'
        uses: actions/checkout@v4

      - name: 'Build Python project'
        uses: lfreleng-actions/python-build-action@3552106f5c8bfedebe4c38116abf3b9c289359ea  # v0.1.22
```

<!-- markdownlint-enable MD046 -->
<!-- markdownlint-disable MD013 -->

### Advanced Example with Attestations and Signing

<!-- markdownlint-disable MD046 -->
<!-- markdownlint-disable MD013 -->

```yaml
name: Build and Sign Python Project

on:
  push:
    tags:
      - 'v*'

permissions:
  contents: read
  id-token: write       # Required for attestations and Sigstore
  attestations: write   # Required for GitHub attestations

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: 'Checkout repository'
        uses: actions/checkout@v4

      - name: 'Build Python project'
        uses: lfreleng-actions/python-build-action@3552106f5c8bfedebe4c38116abf3b9c289359ea  # v0.1.22
        with:
          attestations: true
          sigstore_sign: true
```

<!-- markdownlint-enable MD013 -->
<!-- markdownlint-enable MD046 -->

### Multi-Architecture Build Example

When building for different architectures (e.g., x64 and ARM64), use the
`artefact_name` input to avoid artefact name conflicts:

<!-- markdownlint-disable MD046 -->
<!-- markdownlint-disable MD013 -->

```yaml
name: Multi-Architecture Build

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  build-x64:
    runs-on: ubuntu-latest
    steps:
      - name: 'Checkout repository'
        uses: actions/checkout@v4

      - name: 'Build Python project (x64)'
        uses: lfreleng-actions/python-build-action@3552106f5c8bfedebe4c38116abf3b9c289359ea  # v0.1.22
        with:
          artefact_name: my-package-x64

  build-arm64:
    runs-on: ubuntu-24.04-arm
    steps:
      - name: 'Checkout repository'
        uses: actions/checkout@v4

      - name: 'Build Python project (ARM64)'
        uses: lfreleng-actions/python-build-action@3552106f5c8bfedebe4c38116abf3b9c289359ea  # v0.1.22
        with:
          artefact_name: my-package-arm64
```
<!-- markdownlint-enable MD013 -->
<!-- markdownlint-enable MD046 -->

## Inputs

<!-- markdownlint-disable MD013 -->

| Variable Name           | Required | Default        | Description                                                 |
| ----------------------- | -------- | -------------- | ----------------------------------------------------------- |
| artefact_name           | False    |                | Custom name for uploaded artefacts (default: project name)  |
| artefact_path           | False    | "dist"         | Output path/directory to use for build artefacts            |
| artefact_upload         | False    | true           | Uploads artefacts once build completes                      |
| purge_artefact_path     | False    | false          | Deletes any pre-existing content in build/target directory  |
| tag                     | False    |                | Explicit tag/version to use for project build               |
| attestations            | False    | false          | Attest build artefacts using GitHub Attestations            |
| sigstore_sign           | False    | false          | Uses SigStore to sign binary build artefacts                |
| path_prefix             | False    |                | Path/directory to Python project code                       |
| tox_build               | False    | false          | Builds using tox, if configuration file exists              |
| skip_version_patch      | False    | false          | Skip version patching (support dynamic versioning)          |
| python_version          | False    |                | Override Python version for build (uses metadata if unset)  |
| project_name            | False    |                | Project name read by build-metadata-action (see below)      |
| project_version         | False    |                | Project version read by build-metadata-action (see below)   |
| python_versioning_type  | False    |                | Versioning type read by build-metadata-action (see below)   |
| python_dynamic_provider | False    |                | Dynamic provider read by build-metadata-action (see below)  |
| build_formats           | False    | both           | Build formats: wheel, sdist, or both                        |
| auditwheel              | False    | false          | Run auditwheel to repair wheels for manylinux compatibility |
| manylinux_version       | False    | manylinux_2_34 | Target manylinux version for auditwheel                     |
| make                    | False    | false          | Run make before building                                    |
| make_args               | False    |                | Arguments/flags sent to make command                        |

<!-- markdownlint-enable MD013 -->

### Input Notes

- When building for different platforms/architectures, use `artefact_name`
  to avoid artefact name conflicts.
- The `make` input is useful for Python projects with C extensions or other
  compiled components that require build preparation steps via make before
  the Python build process. Use `make_args` to pass specific targets or
  flags. When `path_prefix` names a subdirectory, the action prepends
  `-C <path_prefix>` to the make arguments. Because make-action expands
  those arguments unquoted, the action rejects a `path_prefix` containing
  whitespace or glob characters (`*`, `?`, `[`) when `make` is true.
- Do not enable attestations or signing for development/test builds.

See the following links for more information on artefact signing and
attestations:

- [GitHub Attestations][GitHub Attestations]
- [SigStore](https://www.sigstore.dev/)

### Supplying Project Metadata

The action reads the project's metadata with
[build-metadata-action][build-metadata-action], which compiles its tool
on every call. A workflow that has already run that action for the same
project can pass the results on, and this action then skips its own
call:

<!-- markdownlint-disable MD013 -->

```yaml
      - name: 'Read project metadata'
        id: metadata
        uses: lfreleng-actions/build-metadata-action@<commit-sha>  # vX.Y.Z
        with:
          project_type: python
          use_version_extract: false

      - name: 'Build Python project'
        uses: lfreleng-actions/python-build-action@<commit-sha>  # vX.Y.Z
        with:
          python_version: ${{ steps.metadata.outputs.python_build_version }}
          project_name: ${{ steps.metadata.outputs.project_name }}
          project_version: ${{ steps.metadata.outputs.project_version }}
          python_versioning_type: ${{ steps.metadata.outputs.python_versioning_type }}
          python_dynamic_provider: ${{ steps.metadata.outputs.python_dynamic_provider }}
```

<!-- markdownlint-enable MD013 -->

- The four metadata inputs go together. Setting any of them requires
  `python_versioning_type`, as `static` or `dynamic`, and
  `python_version`. The action fails at once without them.
- `project_name`, `project_version` and `python_dynamic_provider` can
  be empty, as `build-metadata-action` leaves them for some projects.
  With no `project_name` and no `artefact_name`, the action names the
  artefact after the project directory.
- Read the metadata with `use_version_extract: false`, as the action's
  own call does. `project_version` is then the version the project
  declares, or empty. With the default, a project that declares none
  reports its latest tag, and the tag check passes on any tag.
- The `matrix_json` output stays empty. Take the matrix from
  `build-metadata-action`.
- A build in another job takes the values through job outputs.

Without these inputs the action reads the metadata itself.

## Required Permissions

Different features require different permission levels:

### Basic Build (Default)

```yaml
permissions:
  contents: read
```

### With Attestations and/or Signing

```yaml
permissions:
  contents: read
  id-token: write       # Required for Sigstore signing
  attestations: write   # Required for GitHub attestations
```

**Important:** Check out the repository before using this action. Use
`actions/checkout@v4` or later in a prior step.

## Outputs

<!-- markdownlint-disable MD013 -->

| Variable Name        | Description                                       |
| -------------------- | ------------------------------------------------- |
| build_python_version | Python version used to perform build              |
| matrix_json          | Project supported Python versions as JSON         |
| artefact_name        | Project name used for build artefacts             |
| artefact_path        | Full path to build artefacts directory            |
| path_prefix          | Path prefix to Python project (for downstream)    |

<!-- markdownlint-enable MD013 -->

### Using path_prefix with Downstream Actions

When your Python project lives in a subdirectory (not the repository
root), you must pass `path_prefix` to both this action and any downstream
actions like `python-test-action`, `python-audit-action`, and
`python-sbom-action`. The `path_prefix` output makes this easier by passing
the value through for use in later jobs:

<!-- markdownlint-disable MD013 -->

```yaml
jobs:
  python-build:
    runs-on: ubuntu-latest
    outputs:
      matrix_json: "${{ steps.python-build.outputs.matrix_json }}"
      path_prefix: "${{ steps.python-build.outputs.path_prefix }}"
    steps:
      - uses: actions/checkout@v4
      - name: 'Build Python project'
        id: python-build
        uses: lfreleng-actions/python-build-action@main
        with:
          path_prefix: 'my-python-project/'

  python-tests:
    runs-on: ubuntu-latest
    needs: python-build
    strategy:
      matrix: "${{ fromJSON(needs.python-build.outputs.matrix_json) }}"
    steps:
      - uses: actions/checkout@v4
      - name: 'Run tests'
        uses: lfreleng-actions/python-test-action@main
        with:
          python_version: ${{ matrix.python-version }}
          path_prefix: ${{ needs.python-build.outputs.path_prefix }}
```

<!-- markdownlint-enable MD013 -->

## Build Versioning

This action supports three versioning strategies:

1. **Tag Push Events**: When a tag push triggers the action (e.g.,
   `v1.0.0`), the build version matches the pushed tag.
2. **Explicit Versioning**: Use the `tag` input to specify a version. The
   action patches the project metadata file to match.
3. **Project-defined Versioning**: If no tag triggers the action, the
   version comes from `pyproject.toml` or `setup.py`.
   - **Dynamic Versioning:** For projects using dynamic versioning (e.g.,
     `setuptools-scm`, `poetry-dynamic-versioning`), set
     `skip_version_patch: true` to preserve the dynamic behavior.

**Version Patching Behavior:**

- Patching occurs when: you provide `tag` AND it differs from the project
  version AND the action does not detect dynamic versioning.
- Patching skips when: `skip_version_patch: true` OR versioning uses
  dynamic mode OR the tag matches the project version.

**Tag Check:**

- On a tag push, a statically versioned project must declare the version
  the tag names: `v1.0.0` and `1.0.0` both match a declared `1.0.0`. The
  build stops on any other tag, and when the project declares no
  version.
- The check does not run when the action detects dynamic versioning.

## Build Process/Steps

The action performs the following steps to build the project:

- Gather project metadata from the relevant file(s), unless the caller
  supplies it
- Tag/version consistency check (production builds/tag push events)
- Patch project metadata to match build version (explicit versioning)
- Setup Python environment using information extracted from project
  metadata
- Install build dependencies
- **Build Python project**
- Repair wheels with auditwheel (if enabled)
- Output build summary
- Test build artefacts with Twine
- GitHub build attestation (production builds/tag push events)
- Sign artefacts with SigStore (production builds/tag push events)
- Upload build artefacts to GitHub

## Build Mechanism

This build action follows modern PEP standards (PEP 517/518/621).

## Caching

This action caches pip's download and wheel cache (`~/.cache/pip`) and,
for `tox_build`, the tox environments the build creates under
`path_prefix` (`<path_prefix>/.tox`). The cache key includes the OS,
runner architecture, Python version, and a hash of the project's
`pyproject.toml`, `setup.py`, `setup.cfg`, `requirements*.txt` and
`tox.ini`. The action reads those files from `path_prefix`, not the whole
workspace, so changes to other projects do not invalidate the cache.

### Cache Clearing

This action does not clear Python dependency caches. Cache clearing now
lives in a dedicated workflow that can target specific cache/project types
(for example Python, Docker, or Go) via filters. Separating cache clearing
from the build keeps the `actions: write` permission out of the build job,
following the principle of least privilege and separation of concerns.

## Notes

When you set `purge_artefact_path` to `true`, `actions/upload-artefacts`
permits overwriting pre-existing artefacts.

### Limitations

The following features have not undergone extensive testing with this action:

- **Legacy project types** (`setup.py`, `setup.cfg` without `pyproject.toml`)

While projects of this types may work, consider current support experimental.

<!-- markdownlint-disable MD013 -->

[GitHub Attestations]: https://docs.github.com/en/actions/security-for-github-actions/using-artifact-attestations/using-artifact-attestations-to-establish-provenance-for-builds
[build-metadata-action]: https://github.com/lfreleng-actions/build-metadata-action

<!-- markdownlint-enable MD013 -->
