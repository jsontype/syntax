# 지원자 화면·수동 확인 46개 항목의 자동화 가능성 전수 조사

작성일: 2026-08-25
최종 갱신: 2026-08-25
상태: 조사 완료(테스트 추가 착수는 E2E 실행 기반 D-1 확립 후 — `20260825-e2e-ondemand-runner-design.md` 참조)

> **이 문서의 위치**: QA 항목서(`app1/services/web/docs/qa/20260806-agenda-recruitment-flow/테스트항목서.csv`)의 지원자 쪽 69개 항목 중 비고가 "수동 확인"인 46개 항목을 기존 e2e 자산(page object / flow / 시드)과 1건씩 대조해 자동화 가능성을 판정한 조사 기록. 모든 판정에는 코드상의 근거(file:line)를 붙인다.
> **주의**: 실행 기반이 없는 채로 테스트를 늘려도 skip만 늘어날 뿐이므로, A/B의 추가 구현은 온디맨드 실행 기반의 **D-1 확립 후**에 착수한다.

## 판정 기준

| 분류 | 의미 |
|---|---|
| **A** | 기존 page object·프리셋에 test를 추가하는 것만으로 자동화 가능("A 완료" = 실질적으로 커버되어 있어 비고 갱신만) |
| **B** | page object / flow의 소규모 확장이 필요하지만 가능 |
| **C** | 외부 전제(모집 시드·관리 쪽 조작·실행 순서 등)가 필요 |
| **D** | 구조적으로 불가(스텁·환경 제약과 충돌) — 수동 유지 |

## 집계

| 분류 | 건수 | 내역 |
|---|---|---|
| A(test 추가만) | 19 | 157, 161, 163, 164, 165, 166, 173, 174, 175, 178, 181, 183, 184, 186, 189, 203, 213, 220, 222 |
| A 완료(비고 갱신만) | 8 | 167, 170, 171, 180, 185, 190, 204, 219 |
| B(소규모 확장) | 6 | 160, 191, 194, 195, 196, 216 |
| C(외부 전제) | 12 | 158, 168, 169, 176, 177, 193, 197, 201, 202, 209, 223, 224 |
| D(불가·수동 유지) | 1 | 221 |
| **계** | **46** | |

**C 12건 중 7건은 모집 시드 2개로 일괄 해소할 수 있다**:
- **시드 X**(폼 확장: 상한 미설정 주관식 + 단락 + 선택 응답 "기타" 문항을 가진 모집) → 176, 177, 193, 201, 202의 5건
- **시드 Y**(채팅 스텝: 질문만 + 서식 있는 질문문 + NG 메시지 미설정 탈락 선택지를 가진 모집) → 168, 169의 2건(+ 167/170/171을 일반 채팅 스텝 기준으로 재검증하는 경우에도 겸용)
- 나머지 5건: 197(미응답 세션에서의 실행 순서 제어만 — 시드 불필요) / 158, 209, 223, 224(관리 쪽 조작·SQL·일회용 모집이 개별로 필요. 온디맨드 기반 D-4의 admin-runner 성립 후 재판정)

## 판정 상세

### 플로 전체(9건) + 채팅(5건)

| No | 항목 | 분류 | 방법 / 필요한 것 | 공수 |
|---|---|---|---|---|
| 157 | "시작하며"의 스텝 목록에 관리 설정 반영 | A | baito-company12-movie-form.spec에 test 추가: `/introduction`에서 「{order}. {title}({durationLabel})」의 명칭·순서를 assert(`flow-step-list.tsx:18-21`) | S |
| 158 | 스텝명 변경이 지원자 쪽에 반영 | C | 관리 쪽 조작 or 명칭이 다른 별도 모집 시드 + 모집 정보 API의 5분 HTTP 캐시 대응 | M |
| 160 | URL 직접 입력으로 뒤 스텝으로 건너뛰기 불가 | B | sessionStorage `route_control_state`에서 다음 URL을 읽는 헬퍼 추가(일반 플로의 URL은 DB에서 채번한 uid를 포함하므로). plan 밖의 URL은 noop·종단 route는 허용되는 점에 주의(`route-plan-url-sync.ts:43-70`) | S |
| 161 | 「뒤로」로 이전 스텝 복귀·답변 수정 | A | `PersonalInfoPage.goBack()` → 프리필 확인 → 수정 → 다시 proceed. 모든 메서드 실재 | S |
| 163 | 전송하지 않은 입력이 새로고침으로 사라짐 | A | 선택 변경 → `page.reload()` → 저장 전 상태로 돌아가는 것을 assert(같은 URL 새로고침은 Route Plan상 noop) | S |
| 164 | 저장된 답변이 새로고침 / 뒤로 이동 후 프리필 | A | proceed 후 goBack·reload → `toBeChecked` assert(서버 쪽 answersForUserId 동봉으로 구현 완료) | S |
| 165 | 답변 저장 실패 시 에러 표시 | A | `page.route()`로 저장 PUT을 abort → 「답변 저장에 실패했습니다.…」 표시 + URL 불변을 assert | S |
| 166 | 「다음으로」 연타의 이중 전송 방지 | A | `page.on('request')`로 PUT 건수를 세면서 2회 연타 → 1회·단일 전환을 assert(제품 쪽에 연타 가드 실재 `use-work-info-form.hook.ts:610,623`) | S |
| 224 | 스텝 삭제가 진행 중인 지원자에게 주는 영향 | C | 아직 도달하지 않은 스텝을 관리 쪽에서 삭제하는 리포지토리 간 조작 + 일회용 전용 모집 시드가 전제 | M |
| 167 | 채팅 문항이 1개씩 표시 | A 완료 | company2-ap-v3-branching.spec B1이 같은 컴포넌트(ChatInterviewContent 공용)로 검증 완료 → 비고 갱신 | S |
| 168 | 질문만 있는 문항의 자동 진행 | C | 질문만 있는 문항을 가진 채팅 스텝 모집이 dev에 없음 → **시드 Y**. 컴포넌트 대응은 구현 완료(`use-work-condition-confirm.hook.ts:56`) | M |
| 169 | 채팅 질문문의 서식 반영 | C | 서식 있는 문항의 모집이 없음 → **시드 Y**. 렌더링 경로는 RichText로 실재 | M |
| 170 | 전 문항 응답 시 「다음으로」 출현 | A 완료 | branching B1 + navigation이 검증 완료 → 비고 갱신 | S |
| 171 | 탈락 선택지로 전형 종료 | A 완료 | branching B1이 검증 완료 → 비고 갱신("미설정 시 기본 문구" 분기만 미커버 — 시드 Y로 대응 가능) | S |

### 폼(24건)

전제 사실: baito-company12 모집 ①~③의 폼은 **라디오 / 체크박스뿐**. 주관식·단락·날짜·시각·기타 포함·서식은 company2 시드(q1~q46)에 실재(`prisma/seeds/development/data/recruitment-flow.json`).

| No | 항목 | 분류 | 방법 / 필요한 것 | 공수 |
|---|---|---|---|---|
| 173 | 질문문의 서식 반영 | A | company2 q24(`**굵은 글씨**`) 출현 후 `locator('strong')` assert. ※시드는 굵은 글씨뿐 — 4종 완전판은 시드 확장이 별도 필요 | S |
| 174 | 필수 / 선택 태그 표시 | A | 같은 화면의 q1(필수) / q2(선택)로 표시·비표시를 assert | S |
| 175 | 섹션 제목이 공백(현행 사양) | A | baito 모집 ①에서 `section h2` 빈 문자열 + 구분선 assert | S |
| 176 | 주관식(단문) → textarea 표시(현행 사양) | C | 상한 미설정 주관식 문항이 기존 모집에 없음 → **시드 X** | M |
| 177 | 단락 → 자유 서술 표시 | C | **시드 X** 겸용(관리 쪽의 변환 처리는 No.78 = F-1 자동화 완료) | S |
| 178 | 라디오의 단일 선택 | A | baito startDate에서 2회 선택 → 나중 것만 `toBeChecked` | S |
| 180 | 풀다운 → 라디오 표시(현행 사양) | A 완료 | 관리 쪽 No.79 = F-1 자동화 완료 + 코드상 유일한 경로 → 비고 갱신 | S |
| 181 | 날짜 문항의 연도 입력 + 월일 선택 표시 | A | company2 q2(항상 표시·선택)로 assert | S |
| 183 | 시각 선택지 10:00~19:00 고정(현행 사양) | A | q17의 Select 선택지 10건을 assert | S |
| 184 | "기타" 자유 입력 저장 | A | q26 `checkOption('기타')` + `fillText` → proceed → goBack 프리필 assert | S |
| 185 | 저장 미지원 종류가 표시되지 않음 | A 완료 | 관리 쪽 No.77 = F-2가 저장 차단을 검증 완료 → 구조적으로 출현 불가. 비고 갱신 | S |
| 186 | 입력 중에는 에러 비표시 | A | 상한 초과 입력 → proceed 전에 에러 count 0을 assert(버튼 누를 때 일괄 판정하는 방식) | S |
| 189 | 에러 시 첫 번째 에러 칸으로 자동 스크롤 | A | proceed → `toBeInViewport()` assert(`entry-movie-client.tsx:151` scrollIntoView) | S |
| 190 | 선택 문항은 미입력으로 통과 | A 완료 | fillRequiredFields가 선택 항목을 비운 채 proceed하는 기존 검증 → 비고 갱신 | S |
| 191 | 필수 선택형의 미선택 에러 | B | 필수 checkbox의 전체 해제 보조 조작(uncheckAllOptions)을 page object에 추가 | S |
| 193 | 선택 응답 "기타" + 빈 자유 입력으로 통과(현행 사양) | C | 선택 응답 "기타" 문항이 e2e에서 도달 가능한 모집에 없음 → **시드 X** 겸용 | S |
| 194 | 날짜 일부만 입력 시 에러 | B | `fillDate(question, {year, month, day})` 메서드 추가(195/196과 공용) | S |
| 195 | 연도가 4자리가 아닌 에러 | B | 같은 fillDate(194와 같은 테스트로 병합 가능) | S |
| 196 | 존재하지 않는 날짜 에러 | B | 같은 fillDate(2/30 등) | S |
| 197 | 시각의 한쪽만 선택 에러 | C | q17이 통과 플로에서 저장되므로, 미응답 신규 세션 전제 + 한쪽만 선택하는 보조 조작 | S |
| 201 | 10,000자 저장 가능 | C | 상한 미설정 주관식이 없음 → **시드 X** 겸용 | S |
| 202 | 10,001자 400 거부 | C | **시드 X** 겸용(프런트 표시만이라면 route 400 목으로 B 수준도 가능) | S |
| 203 | 선택지 전체 선택의 저장 | A | availableDays 전체 선택 → proceed → goBack → 전부 `toBeChecked` | S |
| 204 | 미디어 문항이 폼에 나오지 않음을 확인 | A 완료 | No.77 = F-2와 뿌리가 같음 → 비고 갱신(+ 부정 assert 1행 가능) | S |

### 지원자 정보(2건) + 동영상 설명회(6건)

| No | 항목 | 분류 | 방법 / 필요한 것 | 공수 |
|---|---|---|---|---|
| 209 | 비표시로 한 항목이 표시되지 않음 | C | 특정 항목을 비표시로 저장한 전용 모집 시드가 전제(공유 프리셋의 설정 변경은 기존 17건의 회귀를 깨뜨림) + PersonalInfoPage의 라벨 접근자를 public화 | M |
| 213 | 18세 미만 생년월일에서 즉시 에러 | A | `personalInfo.setBirthDate('2015','4','1')` → proceed 없이 「지원은 18세 이상인 분에게…」 assert(`use-personal-info-form.hook.ts:558,824-830`) | S |
| 216 | 동영상·제목·설명·썸네일 반영 | B | MovieSeminarPage에 제목 / 설명 / `video[poster]`의 locator 추가 + 기대값은 요건에서 옮겨 적음. poster는 현재 모집에 썸네일이 설정되어 있는지 dev 데이터 확인이 전제 | M |
| 219 | 탐색으로 끝에 도달해도 시청 완료(현행 사양) | A 완료 | 기존 `completeVideos()`(ended 합성)가 이 현행 사양 자체를 증명 → 비고 갱신 | S |
| 220 | 다운로드 동선이 나오지 않음 | A | 모든 `video`에 `controlslist="nodownload"` assert(`video.tsx:76`). 실기기 브라우저 차이만 수동으로 남음 | S |
| 221 | 1GB급 동영상의 재생·시청 완료 | **D** | 모바일 회선 수준의 실제 재생 성능이 검증 대상 그 자체. e2e는 ended 합성으로 재생을 스텁하는 구조라 측정 불가. **수동 유지** | - |
| 222 | 시청 상태가 새로고침으로 리셋(현행 사양) | A | `completeVideos()` → enabled → `page.reload()` → disabled assert(시청 상태는 React 로컬 state·Route Plan은 sessionStorage로 URL 유지) | S |
| 223 | 세미나 비공개 시 플로 전체 무효화 | C | 관리 화면에서 비공개로 할 수 없으므로 SQL 직접 조작 + 전용 모집 시드가 전제 | M |

## 함께 판명: 자동화 완료 17개 항목의 비고 정확도

참조 spec의 실재는 17건 전부 확인 완료. 다만:
- **No.199는 실질적으로 미커버**: "에러를 해소하면 다음으로 진행할 수 있다" 시나리오(에러 표시 → 수정 → 해소 → 진행)가 참조처의 어느 spec에도 없다(참조처는 전 문항 응답 → 진행뿐). 비고 수정 또는 test 추가 필요
- **부분 커버의 비고 보정 권장 5건**: No.172(문항의 존재만·정렬 순서 / 건수 미검증), 198(동일 시각 에러 미검증), 208(표시 ON 항목만 표시·밸리데이션 쪽 미검증), 212(2번째 이후의 진행 미검증), 217(0건 시청 상태만 검증)

## 진행 방법

1. 본 조사는 기록만(테스트 추가는 하지 않음)
2. 온디맨드 실행 기반 D-1 확립 후: A 19건 + B 6건 + 비고 갱신 8건 + No.199 시정을 1~2개 PR로 구현(지원자 커버리지 17/69 → 50/69)
3. 시드 X / Y의 모집 2개를 관리 화면에서 작성(QA / 운영팀과 협업) → +7건(→ 57/69)
4. 나머지 5건은 D-4(admin-runner) 성립 후 재판정, No.221은 수동 유지를 QA 항목서에 명기

## 참조 정보

- 실행 기반: `docs/work/plan/2026/20260825-e2e-ondemand-runner-design.md` / `-plan.md`
- QA 항목서: `app1/services/web/docs/qa/20260806-agenda-recruitment-flow/테스트항목서.csv`
- 주요 근거 파일: `src/e2e/pages/recruitment-flow/{entry-movie,personal-info,movie-seminar}.page.ts` / `src/e2e/specs/flows/companies/{baito-company12,company2-ap}/` / `src/components/contents/recruitment-flow/entry-movie/hooks/use-work-info-form.hook.ts` / `prisma/seeds/development/data/recruitment-flow.json`
