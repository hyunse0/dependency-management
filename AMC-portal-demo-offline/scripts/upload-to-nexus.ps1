param(
    [string]$NEXUS_URL = $null,
    [string]$NEXUS_REPO = "private-maven",
    [string]$NEXUS_USER = "admin",
    [string]$NEXUS_PASS = "비밀번호",
    [string]$REPO_DIR = "build/maven-repo",
    [int]$PARALLEL = 8
)

$ErrorActionPreference = "Stop"

# NEXUS_URL 이 명시/환경변수로 안 오면 nexus.env(주소 단일 관리 파일)에서 읽는다.
if (-not $NEXUS_URL) {
    if ($env:NEXUS_URL) {
        $NEXUS_URL = $env:NEXUS_URL
    } else {
        $nexusEnvFile = Join-Path $PSScriptRoot "..\..\nexus.env"
        if (-not (Test-Path $nexusEnvFile)) { throw "nexus.env 를 찾을 수 없습니다: $nexusEnvFile" }
        $vars = @{}
        Get-Content $nexusEnvFile | Where-Object { $_ -match '^\s*([A-Z_]+)=(.*)$' } |
            ForEach-Object { $vars[$matches[1]] = $matches[2].Trim() }
        $NEXUS_URL = "http://$($vars['NEXUS_HOST']):$($vars['NEXUS_PORT'])"
    }
}

if (!(Test-Path $REPO_DIR)) {
    Write-Host "ERROR: $REPO_DIR 가 없습니다." -ForegroundColor Red
    exit 1
}

$BASE = "$NEXUS_URL/repository/$NEXUS_REPO"

Write-Host "Target   : $BASE"
Write-Host "Source   : $REPO_DIR"
Write-Host "Parallel : $PARALLEL"
Write-Host ""

# 업로드 대상 찾기
$files = Get-ChildItem -Path $REPO_DIR -Recurse -File |
Where-Object {
    $_.Extension -in @(".jar", ".pom", ".module", ".xml")
}

$total = $files.Count

Write-Host "업로드 대상 파일 수: $total"
Write-Host ""

if ($total -eq 0) {
    Write-Host "업로드할 파일이 없습니다." -ForegroundColor Red
    exit 1
}

foreach ($file in $files) {

    $fullPath = $file.FullName

    # 상대경로 계산
    $relativePath = $fullPath.Substring((Resolve-Path $REPO_DIR).Path.Length + 1)

    # 윈도우 경로 -> URL 경로
    $relativePath = $relativePath -replace "\\","/"

    $url = "$BASE/$relativePath"

    Write-Host "UPLOAD $relativePath"

    try {

        curl.exe `
            -u "${NEXUS_USER}:${NEXUS_PASS}" `
            --upload-file "$fullPath" `
            "$url" `
            --silent `
            --show-error `
            --fail

        Write-Host "OK   $relativePath" -ForegroundColor Green
    }
    catch {
        Write-Host "FAIL $relativePath" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "완료."