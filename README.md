# Dev Container Feature: Splitrail

This repository packages the **Splitrail** CLI as a reusable [Dev Container Feature](https://containers.dev/guide/author-a-feature), aligned with the latest upstream GitHub release.

## Feature Contents

- Discovers the latest Splitrail release at install time (configurable via `VERSION`).
- Downloads the GNU tarball when available; falls back to the published `.deb` if needed.
- Installs the `splitrail` binary into `/usr/local/bin`.

## Usage

Add the feature in your `devcontainer.json`.

```jsonc
{
  "features": {
    "ghcr.io/iiroan/devcontainer-splitrail/splitrail:1": {}
  }
}
```
