# Midnight Curio Shop · 심야 골동품점

이상한 물건의 진짜 가치와 취급법을 밝혀내고, 흥정으로 나만의 골동품점을 키우는 Roblox 게임 프로젝트입니다.

**현재 단계: 어린이를 위한 첫 거래를 다듬는 초기 시제품.** 이전 버전은 Studio 플레이 세션에서 스폰과 거래 요청을 확인했습니다. 이전 가게와 UI 변경은 Rojo 빌드와 Studio 자동 플레이 검사를 통과했습니다. 새 손님 입장 연출의 실제 Studio 화면, 모바일 조작과 다중 사용자 동작, 게시된 게임의 DataStore 재접속은 검증해야 합니다.

## 게임 콘셉트

물건 접수 → 관찰·감정 → 근거를 들어 흥정 → 보관·야간 관찰 → 판매 또는 전시 → 가게 확장.

물건에 남은 각인과 수선 흔적으로 가치를 추정하고, 밤에 드러나는 이상 현상으로 취급법을 알아냅니다. 매입한 물건을 팔지, 더 조사할지, 가게에 남길지 선택합니다.

## 문서

- [상세 게임 기획서](docs/game-design.md)
- [개발 로드맵](docs/roadmap.md)

## 감정 화면 디자인과 PR 28 현황

오너가 승인한 [Figma 감정 화면](https://www.figma.com/design/VpxFswQloxxPwCqEByeUUe)은 감정 시작과 단서 선택의 기준입니다. 대상은 감정 시작 [677×338](https://www.figma.com/design/VpxFswQloxxPwCqEByeUUe?node-id=1-126)·[565×338](https://www.figma.com/design/VpxFswQloxxPwCqEByeUUe?node-id=1-276), 단서 선택 [677×338](https://www.figma.com/design/VpxFswQloxxPwCqEByeUUe?node-id=1-428)·[565×338](https://www.figma.com/design/VpxFswQloxxPwCqEByeUUe?node-id=1-583)입니다. 왼쪽 단서판, 오른쪽 도구 또는 세 보기, 상단의 짧은 말풍선과 잔액, 중앙 전경 물건과 그 뒤 손님이 시각적 기준입니다. Figma의 잔액과 보기는 예시이며 게임 상태나 정답이 아닙니다.

### 유지할 단서 기능

[PR 28](https://github.com/99dlthdbs/midnight-curio-shop/pull/28)은 [이슈 5](https://github.com/99dlthdbs/midnight-curio-shop/issues/5)의 발견·정답·오답 피드백을 다룹니다. 오답에는 다시 살펴보고 고르라는 문구를 보여 주고 재시도하며, 서버가 확인한 정답만 발견으로 표시합니다. 색이나 소리 외에 글과 형태로 상태를 구분하고, 확인된 표시와 자국은 감정 도구 화면에서 다시 볼 수 있습니다. 일반 결과는 5초 동안 표시하며 넘치는 내용은 읽을 수 있도록 유지합니다.

두 물건의 실제 3D 회전과 개인별 손님, 표시·자국 공개와 취소, 가격·거래·저장, 손님 사연 및 오류 복구는 유지 대상입니다. 드래그와 IJKL 회전, 44×44 이상의 입력 영역, 수동 스크롤과 포커스도 보존합니다. 그림의 손님이나 물건을 실제 동작 대신 고정 이미지로 사용하지 않습니다.

### 기존 PR 배치 변경

현재 PR에는 가로 감정 화면의 중앙 물건, 작은 말풍선, 측면 안내와 정보판, 아래쪽 보기 행이 구현돼 있습니다. 글이 긴 보기는 측정 후 세로 목록과 스크롤로 바꾸고, 정답 뒤 사용자 위치나 선택이 바뀌지 않은 경우에만 물건 보기와 선택을 복원합니다. 발견 후 가격·사연 정보판으로 가는 안내를 표시합니다. 이 배치는 기존 작업의 현황이며, Figma의 왼쪽 단서판과 오른쪽 세로 도구·보기 구조를 구현한 것은 아닙니다.

### 구현과 검증 상태

승인된 네 Figma 노드의 디자인 문맥과 화면은 확인했습니다. 정적 가게 자산의 일부 내보내기는 Figma MCP 호출 한도로 막혔고, 저장소에서는 대응하는 Roblox 이미지 자산 ID나 비게시 적용 경로를 확인하지 못했습니다. 게임에 연결되지 않는 배치 계산과 치수 대역만 준비했으며 자산을 임의로 생략·대체하거나 게시하지 않은 상태로 실제 구조 재구현은 보류하고 있습니다. 확인할 코드와 비교 조건은 [감정 화면 구도 검증 준비](docs/pr28-visual-review.md)에 기록합니다.

고정 `87d93e4`의 별도 Studio QA에서는 이전의 정답 후 자동 스크롤 문제와 다음 손님 인사말의 얼굴 가림이 재현되지 않았고, 두 물건의 단서 오답·정답과 565·677 일부 화면, 수동 스크롤을 확인했습니다. 이후 변경과 승인된 Figma의 동등한 화면 상태 비교, 실제 네트워크·물리 기기 입력 및 아동 이해도는 검증이 남아 있습니다. 게임패드는 오너가 이번 완료 조건에서 제외했으며 미검증입니다.

## 첫 시제품 목표

- 물건 하나를 회전하고 단서를 발견하기
- 발견한 근거로 매입 가격 협상하기
- 매입·판매 결과를 잔액과 재고에 반영하기
- 야간 이상 현상 하나 구현하기
- PC·모바일에서 전체 흐름 확인하기

## 시제품 실행

Roblox Studio와 [Rojo CLI](https://rojo.space/docs/v7/getting-started/installation/) 7.7.1을 준비합니다. 이전 버전 7.4.4는 이 프로젝트의 LightingStyle과 PrioritizeLightingQuality를 인식하지 못합니다. Rojo 7.7.1 syncback은 세 Lighting 속성을 생략할 수 있습니다 ([rbx-dom 이슈](https://github.com/rojo-rbx/rbx-dom/issues/637)). 이 검사는 syncback 자체를 막지는 않습니다. syncback 후 `python3 scripts/check-lighting-project.py`를 실행하고 실패하면 `default.project.json`의 `tree.Lighting.$properties`에 다음 세 항목을 직접 복원하세요. 기존 Ambient, OutdoorAmbient, Brightness, ClockTime 및 다른 syncback 변경은 그대로 유지하고 JSON 쉼표를 맞춥니다.

```json
"Technology": "Voxel",
"LightingStyle": "Soft",
"PrioritizeLightingQuality": false
```

검사를 다시 실행해 통과하면 아래 스크립트로 빌드하세요. 이 스크립트와 CI는 원본 속성과 산출물 XML을 검사하고 실패 시 기존 출력 파일을 대체하지 않습니다. 직접 `rojo build`를 실행하면 이 보호를 건너뜁니다. 실제 Studio 팝업 재발이나 시각 효과는 별도 Studio 확인 전까지 검증되지 않았습니다.

```sh
sh scripts/build-place.sh midnight-curio-prototype.rbxlx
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

서버가 거래 대기를 확인하면 각 플레이어의 화면에서 손님이 출입구 바깥에서 카운터로 들어옵니다. 대기 중 다시 접속하면 연출을 다시 볼 수 있고, 다음 거래가 확정되면 새 손님이 들어옵니다. 기다리지 않으려면 화면 상단의 바로 도착 버튼을 누르세요. 연출이 끝나거나 건너뛴 뒤 손님에게 가까이 가서 프롬프트나 물건 살펴보기 버튼을 누르면, 서버가 손님과 캐릭터의 거리를 확인한 뒤 감정을 시작합니다. 연출 상태는 저장하지 않으며, 이미 진행 중인 거래는 입장 연출 없이 기존 단계에서 이어집니다.

물건을 드래그해 돌리고 두 도구로 물건의 표시와 자국을 살펴본 다음, 보기에서 맞는 답을 골라 단서를 찾습니다. 찾은 사실을 손님에게 알려줄지 고를 수 있습니다. 가격은 10코인 단위로 조절합니다. 첫 거래는 오르골이며 이후 손님은 오래된 회중시계와 오르골을 번갈아 가져옵니다. 시계의 별 표시를 처음 찾으면 손님이 반응합니다. 반응은 가격이나 보상에 영향을 주지 않습니다. 물건 부위를 직접 눌러 찾는 감정은 아직 구현하지 않았습니다.

새 손님 입장 연출은 로컬 대역으로 검사했으며 실제 Studio 화면과 조작, 다중 사용자 환경에서는 아직 검증하지 않았습니다.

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

## 기존 저장 호환

물건 식별자가 없는 진행 거래는 기존 오르골로 이어집니다. 기존 저장에 전시 수가 없으면 다음 거래나 새 전시 후에도 확인 불가로 남기며 과거 또는 새 총수를 추정하지 않습니다 ([#18](https://github.com/99dlthdbs/midnight-curio-shop/issues/18)). 이미 숫자로 정규화된 기록은 누락 이력과 정상 기록을 구분하거나 복구할 수 없습니다.

새 서버가 성공적으로 저장한 레코드는 이전 서버의 단계 검증을 통과하지 못하도록 표시합니다. 이전에 실행된 서버가 먼저 읽었더라도 저장 시 레코드가 변경되었으면 충돌로 중단합니다. 이 보호는 아직 새 형식으로 기록되지 않은 레코드나 검증 방식이 다른 과거 서버에는 보장되지 않으며, 구버전으로 롤백하면 새 형식 레코드의 이용이 막힙니다. 혼합 버전과 롤백은 출시 차단 조건이며 확인 범위와 격리 리허설은 [운영 검증 계획](docs/mixed-version-release.md)에 정리했습니다. 실제 게시 환경 저장이나 혼합 서버는 검증하지 않았습니다.
