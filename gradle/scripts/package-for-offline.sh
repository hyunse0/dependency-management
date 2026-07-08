#!/usr/bin/env bash
# 폐쇄망 PC로 전달할 프로젝트 zip 패키지를 생성한다.
# - 캐시/빌드 산출물(.gradle, build/) 제외
# - IDE 설정(.vscode/) 제외
# - gradle-wrapper.jar 는 반드시 포함 (gitignore 와 무관하게 명시 포함)
#
# 사용:
#   ./scripts/package-for-offline.sh                # dist/AMC-portal-demo-offline.zip
#   ./scripts/package-for-offline.sh my.zip         # my.zip 으로 출력

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/dist/AMC-portal-demo-offline.zip}"

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"

cd "$ROOT"

# zip 으로 묶기 (제외 패턴은 zip --exclude 사용)
zip -r "$OUT" . \
  -x '.gradle/*' \
  -x 'build/*' \
  -x '.vscode/*' \
  -x 'dist/*' \
  -x '*.iml' \
  -x '.idea/*' \
  -x 'out/*'

echo
echo "패키지 생성 완료: $OUT"
ls -lh "$OUT"
