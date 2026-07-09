# 반드시 source로 실행해야 현재 셸에 환경변수가 남습니다.
#   source ./scripts/use-nexus.sh
#
# Nexus 주소가 바뀌면 이 파일이 아니라 nexus.env 하나만 고치면 됩니다.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$REPO_ROOT/nexus.env"

export NEXUS_HOST
export NEXUS_PORT
export NEXUS_URL="http://${NEXUS_HOST}:${NEXUS_PORT}"

# gradle (AMC-portal-demo-offline/settings.gradle 이 이 값을 읽음)
export NEXUS_MAVEN_URL="${NEXUS_URL}/repository/private-maven/"

# npm (npm/.npmrc 보다 env가 우선 적용됨)
export npm_config_registry="${NEXUS_URL}/repository/private-npm/"

# pip (pip.conf 보다 env가 우선 적용됨)
export PIP_INDEX_URL="${NEXUS_URL}/repository/private-pypi/simple/"
export PIP_TRUSTED_HOST="${NEXUS_HOST}"

# gradlew 자체가 받는 Gradle 배포판 URL을 nexus.env 값으로 재생성
cat > "$REPO_ROOT/AMC-portal-demo-offline/gradle/wrapper/gradle-wrapper.properties" <<EOF
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=${NEXUS_URL}/repository/private-raw/gradle/gradle-8.14.2-bin.zip
networkTimeout=10000
validateDistributionUrl=false
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
EOF

# npm/.npmrc 도 같은 주소로 재생성 (폐쇄망 클라이언트에 실제 배포되는 파일)
cat > "$REPO_ROOT/npm/.npmrc" <<EOF
# 프로젝트 루트에 .npmrc 파일 생성
registry=${npm_config_registry}
always-auth=true
EOF

echo "Nexus 모드로 전환됨 (nexus.env: ${NEXUS_HOST}:${NEXUS_PORT})"
echo "  gradle 의존성 : ${NEXUS_MAVEN_URL}"
echo "  gradle wrapper: ${NEXUS_URL}/repository/private-raw/"
echo "  npm           : ${npm_config_registry}"
echo "  pip           : ${PIP_INDEX_URL}"
