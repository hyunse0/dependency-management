# 반드시 dot-source로 실행해야 현재 셸에 환경변수가 남습니다.
#   . .\scripts\use-nexus.ps1
# (그냥 실행하면 하위 프로세스에서만 설정되고 즉시 사라집니다)
#
# Nexus 주소가 바뀌면 이 파일이 아니라 nexus.env 하나만 고치면 됩니다.

$RepoRoot = Split-Path $PSScriptRoot -Parent
$envFile = Join-Path $RepoRoot "nexus.env"
$nexusEnv = @{}
Get-Content $envFile | Where-Object { $_ -match '^\s*([A-Z_]+)=(.*)$' } | ForEach-Object {
    $nexusEnv[$matches[1]] = $matches[2].Trim()
}
$NexusHost = $nexusEnv['NEXUS_HOST']
$NexusPort = $nexusEnv['NEXUS_PORT']

$env:NEXUS_HOST = $NexusHost
$env:NEXUS_PORT = $NexusPort
$env:NEXUS_URL  = "http://$($NexusHost):$($NexusPort)"

# gradle (AMC-portal-demo-offline/settings.gradle 이 이 값을 읽음)
$env:NEXUS_MAVEN_URL = "$($env:NEXUS_URL)/repository/private-maven/"

# npm (npm/.npmrc 보다 env가 우선 적용됨)
$env:npm_config_registry = "$($env:NEXUS_URL)/repository/private-npm/"

# pip (pip.conf/pip.ini 보다 env가 우선 적용됨)
$env:PIP_INDEX_URL = "$($env:NEXUS_URL)/repository/private-pypi/simple/"
$env:PIP_TRUSTED_HOST = $NexusHost

# gradlew 자체가 받는 Gradle 배포판 URL을 nexus.env 값으로 재생성
@"
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=$($env:NEXUS_URL)/repository/private-raw/gradle/gradle-8.14.2-bin.zip
networkTimeout=10000
validateDistributionUrl=false
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
"@ | Set-Content "$RepoRoot\AMC-portal-demo-offline\gradle\wrapper\gradle-wrapper.properties"

# npm/.npmrc 도 같은 주소로 재생성 (폐쇄망 클라이언트에 실제 배포되는 파일)
@"
# 프로젝트 루트에 .npmrc 파일 생성
registry=$($env:npm_config_registry)
always-auth=true
"@ | Set-Content "$RepoRoot\npm\.npmrc"

Write-Host "Nexus 모드로 전환됨 (nexus.env: $NexusHost`:$NexusPort)"
Write-Host "  gradle 의존성 : $env:NEXUS_MAVEN_URL"
Write-Host "  gradle wrapper: $env:NEXUS_URL/repository/private-raw/"
Write-Host "  npm           : $env:npm_config_registry"
Write-Host "  pip           : $env:PIP_INDEX_URL"
