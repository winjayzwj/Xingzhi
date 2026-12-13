#!/usr/bin/env bash
# Sign the Flutter ARM64 build on the release Mac, preserving installed app data.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

fail() { echo "$*" >&2; exit 1; }
[[ $# == 2 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $2 =~ ^[1-9][0-9]*$ ]] ||
  fail "用法：bash tool/sign_android_release.sh 1.0.4 5"

dir=build/app/outputs/flutter-apk
input="$dir/app-release.apk"
output="$dir/SmallHabits-$1-$2-arm64.apk"
[[ ! -e "$output" ]] || fail "文件已存在，请先核对该构建是否已发布。"
metadata=$(aapt dump badging "$input")
[[ "$metadata" == "package: name='com.winjay.xingzhi' versionCode='$2' versionName='$1' "* ]] ||
  fail "请核对包名、版本号和构建号。"
grep -Fxq "native-code: 'arm64-v8a'" <<<"$metadata" || fail "仅支持 ARM64 安装包。"
if grep -q '^application-debuggable' <<<"$metadata"; then
  fail "不能发布可调试的安装包。"
fi

keys="$HOME/.android/xingzhi-release"
tmp=$(mktemp "$dir/.signing.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
(
  set +x
  password=$(/usr/bin/security find-generic-password -s com.winjay.xingzhi.android.signing -a xingzhi-release -w)
  [[ -n "$password" ]] || fail "未读取到签名口令。"
  XZ_SIGN_PASS="$password" apksigner sign \
    --ks "$keys/legacy.p12" --ks-key-alias legacy --ks-pass env:XZ_SIGN_PASS \
    --next-signer --ks "$keys/release.p12" --ks-key-alias xingzhi --ks-pass env:XZ_SIGN_PASS \
    --lineage "$keys/lineage.bin" --rotation-min-sdk-version 28 \
    --v4-signing-enabled false --out "$tmp" "$input"
)

# Verify the entire supported range, then pin the active certificate on either
# side of the Android 9 rotation. Only promote a fully verified artifact.
zipalign -c -P 16 4 "$tmp"
apksigner verify "$tmp"
lineage=$(LC_ALL=C apksigner lineage --in "$tmp" --print-certs)
for capability in 'installed data' 'permission'; do
  [[ $(grep -c "^Has $capability capability *: true" <<<"$lineage") == 2 ]] ||
    fail "签名轮换未保留 $capability，旧版本可能无法覆盖安装。"
done
fingerprint() {
  apksigner verify --min-sdk-version "$1" --max-sdk-version "$1" --print-certs "$tmp" |
    awk '/certificate SHA-256 digest:/ {print $NF}'
}
[[ $(fingerprint 27) == 1d47a1b9ca96ab8dfd9b0d5229351d21bf85f2b2ac3922df66a05148c72165da ]] ||
  fail "旧版签名校验失败。"
[[ $(fingerprint 28) == 0dea84777c887f7bfd6712e3486e7d335a4f99f8aa8b0d710d74c5a60d1ab7ac ]] ||
  fail "正式签名校验失败。"
mv "$tmp" "$output"
shasum -a 256 "$output"
