# 한글패치 공통 설치기 회귀 시험

Windows PowerShell 5.1과 Windows Forms를 사용할 수 있는 일반 Windows 데스크톱에서 실행한다. 관리자 권한이나 게임, Steam, Pester, 인터넷 연결은 필요 없다. 압축을 짧은 로컬 경로에 풀고 이 폴더에서 아래 명령을 실행한다. F 드라이브가 없는 PC에서 전체 시험을 수행할 수 있다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Run.ps1
$LASTEXITCODE
```

매번 도구 폴더에 `results-날짜-시각-밀리초.json`이 생긴다. 특정 게임만 실행하거나 다른 저장소의 설치기를 읽으려면 아래처럼 지정한다. 출력은 **존재하지 않는** JSON 파일로 지정한다. 같은 이름을 다시 사용하면 덮어쓰기 전에 중단된다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Run.ps1 -Config .\configs\hack-gu.json -Report .\hack-run-01.json
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Run.ps1 -Setup C:\src\patch\tools\setup\KoSetup.ps1 -Config C:\src\patch\tools\setup\setup.json
```

- 추가 게임은 별도 이름으로 `configs`에 setup.json을 복사한다. 폴더의 JSON을 모두 읽고 각 games 항목을 독립 실행한다. 여러 게임을 선택하는 콤보박스 동작은 범위 밖이다.
- 현재 지원하는 계약은 name, detect 또는 detectAny, steamDirs, install·restore 두 작업과 각각의 label, 단일 PS1 파일명, 인수 `-Mode Install|Restore -GameDir {dir}` 순서다. 확장자가 있으면 빈 파일, 없으면 디렉터리를 만든다. detectAny는 첫 후보를 사용한다. Python, 배치, 내장 복사 방식은 별도 어댑터가 필요하다.
- `-ValidateOnly`는 구문과 설정만 검사한다. PowerShell 7에서도 가능하다. 동봉한 validation.json은 이 모드로 만든 기록이다. 실행 시험으로 집계하지 않는다.
- `-TimeoutSeconds 40`은 단계당 기본 제한이다. 시간 초과 시 해당 자식 프로세스 트리의 종료를 시도한다. 로컬 TEMP 경로는 F 이외의 드라이브를 사용한다. TEMP와 출력 폴더에는 쓰기 권한이 필요하다.

## 무엇을 검사하는가

| cases[].id | 기대 결과 |
|---|---|
| roundtrip | 한글과 공백을 포함한 위치에서 설치 후 백업과 변경 내용을 확인하고 같은 폴더를 복구해 원본과 백업 제거를 확인 |
| child-folder | 하위 폴더를 입력하면 상위의 실제 모의 게임 디렉터리를 엔진에 전달 |
| steam-vdf | 첫 라이브러리가 사라져도 두 번째 VDF 경로의 steamapps/common과 게임별 steamDirs로 자동 탐색 |
| steam-no-f | 실제 F가 없을 때 VDF 첫 항목을 F:\MissingSteamLibrary로 넣고 뒤의 유효한 게임을 찾아 설치. F가 있으면 skip |
| steam-manifest | 시험용 AppID의 appmanifest에만 있는 다른 설치명으로 탐색 |
| missing-folder | 존재하지 않는 경로에서 경고하고 호출하지 않음. TestOut.exit은 null |
| wrong-folder | 기존 폴더에 게임 표식이 없으면 ASK 경고 후 시험 모드의 자동 승인으로 엔진 호출. 모의 파일 변경은 금지 |
| missing-engine | 가짜 엔진을 생략하면 시작 실패 안내와 -1 |
| failure | 엔진이 37을 반환하면 실패 안내, 원본 보존 |
| warning | 임시 warnCodes에 등록한 9를 부분 완료로 처리 |
| accepted | 임시 okCodes에 등록한 7을 성공으로 처리 |

모든 호출에서 인수, stdout과 stderr, 경로, 상태와 알림을 대조한다. 자동 탐색은 TestDir을 생략하고 나머지는 TestDir을 직접 전달한다. TestAction과 TestOut은 항상 지정한다. 게임 파일이 없는 기존 폴더에서 ‘아니요’를 누르는 수동 동작과 실제 패치 엔진의 데이터 무결성, 실패 도중의 롤백은 검증하지 않는다.

## 격리와 출처

- [공통 KoSetup.ps1](https://github.com/m4k2g1p9-coder/crying-suns-korean-patch/blob/main/tools/setup/KoSetup.ps1)의 Git blob `82bd2a829018d36aa5c29b12d8110b4e0ad74e8b`를 KoSetup.ps1.fixture로 보관했다. 변경 이력은 [배포 공지](https://github.com/m4k2g1p9-coder/m4k2g1p9-coder.github.io/blob/main/data.js)를 참고한다.
- [캐서린](https://github.com/m4k2g1p9-coder/catherine-classic-korean-patch/tree/main/tools/setup), [크라잉 선즈](https://github.com/m4k2g1p9-coder/crying-suns-korean-patch/tree/main/tools/setup), [.hack//G.U.](https://github.com/m4k2g1p9-coder/hack-gu-korean-patch/tree/main/tools/setup), [VtM](https://github.com/m4k2g1p9-coder/vtm-new-york-korean-patch/tree/main/tools/setup)의 setup.json을 사용했다. vtm-new-york.json은 Coteries이고 shadows.json은 별도 setup.shadows.json이다.
- [hackGU의 tools/Patch.ps1](https://github.com/m4k2g1p9-coder/hack-gu-korean-patch/blob/main/tools/Patch.ps1) 중 Test-GameDir과 Find-GameDir만 HackDiscovery.ps1에 보관했다. steam-vdf와 steam-no-f에서 그 함수도 호출한다. 나중에 원본 탐색 코드가 바뀌면 두 함수의 사본도 갱신해야 한다.
- 각 사례는 고유 TEMP 폴더에 설정, 설치기, 가짜 엔진과 테스트 데이터를 만들고 마지막에 정리한다. 게임 프로세스 검사와 extraDirs는 제외하고 Steam 시험은 자식의 ProgramFiles를 임시 경로로 설정한다. 실제 드라이브를 순회하지 않도록 Steam용 설치기 사본과 hackGU 탐색 함수의 GetDrives()만 빈 배열로 대체한다. 탐색 함수의 ProgramFiles도 같은 임시 경로로 지정한다. 드라이브를 연결하거나 해제하지 않는다.
- 외부 -Setup은 실행되는 코드이므로 신뢰할 수 있는 공통 설치기만 지정한다. 샌드박스 기능은 없다. 드라이브 열거 코드가 바뀌면 격리 치환을 다시 검토해야 한다. 저장소와 배포 파일에는 쓰지 않는다.

## Codex와 Claude에서 읽기

```powershell
$file = Get-ChildItem -Filter 'results-*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
$r = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
$r | Select-Object schemaVersion,validationOnly,hostF,passed,failed,skipped,exitCode,errors
$r.cases | Where-Object status -ne pass | ConvertTo-Json -Depth 12
```

schemaVersion 1의 비교 키는 game과 id, steps[].action이다. 먼저 validationOnly가 false인지, errors가 비었는지, 대상 게임 수와 skipped를 확인한다. 게임 5개 전체를 실행하면 55건이다. F가 있으면 그중 5건을 건너뛴다. exitCode 0은 실행한 시험이 모두 기대와 일치한 경우, 1은 사례 실패, 2는 환경·설정·정리 오류다. 시험 도구의 코드와 steps[].processExit(설치기 프로세스), steps[].testOut.exit(엔진 결과)를 구분한다. 예를 들어 failure 사례의 정상 관측값은 각각 0, 0, 37이다.

실패 분석 시 setupSHA256, games[].configSHA256으로 입력을 구분하고 error, expectedDir, expectedExit, expectedCall과 engine, testOut의 dir·state·notes·log를 대조한다. 임시 경로와 소요 시간은 실행마다 다르다. 외부에 결과를 공유할 때 경로에 포함된 사용자 이름을 확인한다.
