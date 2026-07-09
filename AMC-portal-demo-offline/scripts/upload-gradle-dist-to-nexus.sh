#!/usr/bin/env bash
# Gradle 배포 zip 을 Nexus 의 raw(hosted) 레포지토리에 업로드한다.
# 폐쇄망 PC 의 gradle-wrapper.properties 가 이 위치를 distributionUrl 로 가리킨다.
#
# 사전 준비 (Nexus UI):
#   1) Repository 메뉴에서 'raw (hosted)' 레포지토리 생성. name = raw-private
#   2) Deployment policy = Allow redeploy (선택, 재업로드 시 편함)
#
# 사용 예:
#   GRADLE_VERSION=8.14.2 NEXUS_REPO=raw-private NEXUS_USER=admin NEXUS_PASS='...' \
#     ./scripts/upload-gradle-dist-to-nexus.sh
# (NEXUS_URL 을 안 넘기면 루트 nexus.env 값을 사용한다)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -z "${NEXUS_URL:-}" && -f "$ROOT/nexus.env" ]]; then
  source "$ROOT/nexus.env"
  NEXUS_URL="http://${NEXUS_HOST}:${NEXUS_PORT}"
fi

GRADLE_VERSION="${GRADLE_VERSION:-8.14.2}"
: "${NEXUS_URL:?NEXUS_URL 필요 (예: http://nexus.local:8081)}"
: "${NEXUS_REPO:?NEXUS_REPO 필요 (예: raw-private)}"
: "${NEXUS_USER:?NEXUS_USER 필요}"
: "${NEXUS_PASS:?NEXUS_PASS 필요}"

ZIP="gradle-${GRADLE_VERSION}-bin.zip"
SRC_URL="https://services.gradle.org/distributions/${ZIP}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# 1) 로컬 Gradle 캐시에 이미 받아둔 게 있으면 그걸 쓰고, 없으면 인터넷에서 받는다.
CACHED="$(find "$HOME/.gradle/wrapper/dists" -name "$ZIP" 2>/dev/null | head -n1 || true)"
if [[ -n "$CACHED" && -f "$CACHED" ]]; then
  echo "캐시 사용: $CACHED"
  cp "$CACHED" "$WORK/$ZIP"
else
  echo "다운로드: $SRC_URL"
  curl -fSL --output "$WORK/$ZIP" "$SRC_URL"
fi

DEST_PATH="gradle/distributions/${ZIP}"
URL="${NEXUS_URL%/}/repository/${NEXUS_REPO}/${DEST_PATH}"

echo "업로드 → $URL"
code=$(curl -sS -o /dev/null -w '%{http_code}' \
  -u "$NEXUS_USER:$NEXUS_PASS" \
  --upload-file "$WORK/$ZIP" "$URL")

case "$code" in
  200|201|204) echo "OK ($code)" ;;
  *) echo "FAIL ($code)" >&2 ; exit 1 ;;
esac

echo
echo "이제 gradle-wrapper.properties 의 distributionUrl 이"
echo "  ${URL}"
echo "을 가리키는지 확인하세요."
