# PC 전시 열기·감정 시작 버튼 분리

PR71 `b57fe5dbd567f65c70934892631af0a6bef74370`의 독립 Studio 두 사용자 QA에서 565·677의 전시 첫 행과 마지막 행, 공개·철회 및 스크롤이 확인됐다. 같은 장치 시뮬레이터를 1280×720으로 바꾼 대기 화면에서는 전시 패널 개폐와 관계없이 `전시 보기`가 `물건 살펴보기`의 우측을 가렸다. `/tmp/pr71-live-1280-opener-overlap.jpg`와 `/tmp/pr71-live-1280-player1.jpg`가 그 조건을 보여 준다. PR71에서 새로 유발된 결함이라는 증거는 없다.

이 후보는 화면 폭이 800보다 크고 감정 화면이 닫혀 있을 때만 전시 버튼을 감정 버튼의 왼쪽으로 옮겨 8픽셀 간격을 둔다. 565·677의 기존 배치, 감정 화면이 열린 상태의 위치, 전시 패널·행·스크롤과 서버·거래는 바꾸지 않는다. 전시 패널 자체와 대기 인사 영역이 열림 상태에서 어떻게 겹치는지는 이번 두 버튼 분리의 근거가 아니며 독립 화면 검토가 필요하다.

`CurioExhibitionEntrySeparation`은 실제 인스턴스의 대기 및 전시 배치 함수를 함께 실행해 565·677·801·900·1280·1920의 대역에서 열림/닫힘과 버튼 44픽셀 높이 및 분리를 확인한다. 기존 두 사용자 전시 UI 대역은 화면 크기 변경, 공개/철회, 스크롤·거래 분리·키보드 포커스를 검사하고, 직접 선택과 판매 제한 회귀도 유지한다. 이는 Roblox 렌더나 물리 입력의 증거가 아니다.

독립 QA는 격리된 Studio에서 두 로컬 사용자의 1280×720 열린/닫힌 화면과 두 버튼의 실제 표시·클릭 영역, 565·677 회귀, 전시 행·스크롤·공개·철회, 감정 직접 선택·키보드·터치 및 패널 주변 문구를 확인해야 한다. 아래 생성기는 합성 기록을 쓰며 Studio 외 실행 차단 및 DataStore 획득 부재를 검사한다. 기존 사용 중이거나 상태를 알 수 없는 Studio 창은 닫거나 변경하지 않는다.

```
python3 scripts/build-instance-studio-guard.py /tmp/separation-active.rbxlx --inspection --context-day 1 --known-history --server active
python3 scripts/build-instance-studio-guard.py /tmp/separation-recovery.rbxlx --inspection --context-day 1 --known-history --server recovery
```

기존 PR71·70을 중복 적용하지 않는다. 실제 게시 저장, 혼합 서버·구서버 차단/종료, 백업·복원·롤백은 미검증이며 기존 출시 차단을 유지한다.
