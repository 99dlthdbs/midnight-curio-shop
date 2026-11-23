# Midnight Curio Shop · 심야 골동품점

이상한 물건의 진짜 가치와 취급법을 밝혀내고, 흥정으로 나만의 골동품점을 키우는 Roblox 게임 프로젝트입니다.

**현재 단계: 오르골 한 건을 대상으로 한 초기 시제품.** Luau 규칙, Rojo 빌드, Studio 플레이 세션에서 스폰과 거래 요청을 자동 확인했습니다. 모바일 터치와 DataStore 재접속은 아직 검증하지 않았습니다.

## 게임 콘셉트

물건 접수 → 관찰·감정 → 근거를 들어 흥정 → 보관·야간 관찰 → 판매 또는 전시 → 가게 확장.

물건에 남은 각인과 수선 흔적으로 가치를 추정하고, 밤에 드러나는 이상 현상으로 취급법을 알아냅니다. 매입한 물건을 팔지, 더 조사할지, 가게에 남길지 선택합니다.

## 문서

- [상세 게임 기획서](docs/game-design.md)
- [개발 로드맵](docs/roadmap.md)

## 첫 시제품 목표

- 물건 하나를 회전하고 단서를 발견하기
- 발견한 근거로 매입 가격 협상하기
- 매입·판매 결과를 잔액과 재고에 반영하기
- 야간 이상 현상 하나 구현하기
- PC·모바일에서 전체 흐름 확인하기

## 시제품 실행

Roblox Studio와 [Rojo CLI](https://rojo.space/docs/v7/getting-started/installation/)를 준비합니다.

```sh
rojo build default.project.json -o midnight-curio-prototype.rbxlx
```

생성한 파일을 Roblox Studio에서 열고 테스트 모드를 실행합니다. Studio에서는 임시 세션으로 동작하며 테스트를 중지하면 진행이 초기화됩니다. 게시된 게임에서는 서버 DataStore를 사용하도록 작성했으나 실제 저장과 재접속 검증은 아직 하지 않았습니다.

Luau 규칙 테스트는 [Lune](https://lune-org.github.io/docs/getting-started/1-installation/)으로 실행합니다.

```sh
lune run tests/CurioRules.test.luau
```

macOS에서 Roblox Studio가 설치되어 있고 `rojo` 명령을 사용할 수 있다면, Studio 엔진에서 바닥·스폰과 첫 거래 규칙을 자동 확인할 수 있습니다.

```sh
sh scripts/test-studio.sh
```

실제 Studio 플레이 세션에서 스폰과 서버·클라이언트 거래를 검사하려면 다음 명령을 사용합니다.

```sh
sh scripts/test-studio-play.sh
```

플레이 자동 검사는 UI 생성과 원격 요청을 확인합니다. 실제 버튼 클릭, 모바일 터치 조작 및 화면의 시각적 검수는 별도로 필요합니다.

현재 구현은 오르골 회전 미리보기, 버튼으로 단서 확인과 공개·숨김, 플레이어의 가치 추정액 기록, 매입 흥정, 야간 확인, 판매·전시를 포함합니다. 추정액은 플레이어의 개인 기록으로 손님의 가격 판단에 직접 영향을 주지 않습니다. 3일 운영, 손님 재방문, 신뢰 변화, 감정 의뢰, 실제 오르골 부위 선택과 야간 조명 연출은 후속 범위입니다.

## 참고 작품

[No Umbrellas Allowed](https://store.steampowered.com/app/1301390/No_Umbrellas_Allowed/)의 감정·흥정·상점 운영 구조를 참고합니다. 본 프로젝트의 세계관, 캐릭터, 아이템과 표현은 독자적으로 설계합니다. 해당 작품과 제휴한 프로젝트가 아닙니다.

## 공개 범위

개발 과정과 기획·구현 판단을 포트폴리오로 기록하는 공개 저장소입니다. 문서에는 향후 게임의 단서와 시스템에 대한 스포일러가 포함될 수 있습니다.

별도 라이선스는 아직 부여하지 않았습니다. 공개 열람과 재사용 허가는 구분됩니다.
