# dependency-management

폐쇄망(인터넷 차단) 환경에 배포하기 위해, 각 언어/빌드 생태계별 의존성을 사내 Nexus Repository에 업로드/다운로드하는 방법을 정리한 저장소입니다.

생태계별로 디렉토리가 분리되어 있고, 각 디렉토리 하위의 `.md` 가이드 문서를 따라 진행하면 됩니다.

## 디렉토리 구성

| 디렉토리 | 생태계 | 가이드 문서 |
| --- | --- | --- |
| [`AMC-portal-demo-offline/`](AMC-portal-demo-offline/) | Gradle (Java/Spring Boot) | [how-to-upload-gradle-to-nexus.md](AMC-portal-demo-offline/how-to-upload-gradle-to-nexus.md) |
| [`npm/`](npm/) | npm (Node.js) | [how-to-upload-npm-to-nexus.md](npm/how-to-upload-npm-to-nexus.md) |
| [`pypi/`](pypi/) | pip (Python) | [how-to-upload-nexus.md](pypi/how-to-upload-nexus.md) |

- `AMC-portal-demo-offline/`은 실제 Spring Boot 프로젝트를 그대로 넣어, Gradle 의존성 다운로드/업로드가 실전과 동일한 조건에서 정상 동작하는지 확인하는 용도입니다.
- `npm/`, `pypi/`는 각각 최소 구성(`package.json`/`.npmrc`, `requirements.txt`)만 두고 다운로드/업로드 절차를 검증합니다.

## 사용법

1. 테스트하려는 생태계의 디렉토리로 이동
2. 해당 디렉토리의 `how-to-upload-*.md` 문서를 순서대로 따라 진행 (온라인 환경에서 의존성 다운로드 → Nexus 업로드 → 폐쇄망 클라이언트에서 설치 확인)

## Nexus / 인터넷 전환 (루트에서 한 번에)

Nexus 접속 정보를 디렉토리마다 따로 설정할 필요 없이, 루트의 스크립트로 현재 셸 세션의 gradle/npm/pip 설정을 한 번에 전환할 수 있습니다.

```powershell
# Nexus 모드 (사내망)
. .\scripts\use-nexus.ps1

# 인터넷 모드 (Nexus 미접속 시 공식 레지스트리 사용)
. .\scripts\use-internet.ps1
```

```bash
# Git Bash / Linux
source ./scripts/use-nexus.sh
source ./scripts/use-internet.sh
```

> **주의**: 반드시 `. `(dot-source) 또는 `source`로 실행해야 합니다. 그냥 실행하면 하위 프로세스에만 환경변수가 설정되고 스크립트 종료와 동시에 사라져서 전환이 적용되지 않습니다.

내부적으로 `NEXUS_MAVEN_URL`(gradle), `npm_config_registry`(npm), `PIP_INDEX_URL`/`PIP_TRUSTED_HOST`(pip) 환경변수를 설정하며, 각 도구는 기존 설정 파일(`.npmrc`, `pip.ini`, `settings.gradle`)보다 이 환경변수를 우선 적용합니다. 새 셸을 열면 다시 초기화되므로, 작업 시작 시 매번 원하는 모드로 한 번 실행해주면 됩니다.

### Nexus 주소가 바뀌면

[`nexus.env`](nexus.env) 하나만 수정하면 됩니다.

```
NEXUS_HOST=10.250.104.160
NEXUS_PORT=8081
```

이 값을 바꾼 뒤 `scripts\use-nexus.ps1`(또는 `.sh`)을 다시 실행하면:
- gradle/npm/pip 환경변수
- `AMC-portal-demo-offline/gradle/wrapper/gradle-wrapper.properties` (gradlew 자체 배포판 다운로드 주소)
- `npm/.npmrc` (폐쇄망 클라이언트에 실제 배포되는 파일)

가 전부 새 주소로 재생성됩니다. 업로드 스크립트(`upload-to-nexus.*`, `upload-npm-to-nexus.ps1`, `upload-gradle-dist-to-nexus.sh`)도 `NEXUS_URL`을 직접 안 넘기면 자동으로 `nexus.env` 값을 사용합니다.
