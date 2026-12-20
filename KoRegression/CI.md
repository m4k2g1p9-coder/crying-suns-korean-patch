# Windows 회귀 시험

저장소 루트에 .github/workflows/kosetup-regression.yml과 KoRegression 폴더를 함께 둔다.
codex/kosetup-regression- 으로 시작하는 브랜치에 두 경로 중 하나의 변경을 푸시하면 실행된다.
기본 브랜치에도 워크플로가 있으면 Actions의 Run workflow에서 수동으로 실행할 수 있다.
기존 배포 파일, 릴리스, 태그는 작업 대상에 포함하지 않는다.

Windows PowerShell 5.1에서 Run.ps1을 실행한다. 전체 55개가 통과해야 하며,
F 드라이브가 있으면 5건을 건너뛰므로 CI는 실패한다. 드라이브 구성은 변경하지 않는다.
잡 요약의 Missing F 항목과 아티팩트의 두 JSON을 함께 확인한다.

- runner.json은 커밋, 러너 이미지, PowerShell 버전과 실행 직전 논리 드라이브 목록을 기록한다.
- results.json은 이번 실행의 55건에 대한 상세 기록이다. Run.ps1이 보고서를 쓰기 전에 중단되면 이 파일은 없을 수 있다.
- Assert-Report.ps1은 게임별로 11가지 사례가 한 번씩 통과했는지와 steam-no-f에서 F 경로를 건너뛴 뒤 모의 설치에 성공했는지 확인한다. hackGU는 별도 탐색 함수의 반환 경로도 검사한다.
- Steam 시험은 설치기 임시 사본에서 호스트 드라이브 전체 열거를 차단한다. F가 없는 환경의 VDF에 F:\MissingSteamLibrary를 넣는다. 실제 게임 엔진이나 배포 ZIP은 실행하지 않는다.

결과 아티팩트 이름은 kosetup-windows-실행ID-시도번호 형식이며 보관 기간은 30일이다.
