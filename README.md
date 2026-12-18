# Midnight Curio Shop · 심야 골동품점

이상한 물건의 진짜 가치와 취급법을 밝혀내고, 흥정으로 나만의 골동품점을 키우는 Roblox 게임 프로젝트입니다.

**현재 단계: 어린이를 위한 첫 거래를 다듬는 초기 시제품.** 이전 버전은 Studio 플레이 세션에서 스폰과 거래 요청을 확인했습니다. 가게와 UI를 바꾼 버전은 Rojo 빌드와 Studio 자동 플레이 검사를 통과했습니다. 모바일 화면과 DataStore 재접속은 다시 검증해야 합니다.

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

새 손님이 기다리면 손님에게 가까이 가서 프롬프트나 화면 상단의 물건 살펴보기 버튼을 누르세요. 서버가 손님과 캐릭터의 거리를 확인한 뒤 감정을 시작합니다. 이미 진행 중인 거래는 다시 접속해도 기존 단계에서 이어집니다. 물건을 드래그해 돌리고 두 도구로 물건의 표시와 자국을 살펴본 다음, 보기에서 맞는 답을 골라 단서를 찾습니다. 찾은 사실을 손님에게 알려줄지 고를 수 있습니다. 가격은 10코인 단위로 조절합니다. 손님의 이동 연출과 물건 부위를 직접 눌러 찾는 감정은 아직 구현하지 않았습니다.

## Studio와 파일 동기화

코드와 `default.project.json`은 Git으로 관리합니다. Studio를 연 채 파일의 수정을 반영하려면 Rojo CLI와 같은 주요 버전의 Studio 플러그인을 설치하고, 저장소에서 다음 명령을 실행한 뒤 Studio의 Rojo 플러그인으로 연결합니다.

```sh
rojo serve default.project.json
```

연결 중 파일을 수정하면 Rojo가 프로젝트에 정의된 항목을 Studio로 동기화합니다. 이 프로젝트의 Workspace, 스크립트와 데이터 모델은 프로젝트 파일과 소스가 기준이므로, Studio에서 직접 변경한 내용을 보존하려면 해당 변경을 소스에도 반영해야 합니다. Studio에서 생성한 전체 place 파일은 실행용 빌드입니다. Rojo와 플러그인 설치는 [공식 설치 안내](https://rojo.space/docs/v7/getting-started/installation/)를 참고하세요.

## 참고 작품

[No Umbrellas Allowed](https://store.steampowered.com/app/1301390/No_Umbrellas_Allowed/)의 감정·흥정·상점 운영 구조를 참고합니다. 본 프로젝트의 세계관, 캐릭터, 아이템과 표현은 독자적으로 설계합니다. 해당 작품과 제휴한 프로젝트가 아닙니다.

## 공개 범위

개발 과정과 기획·구현 판단을 포트폴리오로 기록하는 공개 저장소입니다. 문서에는 향후 게임의 단서와 시스템에 대한 스포일러가 포함될 수 있습니다.

별도 라이선스는 아직 부여하지 않았습니다. 공개 열람과 재사용 허가는 구분됩니다.
