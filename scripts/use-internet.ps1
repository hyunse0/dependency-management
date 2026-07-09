# 반드시 dot-source로 실행해야 현재 셸에 환경변수가 남습니다.
#   . .\scripts\use-internet.ps1

$RepoRoot = Split-Path $PSScriptRoot -Parent

# 공식 레지스트리를 명시적으로 지정 (시스템에 저장된 pip.ini/.npmrc가
# Nexus를 가리키고 있어도 env가 우선순위가 높아 덮어씀)
$env:npm_config_registry = "https://registry.npmjs.org/"
$env:PIP_INDEX_URL = "https://pypi.org/simple/"

Remove-Item Env:\PIP_TRUSTED_HOST -ErrorAction SilentlyContinue
Remove-Item Env:\NEXUS_MAVEN_URL -ErrorAction SilentlyContinue
Remove-Item Env:\NEXUS_URL -ErrorAction SilentlyContinue
Remove-Item Env:\NEXUS_HOST -ErrorAction SilentlyContinue
Remove-Item Env:\NEXUS_PORT -ErrorAction SilentlyContinue

# gradlew 자체가 받는 Gradle 배포판도 공식 CDN을 보도록 재생성
@"
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=https://services.gradle.org/distributions/gradle-8.14.2-bin.zip
networkTimeout=10000
validateDistributionUrl=false
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
"@ | Set-Content "$RepoRoot\AMC-portal-demo-offline\gradle\wrapper\gradle-wrapper.properties"

Write-Host "인터넷 모드로 전환됨 (이 셸 세션 + gradle-wrapper.properties)"
Write-Host "  gradle 의존성 : Maven Central"
Write-Host "  gradle wrapper: services.gradle.org"
Write-Host "  npm           : $env:npm_config_registry"
Write-Host "  pip           : $env:PIP_INDEX_URL"
