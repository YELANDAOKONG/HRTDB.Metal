#!/bin/sh
# Regenerate only the vendored sources, without altering the Swift or C bridge.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git clone --quiet --depth 1 --branch 3.14.1 https://github.com/randombit/botan.git "$work/botan"
cd "$work/botan"
test "$(git rev-parse HEAD)" = 01af88c039fcfaedc418b1af4d6d3a139674e591
python3 configure.py --os=darwin --cpu=generic --cc=clang --amalgamation --minimized-build \
    --enable-modules=twofish,eax,xts,aes,argon2,dh,system_rng,ml_dsa,sha2_64,rsa,emsa_pssr \
    --disable-shared-library --without-documentation
# The library is isolated under HRTDBBotan. Its only ML-DSA caller is the
# HashML-DSA adapter, which supplies the DER OID and SHA-512 prehash.
python3 - <<'PY'
from pathlib import Path
source = Path("botan_all.cpp")
text = source.read_text()
before = "constexpr uint8_t domain_separator = 0x00;  // HashML-DSA would use 0x01"
after = "constexpr uint8_t domain_separator = 0x01;  // HRTDB: HashML-DSA only. Bridge supplies SHA-512 OID and digest."
if text.count(before) != 1:
    raise SystemExit("Review ML-DSA integration before updating Botan")
source.write_text(text.replace(before, after))
PY
cp botan_all.h botan_all.cpp "$root/Sources/CHRTCrypto/"
cp license.txt "$root/Botan-LICENSE.txt"
