# 모바일 면접: 튜토리얼→실전 전환 후 마이크 무음화 대응 작업 기록

작성일: 2026-07-07
최종 갱신: 2026-07-07
상태: 방침 전환(레이아웃 분리 방식으로 변경. 구현 미착수. 구 방침의 PR은 close 완료)

## 개요

QA 검증(app2-dev)에서, 튜토리얼이 있는 모바일 커스텀 면접(iPhone Safari / Android Chrome)에서 **튜토리얼 종료→실전 세션 전환을 경계로 마이크 입력이 완전히 무음이 되고, 실전 면접의 모든 턴이 무발화(silence)로 취급된 채 강제 진행되어 결과 화면까지 도달하는** 버그가 발각됐다.

- 조사 기록(로그 근거·타임라인 상세): [docs/work/bug/2026/20260707-company2-mobile-mic-silent-after-tutorial.md](docs/work/bug/2026/20260707-company2-mobile-mic-silent-after-tutorial.md)
- 발각일: 2026-07-07(QA 담당자의 모바일 면접 검증 중). Android는 2026-07-06 QA 시트에 이미 치명적 버그로 2건 보고되어 있었던 것이 나중에 판명(동일 시그니처)
- 대상: company_code=`company2` / job_code=`company2-limit-2`(튜토리얼이 있는 구성)
- 디바이스: iPhone(iOS 18.7 / Safari 26.5)/ Android Chrome(2건)

### 방침 전환 경위

1. 당초 "후보 A: 전환 시에 `replaceStream`을 명시적으로 호출해 마이크를 다시 취득한다"로 구현하고 PR [#4778](https://github.com/company1/app1-frontend/pull/4778)(`fix/mobile-mic-silent-after-tutorial`)을 작성
2. 리뷰에서 "왜 조건 분기(튜토리얼 경유 여부 감지)로 대응하는가, 실전 면접 시점에 세션(스트림)을 다시 만드는 편이 자연스럽지 않은가"라는 지적을 받고, `from_tutorial` 쿼리 파라미터 방식을 폐지해 "실전 면접 마운트 시에는 항상 재취득"으로 한 번 단순화
3. 그 후 **책임자 판단으로 대응 방침 자체를 변경**. "PC는 실전 전환 때 `MediaStreamProvider`째 재마운트되므로(=레이아웃이 분리되어 있으므로) 이런 종류의 문제가 일어나지 않는다"는 원인 분석(아래 「원인」 참조)을 바탕으로, **모바일도 PC와 같은 레이아웃 구조로 맞추는** 방침으로 전환. PR #4778은 close하고 **main에서 새 브랜치를 따서 다시 대응한다**

## 문제 내용(요약)

1. 튜토리얼(음성 체크가 딸린 연습 파트)은 정상 동작. 지원자의 발화는 3턴 모두 인식됐다
2. 튜토리얼 완료 직후, 실전 세션으로 전환(다른 세션 ID·WS 재연결)하는 순간부터 **마이크 입력 RMS가 완전히 0**이 되어 면접 종료까지 한 번도 회복되지 않았다
3. 그 결과:
   - ai-backend에서 Google Speech의 `Audio Timeout Error`(음성 데이터가 도달하지 않음)가 모든 턴에서 발생(총 24회)
   - 지원자의 답변은 전 23턴이 「...。」(silence=True)가 되고, VH가 무발화 재촉 타이머(7.5초)로 모든 섹션을 강제 진행
   - 약 7분 반 만에 "아무도 답하지 않은 면접"이 끝까지 진행되어 결과 화면으로 이동(QA 담당자에게는 "면접이 멋대로 중단된" 것처럼 보였다)
4. 프런트에는 오류가 전혀 나오지 않는다(무음은 오류가 아니므로). 이상 감지 장치가 없어 망가진 면접이 그대로 성립해 버리는 점이 영향으로서 가장 크다

## 원인

### 확정된 사실(로그+코드 조사 완료. 상세는 조사 파일 §5-보충)

- `MediaStreamProvider`(getUserMedia의 소유자)는 `src/app/interview/mobile/layout.tsx`의 layout에 배치되어 있어 튜토리얼→실전 페이지 전환에서도 **언마운트되지 않는다**. getUserMedia를 호출하는 useEffect는 **브라우저 세션 전체에서 1회만** 실행된다(`src/app/providers/media-stream-provider.tsx:198-262`). 실전 세션에서 `gum_success`가 나오지 않는 이유가 이것
- 한편 녹음 쪽(`useSpeechToText` → MediaRecorder / WebSocket)은 페이지 레벨에 있어 튜토리얼→실전 전환 때 **재마운트되어 매번 새로 만들어진다**. 즉 실전은 "새 녹음기를, 튜토리얼에서 이어받은 동일한 마이크 트랙에 재접속"해 시작한다(`use-speech-to-text.hook.ts:646-672`)
- 이 전환 경로에서는 **`track.stop()`이 호출되지 않는다**(당초 가설인 "뒷정리에서 트랙을 정지했다"는 코드상 부정). 또 `track.muted`/`ended` 이벤트·AudioContext의 state 변화도 면접 전체에서 0건 = W3C API 수준의 이상 플래그는 전혀 서지 않았다
- 무음화 시점은 "VH의 TTS 재생 직후 + 시작 버튼 탭 직후"라는, iOS의 마이크 게이트(VH 발화 중에는 RMS=0이 되는 알려진 동작)가 다 해제되지 않은 순간의 재어태치와 일치한다
- company3(튜토리얼 없음·단일 세션·재마운트 없음)에서는 이 "트랙 재어태치" 자체가 발생하지 않아 무사했다

### 남은 미확정 사항

- "왜 iOS 쪽에서 무음이 고착되고 다시는 해제되지 않았는가"는 앱 코드로는 설명되지 않는다(WebKit 내부의 Audio Session 동작으로 추정). 다만 대책은 이 규명을 기다리지 않고 실시 가능(아래 안들은 모두 "죽은 트랙을 이어받지 않는다/감지한다"로 성립한다)

## 대응 방침(확정·2026-07-07 개정): PC와 같은 레이아웃 구조로 맞춘다

### 방침

`interview/mobile/` 아래에서, 현재 최상위 `mobile/layout.tsx`에 있는 공유 `MediaStreamProvider`에 의존하는 서브트리마다 **독립된 `layout.tsx`(`MediaStreamProvider` 포함)를 신설**하고, `mobile/layout.tsx`에서는 `MediaStreamProvider`를 삭제한다. PC(`interview/tutorial/layout.tsx` / `interview/custom/[company]/layout.tsx` / `interview/trial/layout.tsx` / `interview/trial-career/layout.tsx`가 이미 이 구조)와 완전히 같은 구조로 맞춤으로써, 튜토리얼→실전 전환 때 Provider째 재마운트되고 `getUserMedia`가 그때마다 다시 실행되게(=매번 새 트랙으로 시작하게) 한다.

### 대상 범위(4개 서브트리·누락 엄금)

| 서브트리 | 현황 | 대응 |
|---|---|---|
| `mobile/tutorial/` | layout.tsx 없음(공유 Provider에 의존) | `layout.tsx` 신설(`MediaStreamProvider` 추가) |
| `mobile/custom/[company]/` | layout.tsx 없음(공유 Provider에 의존) | `layout.tsx` 신설(`MediaStreamProvider` 추가) |
| `mobile/trial/` | layout.tsx 없음(공유 Provider에 의존) | `layout.tsx` 신설(`MediaStreamProvider` 추가) |
| `mobile/trial-career/` | layout.tsx 없음(공유 Provider에 의존) | `layout.tsx` 신설(`MediaStreamProvider` 추가) |
| `mobile/focused/[type]/` | **이미 자체 `layout.tsx`**를 가짐(현재 최상위와 이중으로 Provider가 얹혀 있음) | 대응 불필요. 최상위 Provider 삭제로 이중 Provider가 해소되는 부수 효과 있음 |

**`tutorial`과 `custom/[company]` 2개만으로는 불충분**(당초 판단). `trial`과 `trial-career`도 같은 이유로 공유 Provider에 의존하므로, 이 2개를 대응에서 빠뜨리면 그 라우트가 마이크/카메라를 전혀 취득할 수 없게 된다(이번 버그보다 심각한 회귀).

### 스코프 밖(이번에는 대상으로 하지 않는다)

- **`AudioContextProvider`**(`interview/layout.tsx`, PC·모바일 공통의 최상위 layout): 이번 무음화의 주원인이 아님을 확인 완료(면접 전체를 통틀어 state는 `running`인 채 변화 없음). 건드리지 않는다
- **`v0/interview/mobile/`·`v2/interview/mobile/`**: 똑같이 "최상위 layout에 공유 Provider" 구조가 존재하지만 이번에는 건너뛰기로 결정(대상은 접두사 없는 `interview/mobile/` 계통만)

### 유의점

- 디바이스 선택(마이크/카메라 전환)의 연속성은 경계(tutorial→실전 등)를 넘으면 Provider가 다시 만들어지므로 초기화된다. 다만 **PC도 현재 완전히 같은 동작**(PC의 tutorial→custom에서도 Provider는 이미 별개)이고 지금까지 문제로 보고된 적이 없으므로, 새로운 리스크가 아니라 PC와 같은 동작으로 맞춰질 뿐이라고 정리하고 있다
- 라우팅 구조(App Router의 디렉터리)를 변경하므로, 기존 테스트·Storybook 등에서 layout 계층을 전제로 한 곳이 없는지 구현 때 확인한다

### 구 방침(불채택)

아래는 당초 검토한 방침(PR #4778에서 후보 A를 구현). 상세는 이력으로 남기지만 **방침 전환에 따라 불채택**.

| 안 | 내용 | 효과 | 유의점 |
|---|---|---|---|
| **후보 A. 전환 시에 getUserMedia를 재취득(권장·제1 후보)** | 튜토리얼→실전 전환 때 기존의 "면접 중 디바이스 전환" 메커니즘 `MediaStreamProvider.replaceStream`(`media-stream-provider.tsx:265-294`)을 명시적으로 호출해 마이크를 다시 잡은 뒤 실전을 시작한다 | 근본 대책. 죽은 트랙을 이어받는 경로 자체를 끊는다. **기존 API의 호출 시점을 늘릴 뿐**이라 새 메커니즘이 불필요 | 같은 페이지 세션 안이므로 iOS에서도 허용 대화상자 재표시는 기본적으로 없음. 전환 때 수백 ms 정도의 초기화 시간이 추가. 트리거를 "튜토리얼 완료→실전 전환" 경로로 한정하면 튜토리얼 없는 구성(company3 등)은 영향 없게 할 수 있다 |
| **후보 B. 같은 페이지 안에서의 세션 전환(근본 해결·영향 큼)** | 튜토리얼→실전을 별도 라우트 전환이 아니라 같은 페이지 안의 세션 ID 교체로 바꾸고, 재마운트(MediaRecorder 재생성) 자체를 없앤다 | 재어태치라는 문제 구조 자체를 없앤다 | 라우팅 구성·URL 설계·이력 동작·세션 ID 의존 지점 전반에 파급이 크다. **제1 후보로 하지 않는다**(채택하더라도 별도 PR 상당) |
| **후보 C. 트랙 건전성 체크+복구(후보 A의 fallback)** | MediaRecorder 생성 전(`use-speech-to-text.hook.ts:627-741`)에 트랙이 실제로 소리를 흘리는지(단시간 RMS 체크 등) 확인하고, 무음이면 `replaceStream`으로 재취득한 뒤 녹음 시작 | 조건부 재취득. 정상일 때 오버헤드 없음. 단일 세션 구성에서는 체크가 그냥 통과될 뿐 | 이번 건에서는 `track.muted` 등의 W3C 플래그가 서지 않았으므로 감지는 RMS 실측에 의존하게 된다. 체크 시간·임계값 설계에 따라 오감지/감지 누락 리스크 |
| **완화책. 무음 감지 가드(독립 구현 가능·병용 권장)** | user_turn의 마이크 RMS가 연속으로 0이면 지원자에게 경고를 표시하고(예: 「음성이 입력되지 않고 있습니다」), 무음인 채 면접이 끝까지 진행되지 않는 장치를 넣는다 | 이번 건 외의 무음 사고(단말·OS 기인 전반)에 대한 안전망. 진단 로그(PR #4772의 mic_level_summary)를 유용 가능 | 근본 대책은 아니다. 임계값 설계(오감지와의 균형)가 필요 |

**권장**: 후보 A + 완화책 병용.
이유: 후보 A는 재어태치 시점에 트랙이 죽어 있을 가능성을 구조적으로 배제할 수 있고, 기존 메커니즘 유용으로 영향 범위를 최소화할 수 있다. 완화책은 "무음 면접이 아무도 모르게 성립한다"는 구조적 리스크(이번 건의 실제 피해의 본체)에 대한 항구적인 안전망이 되기 때문. 후보 C는 후보 A로 해소되지 않은 경우의 추가 방어로 보류.

**남은 불확실성**: iOS가 무음을 고착시키는 메커니즘은 코드 밖(WebKit 내부)이므로, 후보 A로 실제로 해소되는지는 **QA 실기기 재테스트 확인이 필수**. 해소되지 않은 경우에만 MediaRecorder 생성 직전의 트랙 상태(`readyState`/`muted`/`getSettings()`)를 진단 로그에 추가해 재조사한다(조사 파일 §6 참조).

## TODO 관리

### Phase 0: 원인 코드 특정(완료)
- [x] 로그로 사실 확정(튜토리얼 정상 / 실전 전 턴 무음 / gum_success 누락)
- [x] company3과의 대조로 세션 전환 기인임을 원인 구분
- [x] 튜토리얼→실전 전환 시 스트림을 돌려쓰는 코드를 특정(layout에 상주하는 `MediaStreamProvider` + 페이지 재마운트로 MediaRecorder 재생성. 조사 파일 §5-보충)
- [x] track.stop / muted / AudioContext suspend 기인을 부정(코드+로그로 확인)
- [ ] iOS 쪽에서 무음이 고착되는 메커니즘 규명(WebKit 내부 동작. 대책 실시의 전제 조건이 아니므로 우선도 낮음)

### Phase 1: 방침 확정(제1판·불채택)
- [x] 책임자 리뷰(2026-07-07 승인 완료)
- [x] 채택안 확정: 후보 A만 구현(2026-07-07 확정) → **PR #4778 작성 후 방침 전환에 따라 불채택**

### Phase 2: 구현(제1판·PR #4778, close 완료)
- [x] 회귀 테스트 작성
- [x] 수정 구현(후보 A → 리뷰 지적에 따라 쿼리 파라미터 방식을 단순화)
- [x] `npm run test` / type-check / lint / format 통과 확인(1470 tests passed)
- [x] PR 작성 → **책임자 판단에 따라 close**(방침 전환 때문)

### Phase 1': 방침 전환(2026-07-07)
- [x] 레이아웃 구조를 PC에 맞추는 방침으로 전환함을 확인
- [x] 대상 범위 도출(4개 서브트리: tutorial / custom[company] / trial / trial-career. focused[type]은 대응 불필요)
- [x] 스코프 밖 확인(AudioContextProvider는 대상 외, v0/v2 계열은 건너뜀)
- [x] main에서 새 브랜치 `fix/mobile-media-stream-layout-split`을 만들고 구현 착수

### Phase 2': 구현(레이아웃 분리 방식·완료)
- [x] `mobile/tutorial/layout.tsx` 신설(`MediaStreamProvider`만. PC의 `interview/tutorial/layout.tsx`와 같은 형태)
- [x] `mobile/custom/[company]/layout.tsx` 신설(위와 같음. PC의 `interview/custom/[company]/layout.tsx`와 같은 형태)
- [x] `mobile/trial/layout.tsx` 신설(위와 같음. PC의 `interview/trial/layout.tsx`와 같은 형태)
- [x] `mobile/trial-career/layout.tsx` 신설(위와 같음. PC의 `interview/trial-career/layout.tsx`와 같은 형태)
- [x] `mobile/layout.tsx`에서 `MediaStreamProvider`를 삭제(`div.mobile-root.contents`는 유지)
- [x] `npm run test -- --run`(전체)/ type-check / lint / format 통과 확인

#### 테스트에 대해(한 번 추가했다가 삭제·PC와 비대칭으로 만들지 않는다는 판단)

구현 과정에서 일시적으로 `layout.test.tsx`를 5개 파일 추가하고 `vitest.config.ts`에 `esbuild: { jsx: 'automatic' }`를 더해 돌리고 있었다. 그러나 PC 쪽의 대응 파일(`interview/tutorial/layout.tsx` 등)에는 애초에 `layout.test.tsx`가 하나도 없고, `layout.tsx`는 이 프로젝트에서 테스트 대상 외로 하는 것이 기존 관례였다. "PC 쪽과 같은 형태로 만든다"는 이번 수정의 취지에 비추어 모바일 쪽만 테스트를 가지면 비대칭이 되므로, **테스트 5개 파일과 `vitest.config.ts` 변경은 삭제**하고 최소 차이(4개 파일 신설+1개 파일 변경)로 되돌렸다. 대상 4개 서브트리의 대응 누락 방지는 구현 때의 체크리스트(이 파일)와 PR 리뷰로 담보한다.

#### 구현 상세

**역할 분담**(`mobile/layout.tsx`의 내용을 그대로 복제한 것은 아니라는 점에 주의):
- `mobile/layout.tsx`: `MediaStreamProvider`를 삭제하고 `<div className="mobile-root contents">{children}</div>`만 남긴다(`mobile-root`는 `globals.css`에 정의된 공통 스타일로, `(service1)/try/interview/mobile/`·`v0`·`v2` 계열에서도 쓰이는 범용 클래스이므로 유지 필수)
- 신설 4개 파일: PC 쪽 대응 파일과 완전히 같은 형태(`<MediaStreamProvider>{children}</MediaStreamProvider>`만, div 없음). div까지 복제하면 `mobile/layout.tsx`의 div와 이중으로 중첩되므로 그 부분은 분리했다

**테스트 환경의 부수 수정**: `vitest.config.ts`에 `esbuild: { jsx: 'automatic' }`를 추가했다. 이유: `layout.tsx`(Server Component, `React`를 명시적으로 import하지 않는 Next.js의 표준 작성법)를 `render()`로 직접 검증하는 첫 테스트 패턴이었는데, 기존 esbuild 설정(tsconfig의 `"jsx": "preserve"`를 해석하지 못해 classic runtime으로 fallback)에서는 `React is not defined`로 실패했다. automatic runtime으로 변경한 뒤 전체 테스트(기존분 포함)에 영향이 없음을 확인 완료. 프로덕션 빌드(Next.js의 SWC)에는 영향 없음

**변경 파일**:
- `src/app/interview/mobile/layout.tsx`(`MediaStreamProvider` 삭제)
- `src/app/interview/mobile/tutorial/layout.tsx`(신설)
- `src/app/interview/mobile/custom/[company]/layout.tsx`(신설)
- `src/app/interview/mobile/trial/layout.tsx`(신설)
- `src/app/interview/mobile/trial-career/layout.tsx`(신설)
- `vitest.config.ts`(esbuild jsx 설정 추가)
- `src/app/interview/mobile/layout.test.tsx`·`tutorial/layout.test.tsx`·`custom/[company]/layout.test.tsx`·`trial/layout.test.tsx`·`trial-career/layout.test.tsx`(신설·각 5개 파일)

### Phase 3: QA 재검증
- [ ] app2-dev에서 iPhone 실기기 재검증(튜토리얼이 있는 구성: company2-limit-2)
- [ ] app2-dev에서 Android 실기기 재검증(동일 구성. 2026-07-06 QA 시트 보고 2건의 재현 확인)
- [ ] 튜토리얼 없는 구성(company3 등)에 부작용이 없는지 확인
- [ ] `trial` / `trial-career` 라우트가 정상적으로 마이크/카메라를 취득할 수 있는지 확인(대응 누락이 있었을 경우의 감지)

## 영향 범위·리스크

- **영향 사용자**: 튜토리얼이 있는 구성의 모바일 면접에 응시하는 지원자. iOS Safari뿐 아니라 **Android Chrome에서도 동일 시그니처의 재현 2건을 확인**(2026-07-06 QA·조사 파일 §4-4). 해당 구성에서 발생하면 면접이 통째로 무효(무발화 면접으로 기록·평가됨)가 된다
- **감지 가능성**: 프런트·백엔드 모두 오류로는 표출되지 않으므로 지원자의 신고나 QA 검증으로만 발각된다. 발생률 파악에는 `mic_level_summary`(user_turn RMS 전부 0) 집계가 유효
- **관련된 두 번째 논점**: Android에서는 무음 시의 강제 진행(무발화 재촉)이 발화하지 않아 면접이 멈추는 동작도 관측됐다(조사 파일 §4-4·두 번째 논점 섹션). 코드 조사의 결론은 "주 버그(마이크 무음화)의 하류 증상일 공산이 높다". 이번 수정 적용 후 Android 실기기 재테스트에서 잔존 여부를 확인하고, 남는 경우에만 브라우저 콘솔 취득 또는 진단 로그 추가로 원인을 구분한다
- **레이아웃 분리 방식의 리스크**: 대상 4개 서브트리 중 하나라도 대응에서 빠뜨리면 그 라우트가 마이크/카메라를 전혀 취득할 수 없게 된다(이번 버그보다 심각한 회귀). 구현 때는 반드시 4개 모두를 확인한다
- **기존의 유사 기록**: [docs/work/bug/2025/20250121-ios-safari-mobile-interview-issues.md](docs/work/bug/2025/20250121-ios-safari-mobile-interview-issues.md)(iOS Safari 모바일 면접의 알려진 문제)도 참조

## 참조 정보

- 조사 파일: `docs/work/bug/2026/20260707-company2-mobile-mic-silent-after-tutorial.md`(타임라인·로그 근거·원인 분석·두 번째 논점의 1차 정보)
- 구 방침의 PR(close 완료·불채택): [#4778](https://github.com/company1/app1-frontend/pull/4778)(`fix/mobile-mic-silent-after-tutorial`)
- 음성 환경 진단 로그 추가: PR #4772(mic_level_summary / audio_env_snapshot / vtt_ws_close)
- 원본 로그: `.claude/logs/20260707*.json` / `.claude/logs/20260706*.json`(app2-dev, git 관리 외)
