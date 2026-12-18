# M4 (mici) AGNOS boot builds

Custom AGNOS boot images for M4 hardware, carrying a kernel patch on top
of the official AGNOS tree:

- FocalTech touchscreen `invert-x` / `invert-y` (driver + DTS)
- bantian panel init sequence in `dsi-panel-bantian.dtsi`
- removal of the minimal-audio DTS nodes from `comma_mici.dts`

Only the boot image is custom; the system image is the stock AGNOS one.

## Versions

| AGNOS | Branch | Tag / Release | Base commit | Kernel |
|---|---|---|---|---|
| 19.9 | `m4-agnos-19.9` | `agnos-19.9-m4` | `2862c8f` | `8b0e4d2` |
| 20.8 | `m4-agnos-20.8` | `agnos-20.8-m4` | `65b6cbf` | `17cbf50` |

Each version branch is the official AGNOS tree for that version plus
`patches/mici-m4.patch`, the build workflow
(`.github/workflows/build-m4-boot.yaml`) and
`scripts/build_m4_release.sh`. The tag points at that branch's commit,
so downloading the tag gives you exactly the source that produced the
release assets.

Note: the 20.8 patch differs from the 19.9 patch by one context line.
Upstream added a `FE 05 / 05 00` panel-init write in the 20.8 kernel;
the M4 replacement sequence already contains that write, so the patched
result is the same.

## Release assets

- `boot-agnos<version>-m4.img` — patched boot image, ready to flash
- `boot-m4-<sha256>.img.xz` — the same patched boot image, xz-packaged
  (OTA-style naming; the hash is the raw image's SHA256)
- `boot-agnos<version>-stock.img` — unpatched stock boot image built
  from the same tree, for rollback/comparison
- `mici-m4.patch`, `SHA256SUMS`, `PROVENANCE`

## Build it yourself / modify

```sh
git clone https://github.com/TianLiJun/agnos-builder.git
cd agnos-builder
git checkout m4-agnos-20.8        # or: git checkout agnos-20.8-m4
git submodule update --init agnos-kernel-sdm845
git -C agnos-kernel-sdm845 apply ../patches/mici-m4.patch
./build_kernel.sh                 # writes output/boot.img
```

To change the patch, edit `patches/mici-m4.patch` on the version branch
and push: GitHub Actions rebuilds both boot images and updates the
`agnos-<version>-m4` Release.

To add a new AGNOS version, add a matrix entry (version, official base
commit, adapted patch) to `.github/workflows/m4-bootstrap.yaml` on
master and run that workflow manually; it creates the version branch
and release the same way.
