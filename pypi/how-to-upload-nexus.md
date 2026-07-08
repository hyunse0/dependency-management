# 폐쇄망 배포를 위한 Python 패키지 Nexus 업로드 가이드

이 문서는 인터넷이 연결된 환경에서 [server/requirements.txt](server/requirements.txt)에 명시된 Python 패키지를 다운로드한 뒤, 폐쇄망(인터넷 차단) 환경의 사내 Nexus Repository에 업로드하여 `pip install` 로 사용할 수 있도록 하는 과정을 정리한 것입니다.

---

## 1. 사전 준비

### 1.1 필요한 환경
- **온라인 작업 PC**: 인터넷이 연결된 환경 (패키지 다운로드용)
- **Python**: `server/Dockerfile`과 동일한 버전 권장 (Python 3.12)
- **pip**: 25.x 이상 권장 (`pip install --upgrade pip`)
- **Nexus Repository Manager 3.x**: PyPI(hosted) 타입의 리포지토리가 사전에 생성되어 있어야 함
- **Nexus 계정**: 해당 hosted 리포지토리에 대한 쓰기 권한 보유

### 1.2 Nexus 리포지토리 준비 (관리자 작업)
Nexus 관리자 페이지(`http://<nexus-host>:8081`)에서 다음 두 종류의 리포지토리를 미리 생성합니다.

1. **PyPI (hosted)** : 다운로드한 wheel을 업로드할 사내 저장소
   - Name 예시: `pypi-internal`
   - Deployment policy: `Allow redeploy`
2. **PyPI (proxy)** *(선택)* : 추후 외부 PyPI 캐시용
   - Remote storage: `https://pypi.org/`

위 두 리포지토리를 **PyPI (group)** 으로 묶어두면(`pypi-all` 등) 클라이언트는 하나의 URL로 모두 조회 가능합니다.

---

## 2. 온라인 환경에서 패키지 다운로드

`server/requirements.txt`에 정의된 의존성과 그 전이 의존성(transitive dependencies)까지 모두 wheel 파일로 받아둡니다.

### 2.1 작업 디렉터리 이동
```bash
cd /path/to/reco-act
```

### 2.2 Linux용 wheel 다운로드
폐쇄망 운영 서버가 **Linux(x86_64)** 인 경우 — 본 프로젝트의 운영 환경입니다.

```bash
# 기존 wheels/ 디렉터리를 비우고 새로 받고자 하는 경우
rm -rf wheels && mkdir wheels

pip download \
  -r server/requirements.txt \
  -d wheels/ \
  --platform manylinux2014_x86_64 \
  --platform manylinux_2_17_x86_64 \
  --platform manylinux_2_28_x86_64 \
  --python-version 312 \
  --implementation cp \
  --abi cp312 \
  --only-binary=:all:
```

> `--only-binary=:all:` 을 지정하면 source distribution(`.tar.gz`)이 아닌 wheel(`.whl`)만 받습니다. 폐쇄망에서는 컴파일 환경이 없는 경우가 많기 때문에 반드시 wheel로 받아야 합니다.

### 2.3 Windows용 wheel 다운로드 (선택)
개발자가 Windows에서 동일한 패키지를 설치해야 하는 경우입니다.

```bash
rm -rf wheels-win && mkdir wheels-win

pip download \
  -r server/requirements.txt \
  -d wheels-win/ \
  --platform win_amd64 \
  --python-version 312 \
  --implementation cp \
  --abi cp312 \
  --only-binary=:all:
```

### 2.4 다운로드 결과 확인
```bash
ls wheels/     | wc -l    # Linux용 wheel 개수
ls wheels-win/ | wc -l    # Windows용 wheel 개수
```

대략 70~80개 내외의 `.whl` 파일이 생성됩니다.

---

## 3. wheel 메타데이터 보정 (필요 시)

일부 패키지(예: `certifi` 등 신규 버전)는 `Metadata-Version: 2.1` 임에도 `License-Expression:` 필드를 포함하고 있어, 구버전 `pip`/`twine`/Nexus가 거부하는 경우가 있습니다.

본 저장소의 [fix_metadata.py](fix_metadata.py) 스크립트로 일괄 보정합니다.

```bash
# Linux wheel 보정
python fix_metadata.py wheels/*.whl

# Windows wheel 보정
python fix_metadata.py wheels-win/*.whl
```

스크립트는 문제가 되는 wheel의 `METADATA` 안에서 `Metadata-Version: 2.1` → `Metadata-Version: 2.4` 로만 치환하며, 변경이 발생한 파일에 대해서만 `FIXED: <파일명>` 을 출력합니다.

---

## 4. Nexus에 wheel 업로드

`twine` 을 사용해 한 번에 업로드하는 방식을 권장합니다.

### 4.1 twine 설치
폐쇄망 측에 `twine` 이 없다면, 위 wheel 다운로드 단계에서 함께 받아두거나 사내에서 별도로 설치합니다.

```bash
pip install twine
```

### 4.2 인증 정보 설정
홈 디렉터리에 `~/.pypirc` 를 생성합니다.

```ini
[distutils]
index-servers =
    nexus

[nexus]
repository = http://<nexus-host>:8081/repository/private-pypi/
username   = <nexus-user>
password   = <nexus-password>
```

> 보안상 비밀번호를 파일에 직접 기재하는 대신 환경변수 `TWINE_USERNAME`, `TWINE_PASSWORD` 를 사용하는 것을 권장합니다.

### 4.3 업로드 실행

```bash
# Linux wheel 일괄 업로드
twine upload -r nexus wheels/*.whl

# Windows wheel 일괄 업로드 (필요 시)
twine upload -r nexus wheels-win/*.whl
```

이미 같은 버전이 업로드되어 있는 경우 `twine` 은 기본적으로 실패합니다. 재배포가 필요하면 Nexus 리포지토리의 **Deployment policy** 를 `Allow redeploy` 로 설정하거나, `--skip-existing` 옵션을 함께 사용합니다.

```bash
twine upload -r nexus --skip-existing wheels/*.whl
```

### 4.4 (대안) Nexus REST API 로 업로드
`twine` 사용이 어려운 환경에서는 `curl` 로 한 개씩 업로드할 수도 있습니다.

```bash
for f in wheels/*.whl; do
  curl -u <nexus-user>:<nexus-password> \
       --upload-file "$f" \
       "http://<nexus-host>:8081/repository/pypi-internal/packages/$(basename "$f")"
done
```

---

## 5. 폐쇄망 클라이언트(서버/개발 PC) pip 설정

폐쇄망의 운영 서버 또는 개발 PC가 Nexus를 PyPI 대신 바라보도록 설정합니다.

### 5.1 사용자 또는 시스템 단위 설정
- Linux/macOS: `~/.pip/pip.conf` 또는 `/etc/pip.conf`
- Windows: `%APPDATA%\pip\pip.ini`

```ini
[global]
index-url       = http://<nexus-host>:8081/repository/pypi-internal/simple/
trusted-host    = <nexus-host>
timeout         = 60

# 그룹 리포지토리(pypi-all)를 만들었다면 그쪽을 가리키는 것을 권장
# index-url = http://<nexus-host>:8081/repository/pypi-all/simple/
```

### 5.2 설치 확인
```bash
pip install -r server/requirements.txt
```

`pip` 가 외부 PyPI가 아닌 Nexus만 조회하는지 확인하려면 `-vvv` 옵션으로 첫 요청 URL을 확인합니다.

---

## 6. Docker 빌드에서 Nexus 사용

[server/Dockerfile](server/Dockerfile)에서 의존성 설치 단계가 Nexus를 사용하도록 빌드 인자 또는 `pip.conf` 를 전달하면 됩니다. 운영 빌드 시점에 아래 중 한 가지 방식을 사용합니다.

**방법 A. 빌드 인자로 전달**
```dockerfile
ARG PIP_INDEX_URL
ARG PIP_TRUSTED_HOST
RUN pip install --no-cache-dir \
        --index-url "$PIP_INDEX_URL" \
        --trusted-host "$PIP_TRUSTED_HOST" \
        -r requirements.txt
```

```bash
docker build \
  --build-arg PIP_INDEX_URL=http://<nexus-host>:8081/repository/pypi-internal/simple/ \
  --build-arg PIP_TRUSTED_HOST=<nexus-host> \
  -t reco-act-server ./server
```

**방법 B. `pip.conf` 를 이미지에 COPY**
- 사내 표준 `pip.conf` 를 이미지에 함께 복사하여 `pip install` 이 자동으로 Nexus를 바라보도록 합니다.

---

## 7. 새로운 패키지를 추가했을 때의 갱신 절차

1. `server/requirements.txt` 에 새 패키지 또는 버전을 추가/변경한다.
2. **2장 ~ 3장** 의 다운로드 / 메타데이터 보정 과정을 동일하게 수행한다.
3. **변경/추가된 wheel 파일만** 골라 Nexus에 업로드한다.
   ```bash
   twine upload -r nexus --skip-existing wheels/*.whl
   ```
4. 폐쇄망에서 `pip install -r server/requirements.txt` 로 정상 설치되는지 확인한다.

---

## 8. 트러블슈팅

| 증상 | 원인 / 조치 |
| --- | --- |
| `pip download` 가 `.tar.gz` 만 받고 wheel을 못 받음 | 해당 패키지의 Python/플랫폼 조합에 맞는 wheel이 PyPI에 없음. `--platform` / `--python-version` 옵션을 운영 환경과 일치시키거나, 사내에서 별도로 wheel을 빌드해야 함. |
| `twine upload` 시 `400 Bad Request: Metadata-Version` 오류 | 3장의 `fix_metadata.py` 스크립트로 보정 후 재업로드. |
| `pip install` 시 SSL 오류 | Nexus를 HTTP로 운영 중이라면 `trusted-host` 설정 필요. HTTPS인데 사내 인증서라면 사내 CA를 시스템 신뢰 저장소에 등록. |
| 같은 버전 재업로드 실패 (`409 Conflict`) | Nexus 리포지토리의 Deployment policy 를 `Allow redeploy` 로 변경하거나, `--skip-existing` 사용. |
| 폐쇄망에서 의존성 누락 발생 | 온라인에서 `pip download` 를 **실제 운영 OS와 동일한 환경**(예: `python:3.12-slim` 컨테이너) 안에서 수행해 누락된 wheel을 다시 받기. |
