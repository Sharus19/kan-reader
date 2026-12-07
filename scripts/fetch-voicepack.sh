#!/usr/bin/env bash
# Fetch the newest voice pack release (Dilu Sinhala voice + sherpa-onnx engine) into the app folders.
# Usage: scripts/fetch-voicepack.sh android|ios     Needs GH_TOKEN and GITHUB_REPOSITORY.
set -euo pipefail
target=$1
api="https://api.github.com/repos/${GITHUB_REPOSITORY}"
auth=(-H "Authorization: Bearer ${GH_TOKEN}")
need=dilu-si.tar.bz2; [ "$target" = ios ] && need=sherpa-onnx-ios.tar.bz2
rel=$(curl -fsSL "${auth[@]}" "$api/releases?per_page=30" |
      jq -c --arg n "$need" '[.[] | select((.tag_name|startswith("voicepack-")) and any(.assets[]; .name==$n))][0]')
echo "voice pack: $(jq -r .tag_name <<<"$rel")"
get() { curl -fsSL "${auth[@]}" -H "Accept: application/octet-stream" -o "$2" \
          "$api/releases/assets/$(jq -r --arg n "$1" '.assets[]|select(.name==$n)|.id' <<<"$rel")"; }
tmp=$(mktemp -d)
get dilu-si.tar.bz2 "$tmp/dilu.tar.bz2"
if [ "$target" = android ]; then
  mkdir -p app/libs app/src/main/assets/voices
  get sherpa-onnx.aar app/libs/sherpa-onnx.aar
  tar xjf "$tmp/dilu.tar.bz2" -C app/src/main/assets/voices
else
  mkdir -p ios/Voices ios/Vendor
  tar xjf "$tmp/dilu.tar.bz2" -C ios/Voices
  get sherpa-onnx-ios.tar.bz2 "$tmp/ios.tar.bz2"
  tar xjf "$tmp/ios.tar.bz2" -C ios/Vendor
  get SherpaOnnx.swift ios/Vendor/SherpaOnnx.swift
  get SherpaOnnx-Bridging-Header.h ios/Vendor/SherpaOnnx-Bridging-Header.h
fi
echo "fetched for $target"
