# Crying Suns 한글패치

Crying Suns 비공식 한글패치입니다.

**대상:** Steam판 Crying Suns (Windows 빌드 304, Unity 2018.4)

대화·이벤트 8,935개 문구와 메뉴·UI·아이템 설명 2,529개를 한국어로 바꿉니다. 튜토리얼 요약·포스터 등 그림 속 글자 216개를 한글로 다시 그렸고, 일본어 슬롯 글꼴 5종에 Noto Sans KR 한글을 넣었습니다.

## 받기

- [Crying-Suns-Korean-Patch-v1.0.zip](https://github.com/m4k2g1p9-coder/crying-suns-korean-patch/releases/download/v1.0/Crying-Suns-Korean-Patch-v1.0.zip)

[Releases](https://github.com/m4k2g1p9-coder/crying-suns-korean-patch/releases)에서도 받을 수 있습니다.

## 설치

1. 게임을 완전히 종료합니다.
2. ZIP을 새 폴더에 모두 풉니다. 안에 든 `data.zip`은 풀지 않습니다.
3. `설치.cmd`를 실행합니다. Steam 라이브러리에서 게임 폴더를 자동으로 찾고, 못 찾으면 경로를 묻습니다.
4. 게임 설정에서 언어를 일본어(日本語) 슬롯으로 고르면 한국어가 나옵니다. 언어 목록에는 '한국어'로 표시됩니다.

되돌리려면 `원상복구.cmd`를 실행합니다. Steam 업데이트 전에는 먼저 원상복구하세요. 게임 버전이 달라 설치가 멈추면 패치도 새 버전이 필요합니다.

## 알려진 제한

- 로고·타이틀·상표·크레디트와 일부 작은 장식 글자는 영어로 남습니다.
- 게임 화면에서의 줄 잘림을 모두 확인하지는 못했습니다.

## 설치기 구조

ZIP에는 게임 데이터가 들어 있지 않습니다. `data.zip`에는 바뀌는 파일마다 원본 대비 차분(B4K1 형식)과 SHA-256 목록(`manifest.json`)만 있습니다.

- `patch.ps1 -Mode Install`: 원본 SHA-256을 확인하고 임시 파일로 한글 파일을 만든 뒤, 해시가 맞을 때만 원본을 `_ko_patch_backup`에 보관하고 교체합니다. 버전이 다른 파일이 하나라도 있으면 아무것도 바꾸지 않습니다.
- `patch.ps1 -Mode Restore`: 백업을 되돌리고 패치가 추가한 파일만 지웁니다.
- `patch.ps1 -Mode Check`: 상태만 보여 줍니다.
- `tools/kpkg.py`: 원본 폴더와 패치 결과 폴더에서 `data.zip`을 만드는 도구입니다.

설치기는 Windows 기본 PowerShell 5.1만 사용합니다.

## 라이선스

한글 글꼴은 Noto 글꼴(SIL Open Font License 1.1)을 씁니다. 비공식 팬 번역이며, 원작의 모든 권리는 원 저작권자에게 있습니다.

오류는 [Issues](https://github.com/m4k2g1p9-coder/crying-suns-korean-patch/issues)로 알려 주세요.
