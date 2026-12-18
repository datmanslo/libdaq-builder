# LibDAQ for Ubuntu

[LibDAQ](https://github.com/snort3/libdaq) gives Snort 3 a common interface for capturing packets and reading saved traffic. This repository builds and tests Debian packages for **Ubuntu 26.04** on **amd64** and **arm64**.

[Releases](https://github.com/datmanslo/libdaq-builder/releases) · [Build Status](https://github.com/datmanslo/libdaq-builder/actions/workflows/build.yml) · [Snort 3 for Ubuntu](https://github.com/datmanslo/ubuntu-snort3)

## Install LibDAQ

If you use [Snort 3 for Ubuntu](https://github.com/datmanslo/ubuntu-snort3#install-on-ubuntu-2604), follow its installation instructions to get the exact LibDAQ revision Snort requires. The [Snort Docker image](https://hub.docker.com/r/datmanslo/ubuntu-snort3) already includes LibDAQ.

For a standalone installation, choose packages from the same release.

| Package | What It Provides |
| --- | --- |
| `libdaq3` | The shared library that applications use to acquire packets. |
| `libdaq3-modules` | The nine [DAQ modules](#included-modules) that Snort can load. |
| `libdaq3-dev` | Headers, static libraries, pkg-config metadata and test utilities for building applications. |

### Quick Start

Run this example in Bash with `curl` and `sudo`. It downloads the two runtime packages from [v3.0.29.0-12](https://github.com/datmanslo/libdaq-builder/releases/tag/v3.0.29.0-12) for your architecture. It checks the release manifest and both packages before installing them.

```bash
(
  set -euo pipefail
  arch=$(dpkg --print-architecture)
  case "$arch" in
    amd64|arm64) ;;
    *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
  esac

  tag=v3.0.29.0-12
  digest=0d271bcff1e1e2ad3d6f86e33b7613385ecd90f03228d50627dc6bf5dd4d8be2
  base="https://github.com/datmanslo/libdaq-builder/releases/download/$tag"
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  cd "$work"

  curl -fsSLO "$base/SHA256SUMS"
  echo "$digest  SHA256SUMS" | sha256sum -c -
  for package in libdaq3 libdaq3-modules; do
    file="${package}_${tag#v}_${arch}.deb"
    curl -fsSLO "$base/$file"
    grep -F "  $file" SHA256SUMS | sha256sum -c -
  done
  sudo apt-get update
  sudo apt-get install ./*.deb
)
```

To build against LibDAQ, add `libdaq3-dev` after `libdaq3-modules` in the loop. For another release, change both `tag` and `digest`. Use the SHA-256 digest GitHub displays for that release’s `SHA256SUMS` asset.

### Check the Installation

Confirm that the library and modules have the same version, then list the installed module files.

```bash
dpkg-query -W libdaq3 libdaq3-modules
dpkg-query -L libdaq3-modules | grep '/daq/daq_.*\.so$'
```

If you installed the development package and have `pkg-config`, run `pkg-config --modversion libdaq` to check which version your compiler will find.

## Included Modules

| Task | Modules |
| --- | --- |
| Capture packets from a Linux interface or Netfilter queue | `afpacket`, `nfq` |
| Capture traffic or read a packet capture file | `pcap` |
| Read packets from a file | `savefile` |
| Filter packets or write them to a file | `bpf`, `dump` |
| Track flows | `fst` |
| Trace DAQ operations | `trace` |
| Handle Gateway Load Balancer traffic | `gwlb` |

The [Dockerfile](Dockerfile) disables Netmap and BSD divert.

## Build from Source

<details>
<summary><strong>Export Packages or Libraries with Docker Buildx</strong></summary>

Run these commands from a checkout of this repository with Git and Docker Buildx. Use native builders for both architectures or configure QEMU for the other architecture.

Resolve the upstream `master` branch once so both builds use the same commit.

```bash
DAQ_REF=$(git ls-remote https://github.com/snort3/libdaq.git refs/heads/master | cut -f1)
test -n "$DAQ_REF" && docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg DAQ_REF="$DAQ_REF" \
  --target packages \
  --output type=local,dest=dist .
```

Buildx writes each architecture’s files to a separate directory under `dist/`. Choose a target based on the output you need.

| Target | Output |
| --- | --- |
| `packages` | Debian packages and `upstream-revision.txt` after a clean installation test. |
| `artifacts` | An installation tree under `usr/local/` with headers, libraries, modules and the source revision. |
| `builder` | A development image with LibDAQ and its build dependencies. Use `--load` for a single local platform in place of the file export. |

Use `--build-arg BUILD_JOBS=4` to limit the upstream build to four parallel jobs. Set `--build-arg PACKAGE_REVISION=2` to change the local package revision from its default of `1`.

</details>

<details>
<summary><strong>Understand Release Versions and Checksums</strong></summary>

The [release workflow](.github/workflows/build.yml) builds one upstream commit on native amd64 and arm64 runners. It runs the upstream tests, installs the packages on clean Ubuntu images and compiles a small program against LibDAQ. Both architectures must pass before publication.

In `v3.0.29.0-12`, `3.0.29.0` is the upstream source version and `12` is the builder run number. Debian reports `1:3.0.29.0-12`. The leading `1:` is the Debian epoch used for upgrade ordering. Package filenames omit it.

Each release includes `build-info.txt` with the upstream and builder commit IDs. The `SHA256SUMS` manifest covers that file and all six packages. To verify the full release, download those files and the manifest into one directory, check the manifest digest, then run `sha256sum --strict -c SHA256SUMS` there.

</details>
