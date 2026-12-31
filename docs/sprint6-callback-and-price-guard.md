# 콜백 수정과 가격 후보 보호 사본

PR98 고정 head `bb1c4af69beb08b0212cd3afb228f331225ef45a` 독립 Studio QA는 활성 587행과 복구 580행의 `remote.OnServerInvoke` 읽기에서 엔진 오류를 보고했다. 기존 콜백은 실행됐지만 가격 투영 래퍼가 등록되지 않아 `prices`가 없었고, 종이 등 화면에서 가격 확인 불가와 매입 비활성이 표시됐다. QA 사본의 보고된 SHA-256은 `23c7cf1cb616a0903f6461bd5ce9ec2c642451a24cef5348bb3beb9b6f9814a6`이며, QA는 실제 350·400 화면 성공을 확인하지 못했다.

Roblox 공식 [Luau 함수 문서](https://create.roblox.com/docs/luau/functions)는 엔진 콜백을 쓰기 전용 멤버로 설명한다. 공식 [원격 이벤트와 콜백 문서](https://create.roblox.com/docs/scripting/events/remote)는 `OnServerInvoke`에 함수를 할당하고 마지막 콜백만 실행된다고 설명한다. 별도 후보의 생성기는 거래 핸들러를 로컬 함수로 보관하고, 이 함수를 호출해 확인된 가격을 덧붙이는 콜백을 단 한 번 할당한다. 엔진 속성에서 콜백을 읽지 않는다.

`tests/CurioSprint6VersionedProduct.test.luau`는 콜백 읽기가 예외이고 쓰기만 허용되는 대역으로 실제 활성·복구 서버를 실행한다. 종전 읽기 방식이 실패함을 확인하고 각 서버의 단일 할당, 350 보관품·400 신규 거래 가격, 금액·토큰 변조, 기존 두 물건, 경합·실패·응답 유실과 교차 재접속을 검사한다. 이는 Roblox 엔진이 아닌 대역이다.

## 독립 재검증용 사본

`scripts/build-sprint6-versioned-guard.py`는 지정한 활성 또는 복구 후보를 새 파일로 빌드한다. 실제 버전형 서버를 합성 레지스트리와 프로세스 메모리로 변환하며, 원본 가격 세션·규칙 팩토리·가격 표시 모듈·두 클라이언트와 그 의존 모듈을 포함한다. 모든 실행 스크립트에는 Studio 외 실행 차단이 있고 직렬화된 모든 스크립트에서 저장 API 접근을 검사한다. 사본 배너는 합성 금액과 임시 메모리 사용을 표시한다. **350과 400은 합성 시험값이며 운영 정책·가격 승인이 아니다.** 350 사본의 일반·수집가 판매액은 350·500, 400 사본은 표시 차이를 확인하기 위한 합성 420·600이다.

```sh
python3 scripts/build-sprint6-versioned-guard.py /tmp/price-active-350.rbxlx --base 350
python3 scripts/build-sprint6-versioned-guard.py /tmp/price-recovery-400.rbxlx --server recovery --base 400
python3 scripts/test-sprint6-versioned-guard.py /tmp/price-active-350.rbxlx --base 350
python3 scripts/test-sprint6-versioned-guard.py /tmp/price-recovery-400.rbxlx --server recovery --base 400
```

검사기는 직렬화된 서버가 현재 후보의 명시적 격리 변환과 일치하는지, 가격 클라이언트·모듈이 원본과 일치하는지와 Studio 가드 및 저장 API 제거를 확인한다. 직렬화된 서버를 쓰기 전용 콜백 대역에서 실행해 가격 투영·거래·두 사용자 분리·같은 서버 프로세스 내 재접속을 확인한다. 각 사본의 메모리는 서버 프로세스에만 존재하고 기준액은 시작 시 고정되므로 한 사본 안에서 정책을 350에서 400으로 전환하거나 활성 사본과 복구 사본 간 저장을 공유하지 않는다. 따라서 이 사본들은 교차 버전 보존과 게시 저장을 증명하지 않는다.

기본 제품 프로젝트, 미승인 정책 및 실제 저장소 출처의 기본 거부는 변경하지 않았다. 보호 사본의 합성 승인·메모리·초기 종이 등 상태는 테스트 전용이며 구서버 배제, 실제 정책 승인, 실제 게시 저장과 백업 복원, 두 실제 사용자 및 실제 엔진 재검증은 여전히 남아 있다.
