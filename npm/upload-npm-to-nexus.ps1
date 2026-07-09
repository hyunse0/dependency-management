param(
    [string]$NEXUS_URL   = $null,
    [string]$NEXUS_REPO  = "private-npm",
    [string]$NEXUS_USER  = "admin",
    [string]$NEXUS_PASS  = "비밀번호",
    [string]$TARBALL_DIR = "npm-tarballs",
    [int]   $PARALLEL    = 8
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# NEXUS_URL 이 명시/환경변수로 안 오면 nexus.env(주소 단일 관리 파일)에서 읽는다.
if (-not $NEXUS_URL) {
    if ($env:NEXUS_URL) {
        $NEXUS_URL = $env:NEXUS_URL
    } else {
        $nexusEnvFile = Join-Path $PSScriptRoot "..\nexus.env"
        if (-not (Test-Path $nexusEnvFile)) { throw "nexus.env 를 찾을 수 없습니다: $nexusEnvFile" }
        $vars = @{}
        Get-Content $nexusEnvFile | Where-Object { $_ -match '^\s*([A-Z_]+)=(.*)$' } |
            ForEach-Object { $vars[$matches[1]] = $matches[2].Trim() }
        $NEXUS_URL = "http://$($vars['NEXUS_HOST']):$($vars['NEXUS_PORT'])"
    }
}

# ── 1. 의존성 설치 ────────────────────────────────────────────────────────────
Write-Host "▶ npm install 실행 중..." -ForegroundColor Cyan
npm install
if ($LASTEXITCODE -ne 0) { Write-Error "npm install 실패"; exit 1 }

# ── 2. 출력 폴더 준비 ─────────────────────────────────────────────────────────
New-Item -ItemType Directory -Force -Path $TARBALL_DIR | Out-Null

# ── 3. 패키지 디렉터리 수집 ───────────────────────────────────────────────────
Write-Host "▶ 패키지 디렉터리 수집 중..." -ForegroundColor Cyan

function Get-PackageDirs([string]$nmPath) {
    $dirs = @()
    foreach ($entry in Get-ChildItem $nmPath -Directory -ErrorAction SilentlyContinue) {
        # ✅ .bin 등 dot 폴더 제외
        if ($entry.Name.StartsWith(".")) { continue }

        if ($entry.Name.StartsWith("@")) {
            foreach ($scoped in Get-ChildItem $entry.FullName -Directory -ErrorAction SilentlyContinue) {
                if ($scoped.Name.StartsWith(".")) { continue }
                $dirs += $scoped.FullName
            }
        } else {
            $dirs += $entry.FullName
        }
    }
    return $dirs
}

# ✅ test/spec 하위 node_modules 제외
$allNmPaths = @("node_modules") + (
    Get-ChildItem -Path node_modules -Recurse -Directory -Filter "node_modules" `
        -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '\\test\\|\\tests\\|\\spec\\|\\__tests__\\' } |
        Select-Object -ExpandProperty FullName
)

$packageDirs = $allNmPaths |
    ForEach-Object { Get-PackageDirs $_ } |
    Sort-Object -Unique

Write-Host "  발견된 패키지: $($packageDirs.Count)개"

# ── 4. 패킹 병렬화 ────────────────────────────────────────────────────────────
Write-Host "▶ tarball 병렬 생성 중..." -ForegroundColor Cyan

$packPool = [runspacefactory]::CreateRunspacePool(1, $PARALLEL)
$packPool.Open()

$packScript = {
    param($dir, $tarballDir)
    $out      = npm pack $dir --pack-destination $tarballDir --ignore-scripts 2>&1
    $exitCode = $LASTEXITCODE
    return [PSCustomObject]@{
        Dir      = $dir
        ExitCode = $exitCode
        Output   = ($out -join " ")
    }
}

$packJobs = foreach ($dir in $packageDirs) {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $packPool
    $ps.AddScript($packScript).
        AddArgument($dir).
        AddArgument($TARBALL_DIR) | Out-Null
    @{ PS = $ps; Handle = $ps.BeginInvoke() }
}

$pending  = [System.Collections.Generic.List[hashtable]]$packJobs
$packFail = 0

while ($pending.Count -gt 0) {
    $done = $pending | Where-Object { $_.Handle.IsCompleted }
    foreach ($job in $done) {
        $result = $job.PS.EndInvoke($job.Handle)
        $job.PS.Dispose()
        if ($result.ExitCode -ne 0) {
            Write-Host "  PACK FAIL: $($result.Dir)" -ForegroundColor Yellow
            Write-Host "             $($result.Output)" -ForegroundColor DarkYellow
            $packFail++
        }
        $pending.Remove($job) | Out-Null
    }
    if ($pending.Count -gt 0) { Start-Sleep -Milliseconds 200 }
}

$packPool.Close()
$packPool.Dispose()

if ($packFail -gt 0) {
    Write-Host "  경고: $packFail 개 패키지 팩 실패" -ForegroundColor Yellow
}

# ── 5. 업로드 준비 ────────────────────────────────────────────────────────────
$ErrorActionPreference = "Continue"

$UPLOAD_URL  = "$NEXUS_URL/service/rest/v1/components?repository=$NEXUS_REPO"
$AUTH_HEADER = "Basic $([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("${NEXUS_USER}:${NEXUS_PASS}")))"

$files = Get-ChildItem -Path $TARBALL_DIR -Recurse -File -Filter "*.tgz"
$total = $files.Count

Write-Host ""
Write-Host "▶ Nexus 업로드 시작" -ForegroundColor Cyan
Write-Host "  레지스트리 : $NEXUS_URL/repository/$NEXUS_REPO/"
Write-Host "  파일 수    : $total"
Write-Host "  병렬 수    : $PARALLEL"
Write-Host ""

if ($total -eq 0) {
    Write-Host "업로드할 .tgz 파일이 없습니다." -ForegroundColor Red
    exit 1
}

# ── 6. 업로드 Runspace Pool ───────────────────────────────────────────────────
$uploadPool = [runspacefactory]::CreateRunspacePool(1, $PARALLEL)
$uploadPool.Open()

$uploadScript = {
    param($filePath, $fileName, $uploadUrl, $authHeader)

    Add-Type -AssemblyName System.Net.Http
    $client = New-Object System.Net.Http.HttpClient
    $client.DefaultRequestHeaders.Add("Authorization", $authHeader)

    $fileStream = $null
    try {
        $fileStream  = [System.IO.File]::OpenRead($filePath)
        $fileContent = New-Object System.Net.Http.StreamContent($fileStream)
        $fileContent.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse("application/octet-stream")

        $form = New-Object System.Net.Http.MultipartFormDataContent
        $form.Add($fileContent, "npm.asset", $fileName)

        $response = $client.PostAsync($uploadUrl, $form).Result
        $code     = [int]$response.StatusCode

        if ($code -eq 204) {
            return [PSCustomObject]@{ File = $fileName; Status = "OK";   Message = "" }
        } else {
            $body = $response.Content.ReadAsStringAsync().Result
            if ($body -match "already|duplicate") {
                return [PSCustomObject]@{ File = $fileName; Status = "SKIP"; Message = "already exists" }
            } else {
                return [PSCustomObject]@{ File = $fileName; Status = "FAIL"; Message = "HTTP $code $body" }
            }
        }
    } catch {
        return [PSCustomObject]@{ File = $fileName; Status = "FAIL"; Message = "$_" }
    } finally {
        if ($fileStream) { $fileStream.Dispose() }
        $client.Dispose()
    }
}

$uploadJobs = foreach ($file in $files) {
    $ps = [powershell]::Create()
    $ps.RunspacePool = $uploadPool
    $ps.AddScript($uploadScript).
        AddArgument($file.FullName).
        AddArgument($file.Name).
        AddArgument($UPLOAD_URL).
        AddArgument($AUTH_HEADER) | Out-Null
    @{ PS = $ps; Handle = $ps.BeginInvoke() }
}

$pending      = [System.Collections.Generic.List[hashtable]]$uploadJobs
$successCount = 0
$skipCount    = 0
$failCount    = 0

while ($pending.Count -gt 0) {
    $done = $pending | Where-Object { $_.Handle.IsCompleted }
    foreach ($job in $done) {
        $results = $job.PS.EndInvoke($job.Handle)
        $job.PS.Dispose()
        foreach ($r in $results) {
            switch ($r.Status) {
                "OK"   { Write-Host "  OK   $($r.File)" -ForegroundColor Green;                  $successCount++ }
                "SKIP" { Write-Host "  SKIP $($r.File) ($($r.Message))" -ForegroundColor Yellow; $skipCount++ }
                "FAIL" { Write-Host "  FAIL $($r.File) $($r.Message)" -ForegroundColor Red;      $failCount++ }
            }
        }
        $pending.Remove($job) | Out-Null
    }
    if ($pending.Count -gt 0) { Start-Sleep -Milliseconds 200 }
}

$uploadPool.Close()
$uploadPool.Dispose()

# ── 7. 요약 ───────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "══════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  완료   성공: $successCount  스킵: $skipCount  실패: $failCount"
Write-Host "══════════════════════════════════════════" -ForegroundColor Cyan

if ($failCount -gt 0) { exit 1 }