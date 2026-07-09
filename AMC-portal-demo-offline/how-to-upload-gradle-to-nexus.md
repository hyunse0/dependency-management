# UPLOAD

1. build.gradle 필요한 의존성 명시

2. ./gradlew downloadDependenciesForNexus downloadPluginsForNexus downloadImplicitBomsForNexus downloadParentPomsForNexus -PofflinePrep=true 로 의존성 다운로드
==> 다운로드 경로 : build/maven-repo/*

3. ./scripts/upload-to-nexus.sh 를 실행해서 nexus에 의존성 업로드

# DOWNLOAD

1. AMC-portal-demo-offline 경로로 이동
2. `.\gradlew build -x test -PskipToolchain --refresh-dependencies` 실행