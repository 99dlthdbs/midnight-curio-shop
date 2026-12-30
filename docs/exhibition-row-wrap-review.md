# 전시 목록 줄바꿈 수정 검토

PR70 `0d3f3b1eedecb32789b237d2151280b7a17615ab`의 독립 Studio QA는 677×338 두 합성 클라이언트에서 상대방 전시의 `Player1: 오르골 #1 · 새 기록 2개`, `Player2: 회중시계 #1 · 새 기록 2개`가 전체 텍스트 객체에 있어도 화면에서는 끝이 잘리는 현상을 캡처했다. 두 캡처는 `/tmp/pr70-two-client-player1-shared.jpg`, `/tmp/pr70-two-client-player2-shared.jpg`이며 기존 시험은 해당 뷰와 가상 입력 조건에 한정된다.

이 후보는 인스턴스 클라이언트의 전시 행을 기존 최소 높이 이상에서 문구의 실제 글꼴·너비 측정 높이에 맞게 늘리고, 각 행의 높이와 간격을 합산해 스크롤 영역을 계산한다. 이미지와 패널의 폭, 공개·철회, 거래 화면 분리와 서버·저장 규칙은 바꾸지 않는다. 기존 고정 head와 실제 시험 결과는 변경하지 않는다.

## 검증

`CurioInstanceExhibitionRows.test.luau`는 565·677·1280 폭에서 문제 문구와 긴 이름, 행별 크기, 리스트 스크롤 범위 및 거래 창의 분리 영역을 텍스트 측정 대역으로 확인한다. `CurioInstanceExhibitionUi.test.luau`는 두 개 UI 인스턴스의 합성 공개·철회 결과와 전체 행, 화면 크기 변경·스크롤 유지·키보드 포커스 반환을 검사한다. 두 UI 사이 이벤트는 수동으로 전달한 대역이며 실제 두 이용자 통신이 아니다. 기존 직접 선택·키보드·판매 제한 및 서버 공유 회귀를 함께 실행한다. 글꼴 대역은 Roblox의 실제 줄바꿈이나 물리 입력을 검증하지 않는다.

## 독립 재검증

별도 격리 Studio에서만 다음 명령으로 만든 사본의 경로·해시와 Studio ID를 확인하고 두 로컬 사용자를 식별해 가상/물리 입력의 종류를 기록한다. 양쪽 공개 전·공개·철회 후 두 물건의 각 행 전체 및 스크롤을 565·677·PC에서 확인하고, 패널을 열고 닫으며 거래·직접 선택·포커스·판매 제한 가림을 재확인한다. 기존 QA의 표적 정답이나 9명 경로를 반복해 통과로 주장하지 않는다.

```
python3 scripts/build-instance-studio-guard.py /tmp/rows-active-known.rbxlx --inspection --context-day 1 --known-history --server active
python3 scripts/build-instance-studio-guard.py /tmp/rows-recovery-known.rbxlx --inspection --context-day 1 --known-history --server recovery
```

사용자 ID 홀짝에 따라 두 물건과 합성 전시가 주어지며, 사본은 DataStore 획득을 제거하고 실행 스크립트의 Studio 외 실행을 차단한다. `--known-history`는 표시 대역 옵션일 뿐 실제 저장 이력이나 합성 전시 수의 정합성을 증명하지 않는다. 기존 QA의 보호 사본 창과 사용자 Studio는 사용·미저장 상태가 불명확하면 닫지 않는다. 실제 게시 저장·혼합 서버·백업/복원·롤백은 미검증이며 기존 출시 차단이 유지된다.
