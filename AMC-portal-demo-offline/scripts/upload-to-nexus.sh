#!/usr/bin/env bash
# Nexus Repository Manager 3 의 maven2(hosted) 레포지토리에
# build/maven-repo/ 하위 아티팩트를 일괄 업로드한다.
#
# 사용 예:
#   NEXUS_USER=admin NEXUS_PASS='...' ./scripts/upload-to-nexus.sh
# (NEXUS_URL 을 안 넘기면 루트 nexus.env 값을 사용한다)
#
# 옵션 환경변수:
#   REPO_DIR      업로드할 로컬 maven 레포지토리 루트 (기본 build/maven-repo)
#   PARALLEL      동시 업로드 개수 (기본 8)
#   INCLUDE_SRC   1이면 -sources/-javadoc 도 업로드 (기본 1)

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -z "${NEXUS_URL:-}" && -f "$ROOT/nexus.env" ]]; then
  source "$ROOT/nexus.env"
  NEXUS_URL="http://${NEXUS_HOST}:${NEXUS_PORT}"
fi

: "${NEXUS_URL:?NEXUS_URL 환경변수 필요 (예: http://nexus.local:8081)}"
: "${NEXUS_REPO:?NEXUS_REPO 환경변수 필요 (예: maven-hosted)}"
: "${NEXUS_USER:?NEXUS_USER 환경변수 필요}"
: "${NEXUS_PASS:?NEXUS_PASS 환경변수 필요}"

REPO_DIR="${REPO_DIR:-build/maven-repo}"
PARALLEL="${PARALLEL:-8}"
INCLUDE_SRC="${INCLUDE_SRC:-1}"

if [[ ! -d "$REPO_DIR" ]]; then
  echo "ERROR: $REPO_DIR 가 없습니다. 먼저 './gradlew downloadDependenciesForNexus' 실행." >&2
  exit 1
fi

BASE="${NEXUS_URL%/}/repository/${NEXUS_REPO}"

echo "Target : $BASE"
echo "Source : $REPO_DIR"
echo "Parallel: $PARALLEL"
echo

upload_one() {
  local f="$1"
  local rel="${f#"$REPO_DIR"/}"
  local url="$BASE/$rel"

  local code
  code=$(curl -sS -o /dev/null -w '%{http_code}' \
    -u "$NEXUS_USER:$NEXUS_PASS" \
    --upload-file "$f" "$url" || echo "000")

  case "$code" in
    200|201|204) printf 'OK  %s\n' "$rel" ;;
    400) printf 'SKIP(400) %s  (이미 존재하거나 redeploy 금지 정책)\n' "$rel" ;;
    *)   printf 'FAIL(%s) %s\n' "$code" "$rel" >&2 ; return 1 ;;
  esac
}
export -f upload_one
export NEXUS_USER NEXUS_PASS BASE REPO_DIR

# 업로드 대상 파일 추리기 (.jar / .pom / .module / .xml 메타)
if [[ "$INCLUDE_SRC" == "1" ]]; then
  PATTERN='.*\.\(jar\|pom\|module\|xml\)$'
else
  PATTERN='.*\.\(jar\|pom\|module\|xml\)$'
fi

mapfile -t FILES < <(find "$REPO_DIR" -type f -regex "$PATTERN" \
  $([[ "$INCLUDE_SRC" != "1" ]] && echo "! -name *-sources.jar ! -name *-javadoc.jar"))

TOTAL="${#FILES[@]}"
echo "업로드 대상 파일 수: $TOTAL"
echo

if (( TOTAL == 0 )); then
  echo "업로드할 파일이 없습니다." >&2
  exit 1
fi

# 병렬 업로드 (xargs -P)
printf '%s\n' "${FILES[@]}" | xargs -I{} -P "$PARALLEL" bash -c 'upload_one "$@"' _ {}

echo
echo "완료."
