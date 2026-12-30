# 결과 후 다음 3일 단일 선택 검토

PR67 `d9bc31a0dd709da901f3132fda209bb8145f0c06`에 쌓는 별도 후보이다. 같은 상태 전이를 실행하는 두 결과 버튼을 `다음 3일 시작` 하나로 바꾸고, 누르기 전까지 결과 상태를 유지한다. 기존 `restart` 요청과 완료 조건을 사용하며 PR67의 `continue` 호환도 서버에 남긴다. 다음 3일에는 잔액·전시·보관 물건이 유지되며 마지막 이월 거래는 먼저 처리한다. 자동 진행, 자산 초기화 및 저장 형식 변경은 없다.

이 안에서도 3일마다 결과와 명시 선택이 반복된다. 문구와 작은 화면 가독성은 디자인 담당자가 별도로 검토 중이며 이 후보가 승인을 뜻하지 않는다. PR67 및 그 기반 PR66의 변경을 중복 적용하지 않는다.

## 대역과 독립 검증

`CurioCarry`는 기존 restart·continue 요청의 호환과 두 물건, 두 사용자, 만석 이월, 재접속·중복·경합·응답 유실을 대역에서 검사한다. `CurioCompletedSummary` 및 `CurioPendingUi`는 결과·이월의 단일 버튼과 안내 연결을 검사한다. 실제 Studio 화면의 버튼 가림, 포커스와 작은 화면 문구는 확인하지 않았다.

격리된 사본을 신규 경로에 생성하고 3일차 합성 매입품에서 오늘 마감을 확인한 뒤 결과 및 선택을 재현한다. 사용자 ID의 홀짝에 따라 두 물건이 주어진다. 사본은 DataStore 획득을 제거하고 Studio 외 실행을 중단하며 실제 저장이나 네트워크를 쓰지 않는다.

```
python3 scripts/build-instance-carry-guard.py /tmp/next-active.rbxlx --server active --phase sell --day 3 --customers 2
python3 scripts/build-instance-carry-guard.py /tmp/next-recovery.rbxlx --server recovery --phase sell --day 3 --customers 2
```

전시·대기 40건은 미확정 가정이고 만석·판매 소진 후 판매를 원치 않는 경우 등에 무한 진행을 보장하지 않는다. 실제 게시 저장, 혼합 서버 및 구서버 차단·종료, 백업·복원과 롤백은 미검증이며 기존 출시 차단을 유지한다.
