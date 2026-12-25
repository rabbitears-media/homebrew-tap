#!/usr/bin/env bash
# Runs scripts/bump.sh against a copy of the formula with a made-up release.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
formula=${work}/rabbit-ears.rb
fail()
{
  echo "FAIL: $*" >&2; exit 1
}

old=$(sed -n 's|.*/releases/download/v\([^/]*\)/.*|\1|p' "${here}/../Formula/rabbit-ears.rb" | sort -u)
cat >"${work}/sums" <<'EOF'
1111111111111111111111111111111111111111111111111111111111111111  rabbit-ears-server-v9.10.0-darwin-arm64.tar.gz
2222222222222222222222222222222222222222222222222222222222222222  rabbit-ears-server-v9.10.0-linux-amd64.tar.gz
3333333333333333333333333333333333333333333333333333333333333333  rabbit-ears-server-v9.10.0-linux-arm64.tar.gz
EOF

# A new release rewrites every URL and each URL's own hash.
cp "${here}/../Formula/rabbit-ears.rb" "${formula}"
FORMULA=${formula} "${here}/bump.sh" 9.10.0 "${work}/sums" >/dev/null
! grep -q "${old}" "${formula}" || fail "old version left in formula"
for pair in darwin-arm64:1 linux-amd64:2 linux-arm64:3
do
  asset=rabbit-ears-server-v9.10.0-${pair%%:*}.tar.gz
  hash=$(printf "${pair##*:}%.0s" {1..64})
  pair_lines=$(grep -A1 "/v9.10.0/${asset}\"" "${formula}")
  grep -q "sha256 \"${hash}\"" <<<"${pair_lines}" ||
    fail "${asset} not paired with its hash"
done

# The same version changes nothing.
cp "${formula}" "${work}/before"
said=$(FORMULA=${formula} "${here}/bump.sh" 9.10.0 "${work}/sums")
[[ ${said} == "rabbit-ears is up to date at 9.10.0" ]] ||
  fail "same version not reported up to date"
cmp -s "${formula}" "${work}/before" || fail "same version changed the formula"

# An older version is refused.
if FORMULA=${formula} "${here}/bump.sh" 9.9.0 "${work}/sums" 2>/dev/null; then fail "older version accepted"; fi
cmp -s "${formula}" "${work}/before" || fail "older version changed the formula"

# A release missing an asset fails and leaves the formula alone.
cp "${here}/../Formula/rabbit-ears.rb" "${formula}"
cp "${formula}" "${work}/before"
grep -v linux-arm64 "${work}/sums" >"${work}/short"
if FORMULA=${formula} "${here}/bump.sh" 9.10.0 "${work}/short" 2>/dev/null; then fail "missing asset accepted"; fi
cmp -s "${formula}" "${work}/before" || fail "missing asset changed the formula"

echo "bump-test: ok"
