param(
    [string]$NEXUS_URL = "http://10.250.104.160:8081",
    [string]$NEXUS_REPO = "private-maven",
    [string]$NEXUS_USER = "admin",
    [string]$NEXUS_PASS = "비밀번호",
    [string]$REPO_DIR = "build/maven-repo",
    [int]$PARALLEL = 8
)

$ErrorActionPreference = "Stop"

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