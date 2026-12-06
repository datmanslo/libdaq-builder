# LibDAQ builder

Build upstream [Snort3 LibDAQ](https://github.com/snort3/libdaq) for Linux AMD64 and ARM64 using Docker Buildx. Ubuntu 26.04 provides the compiler, autotools, libpcap, libmnl, Linux headers and cmocka. Netmap and BSD divert are intentionally excluded.

## Build and export

Resolve upstream master to a commit before building so both architectures use the same source and the cache invalidates on upstream changes.

```sh
DAQ_REF=$(git ls-remote https://github.com/snort3/libdaq.git refs/heads/master | cut -f1)
test -n "$DAQ_REF" || exit 1
docker buildx build --platform linux/amd64,linux/arm64 \
  --build-arg DAQ_REF="$DAQ_REF" --target artifacts \
  --output type=local,dest=dist .
```

For best performance use a Buildx builder with native AMD64 and ARM64 nodes. Otherwise configure QEMU emulation. Override BUILD_JOBS to limit parallel compiler processes. DAQ_REF may also be a tag or commit. If building with the default moving master ref, use --no-cache-filter build to refresh the checkout.

The artifacts target exports the installed headers, libraries, modules and source revision, not a runnable image. The default builder target includes development dependencies and installed LibDAQ. Consumers of exported libraries need compatible runtime libraries (libpcap, libmnl and the C++ runtime).

GitHub Actions builds and tests both architectures on native runners, caches layers separately, and uploads per-architecture artifacts. No registry credentials are required.

## Debian releases

Successful master pushes and scheduled builds publish regular builder releases; manual runs can opt in. These are builds of the selected upstream revision, not a claim of official upstream stable status. Both native architectures must pass tests and clean installation before publication. Releases use v<upstream-version>-<workflow-run-number> and conventional Debian filenames. The Debian package version includes epoch 1 (omitted from filenames) to ensure upgrades from the earlier +git snapshot packages. Workflow run numbers provide increasing packaging revisions; local package builds may set PACKAGE_REVISION explicitly. Full source and builder hashes are in build-info.txt. Download all three packages for your architecture and SHA256SUMS, verify the relevant checksums, then install with apt install ./libdaq3*.deb in a directory containing only that architecture's packages. Releases are assembled as drafts and downloaded for checksum verification before publication.
