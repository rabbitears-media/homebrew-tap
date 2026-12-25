#!/usr/bin/env bash
# Usage: scripts/bump.sh [version [SHA256SUMS file]]
# Points the formula at a server release: the latest one when no version is
# given, with hashes from that release's SHA256SUMS unless a file is given.
set -euo pipefail

repo=rabbitears-media/server
formula=${FORMULA:-$(dirname "$0")/../Formula/rabbit-ears.rb}
auth=()
[[ -n ${GH_TOKEN:-} ]] && auth=(-H "Authorization: Bearer ${GH_TOKEN}")

new=${1:-}
if [[ -z ${new} ]]
then
  new=$(curl -fsSL --max-time 60 ${auth[@]+"${auth[@]}"} "https://api.github.com/repos/${repo}/releases/latest" | jq -r .tag_name)
  new=${new#v}
fi
[[ ${new} =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
  echo "bump: not a release version: ${new}" >&2; exit 1
}

old=$(sed -n 's|.*/releases/download/v\([^/]*\)/.*|\1|p' "${formula}" | sort -u)
if [[ ${new} == "${old}" ]]
then
  echo "rabbit-ears is up to date at ${old}"
  exit 0
fi
newest=$(printf '%s\n%s\n' "${old}" "${new}" | sort -V | tail -1)
if [[ ${newest} != "${new}" ]]
then
  echo "bump: ${new} is older than the formula's ${old}" >&2
  exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sums=${2:-}
if [[ -z ${sums} ]]
then
  sums=${tmp}/SHA256SUMS
  curl -fsSL --max-time 60 -o "${sums}" "https://github.com/${repo}/releases/download/v${new}/SHA256SUMS"
fi

# Each sha256 line takes the hash of the asset named by the url line above it.
awk -v old="${old}" -v new="${new}" -v sums="${sums}" '
  function swap(s, from, to,   i, out) {
    out = ""
    while ((i = index(s, from)) > 0) { out = out substr(s, 1, i - 1) to; s = substr(s, i + length(from)) }
    return out s
  }
  BEGIN { while ((getline line < sums) > 0) { split(line, f, /[ *]+/); hash[f[2]] = f[1] } }
  /^ *url "/ {
    $0 = swap($0, "/v" old "/", "/v" new "/")
    $0 = swap($0, "-v" old "-", "-v" new "-")
    asset = $0; sub(/.*\//, "", asset); sub(/"$/, "", asset)
  }
  /^ *sha256 "/ {
    if (!(asset in hash)) { print "bump: SHA256SUMS has no " asset > "/dev/stderr"; exit 1 }
    sub(/"[0-9a-f]+"/, "\"" hash[asset] "\"")
  }
  { print }
' "${formula}" >"${tmp}/formula"
mv "${tmp}/formula" "${formula}"
echo "rabbit-ears bumped from ${old} to ${new}"
