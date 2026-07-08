# Upload
## Windows (PowerShell)
1. package.json, npm-upload-to-nexus.ps1이 있는 경로로 이동
2. Script 실행 권한 설정  
    `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser`
3. 업로드 실행  
    `.\upload-npm-to-nexus.ps1 -NEXUS_USER "id" -NEXUS_PASS "password"`

<br>

> **[업로드 실행 시 동작 순서]**  
>    1. 스크립트 실행 경로에 node_modules 폴더가 생성되며 의존성이 설치됨  
>    2. 설치된 의존성을 npm-tarballs 폴더에 .tgz 파일로 추출  
>    3. 추출된 .tgz 파일이 Nexus의 private-npm 저장소에 업로드됨

<br>

# Download
## Windows (PowerShell)
1. 프로젝트 폴더에 .npmrc, package.json 다운로드
2. 해당 경로에서 의존성 설치 
    `npm install`
3. 2 실행 이후 node_modules 폴더에 의존성 다운로드 됨