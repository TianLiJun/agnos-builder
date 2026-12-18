#!/usr/bin/env bash
# Build the stock and M4-patched boot images for one AGNOS version and
# publish them to the matching GitHub Release (agnos-<version>-m4).
#
# Run from the root of a m4-agnos-<version> branch checkout, where
# patches/mici-m4.patch is the patch adapted for that version's kernel.
# Requires: docker (used by build_kernel.sh), xz, gh with GH_TOKEN set,
# and TARGET_SHA set to the commit the release tag should point at.
set -euo pipefail

VERSION_NUM="${1:?usage: build_m4_release.sh <agnos-version>}"
TAG="agnos-${VERSION_NUM}-m4"
TARGET_SHA="${TARGET_SHA:?TARGET_SHA must be set to the release target commit}"
RELEASE_DIR="output/release"

if [ "$(cat VERSION)" != "$VERSION_NUM" ]; then
  echo "VERSION file is '$(cat VERSION)', expected '$VERSION_NUM'." >&2
  echo "Run this from the m4-agnos-${VERSION_NUM} branch." >&2
  exit 1
fi
if [ ! -f patches/mici-m4.patch ]; then
  echo "patches/mici-m4.patch not found; run from a m4-agnos-* branch." >&2
  exit 1
fi

git submodule update --init agnos-kernel-sdm845
KERNEL_BASE="$(git -C agnos-kernel-sdm845 rev-parse HEAD)"
BUILDER_COMMIT="$(git rev-parse HEAD)"

mkdir -p "$RELEASE_DIR"

echo "== Building stock AGNOS ${VERSION_NUM} boot image =="
./build_kernel.sh
mv output/boot.img "${RELEASE_DIR}/boot-agnos${VERSION_NUM}-stock.img"

echo "== Applying M4 (mici) kernel patch =="
git -C agnos-kernel-sdm845 apply --check ../patches/mici-m4.patch
git -C agnos-kernel-sdm845 apply ../patches/mici-m4.patch
grep -q 'focaltech,invert-x' \
  agnos-kernel-sdm845/arch/arm64/boot/dts/qcom/comma_mici.dts
grep -q 'focaltech,invert-y' \
  agnos-kernel-sdm845/arch/arm64/boot/dts/qcom/comma_mici.dts

echo "== Building M4-patched AGNOS ${VERSION_NUM} boot image =="
./build_kernel.sh
mv output/boot.img "${RELEASE_DIR}/boot-agnos${VERSION_NUM}-m4.img"

PATCHED="boot-agnos${VERSION_NUM}-m4.img"
PATCHED_SHA256="$(sha256sum "${RELEASE_DIR}/${PATCHED}" | cut -d' ' -f1)"
xz -0 -T0 -c "${RELEASE_DIR}/${PATCHED}" \
  > "${RELEASE_DIR}/boot-m4-${PATCHED_SHA256}.img.xz"

cp patches/mici-m4.patch "${RELEASE_DIR}/mici-m4.patch"

cat > "${RELEASE_DIR}/PROVENANCE" <<EOF
agnos_version=${VERSION_NUM}
release_tag=${TAG}
builder_commit=${BUILDER_COMMIT}
kernel_base=${KERNEL_BASE}
patched_boot_sha256=${PATCHED_SHA256}
EOF

(
  cd "$RELEASE_DIR"
  # shellcheck disable=SC2035
  sha256sum PROVENANCE boot-agnos"${VERSION_NUM}"-stock.img \
    boot-agnos"${VERSION_NUM}"-m4.img boot-m4-*.img.xz mici-m4.patch \
    > SHA256SUMS
  ls -lh
  cat SHA256SUMS
)

NOTES="AGNOS ${VERSION_NUM} boot image with the M4 (mici) hardware kernel patch: FocalTech touch invert-x/invert-y, bantian panel init sequence, and removal of the minimal-audio DTS nodes.

Assets:
- boot-agnos${VERSION_NUM}-m4.img: patched boot image, ready to flash
- boot-m4-${PATCHED_SHA256}.img.xz: the same patched boot image, xz-packaged (OTA naming)
- boot-agnos${VERSION_NUM}-stock.img: unpatched stock boot image built from the same tree, for rollback/comparison
- mici-m4.patch: the kernel patch applied on top of kernel ${KERNEL_BASE}
- SHA256SUMS / PROVENANCE: checksums and build provenance

Source for this version (base tree + patch + build workflow) is the m4-agnos-${VERSION_NUM} branch / ${TAG} tag of this repository. Custom hardware build; not an official comma release."

if ! gh release view "$TAG" >/dev/null 2>&1; then
  gh release create "$TAG" \
    --target "$TARGET_SHA" \
    --prerelease \
    --title "AGNOS ${VERSION_NUM} M4 boot" \
    --notes "$NOTES"
fi
gh release upload "$TAG" "${RELEASE_DIR}"/* --clobber
echo "Published ${TAG} assets."
