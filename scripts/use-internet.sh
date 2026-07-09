# 반드시 source로 실행해야 현재 셸에 환경변수가 남습니다.
#   source ./scripts/use-internet.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

export npm_config_registry="https://registry.npmjs.org/"
export PIP_INDEX_URL="https://pypi.org/simple/"

unset PIP_TRUSTED_HOST
unset NEXUS_MAVEN_URL
unset NEXUS_URL
unset NEXUS_HOST
unset NEXUS_PORT

# gradlew 자체가 받는 Gradle 배포판도 공식 CDN을 보도록 재생성
cat > "$REPO_ROOT/AMC-portal-demo-offline/gradle/wrapper/gradle-wrapper.properties" <<'EOF'
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=https://services.gradle.org/distributions/gradle-8.14.2-bin.zip
networkTimeout=10000
validateDistributionUrl=false
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
EOF

echo "인터넷 모드로 전환됨 (이 셸 세션 + gradle-wrapper.properties)"
echo "  gradle 의존성 : Maven Central"
echo "  gradle wrapper: services.gradle.org"
echo "  npm           : ${npm_config_registry}"
echo "  pip           : ${PIP_INDEX_URL}"
