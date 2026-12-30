# ats5(ats5) ATS 연동 구현 상황 조사 기록

작성일: 2026-08-30
최종 갱신: 2026-08-30
상태: 조사 완료·미착수(항구 문서는 `docs/ats/ats5/`로 분리 완료)

## 개요

- ats5(ats5)에서의 지원자 사전 등록을 의사적으로 실행하기 위한 절차서를 `docs/ats/ats5/`에 정비했다(PR company1/app1-frontend #5307).
- 절차서는 **정상 상태**(연동은 이렇게 동작한다 / 이렇게 사용한다)로 기술하고 있다. 이 파일은 집필 당시 실제 코드로 검증한 **2026-08-30 시점의 구현 상황**을 분리해 기록한 것.
- 절차서만 읽어서는 "지금 어디까지 동작하는가"를 알 수 없다. **구현에 착수할 때는 이 파일을 먼저 읽을 것.**
- 관련: [company1/app1 PR #2324](https://github.com/company1/app1/pull/2324)(지원자 등록 시 SMS 전송 설계 검토. 2026-08-30 시점에 OPEN)

### 관련 문서

| 내용 | 참조처 |
|---|---|
| 항구 문서(절차서) | `docs/ats/ats5/README.md` / `docs/ats/ats5/pre/integration-check-guide.md` |
| 브라우저용 테스트 도구 | `docs/ats/ats5/ats5-test.html` |
| API 사양서 | `company1/app1`의 `services/external-api/docs/api-spec/ats5/20260716_AI면접_외부연동API_등록.md` |
| 제안 자료의 옮겨 적기 | `docs/requirements/custom/20260723-company2/ap-ai-interviewer-proposal.md` |
| SMS 전송의 설계 검토 | company1/app1 PR #2324(`docs/work/20260822-external-api-sms-notification.md`) |

## 1. 현시점에서 통과하는 범위와 멈추는 지점

**ats5 연동 자체는 미구현.** 현시점에서 가능한 것은 ATS6용으로 구현된 사전 등록 API를 유용한 의사 등록뿐.

| # | 스텝 | 현황 | 근거 |
|---|---|---|---|
| 1 | 인증(토큰 취득) | **통과** | `services/external-api/app/api/v1/oauths/authorizations.py` |
| 2 | 사전 등록(현행 스키마 4개 항목) | **통과** | `services/external-api/app/api/v1/oauths/job_candidates.py:67-120` |
| 2' | 사전 등록(사양서대로 `additional_info` 포함) | **422로 멈춤** | 동 `:39-47`(`extra: forbid`) |
| 3 | 지원자에게 SMS·메일 발송 | **미구현** | `services/external-api/app/`에 전송 처리 없음 |
| 4 | 응시용 URL을 링크로 열기 | **405로 멈춤** | `src/app/(ats)/ats6/route.ts:21`은 `POST`만 |
| 5 | 입장(POST 폼) | **통과** | 위와 같음 |
| 6 | 면접 실시·리포트 제출 | **통과** | 일반 로그인리스 응시 흐름과 동일 |
| 7 | 지원자 정보 취득 | **통과** | `services/external-api/app/api/v1/oauths/job_candidates.py:123-166` |

**1 → 2 → 5 → 6 → 7은 오늘 그대로 실행할 수 있다.** 절차대로 호출해서 멈추는 것은 2'(사양서대로의 바디)와 4(링크를 탭하는 경로)이고, 3은 호출할 대상 자체가 없다.

## 2. 사양서와 구현의 어긋남

### 2.1 `additional_info`가 구현되어 있지 않음(422)

API 사양서는 `additional_info`의 5개 키(`phone_number` / `birth_date` / `gender` / `store_code` / `job_type`)를 **필수**로 정의하고 있다. 그러나 구현의 요청 스키마 `JobCandidateCreateRequest`(`services/external-api/app/api/v1/oauths/job_candidates.py:39-47`)는 다음 4개 항목뿐.

```python
class JobCandidateCreateRequest(BaseModel):
    client_entry_id: str
    job_code: str
    email: EmailStr
    name: str

    model_config = {"extra": "forbid"}
```

`extra: forbid`이므로 **사양서대로의 바디를 보내면 422(`extra_forbidden`)로 거부된다. 전화번호는 현재 API에 도달하지 않는다.**

> 경위: `additional_info`는 2026-07에 문서 쪽에만 추가되었고 코드 쪽이 따라가지 않았다(PR #2324 §1.2의 지적. 본 조사에서도 같은 결론).

사양서 쪽 항목과 제안 자료의 용도 대응은 항구 문서 쪽(`docs/ats/ats5/pre/integration-check-guide.md` §3)에 표로 남겨 두었다.

### 2.2 전화번호를 저장하는 컬럼이 없음

사전 등록의 저장 위치 `temporary_ats_sessions`(`prisma/schema.prisma:516-541`)에 전화번호 컬럼은 없다. Prisma 스키마 전체를 `phoneNumber` / `phone_number`로 검색해 **0건**. 2.1을 해소해도 받은 전화번호를 둘 곳이 별도로 필요하다.

### 2.3 `ats_integration = "ats6"`이 하드코딩되어 있음

`services/external-api/app/api/v1/oauths/job_candidates.py:94-96`:

```python
# ats_integration은 토큰에서 가져오거나 기본값을 사용
# 현시점에서는 ATS6 전용이므로 'ats6'을 고정
ats_integration = "ats6"
```

ats5용 값은 선택할 수 없다. 의사 등록으로 만들어지는 행은 `ats_integration='ats6'`이 된다.

## 3. 지원자 앱 쪽에 `ats5`가 존재하지 않음

### 3.1 ATS 종류·응시 입구

- ATS 종류의 상수는 `ats1` / `ats2` / `ats6` / `ats3` / `ats4` 5개뿐(`src/types/ats-integration.ts:5-9`)
- 응시 입구는 `src/app/(ats)/` 아래에 `ats6` / `ats2` / `ats4` / `ats3` / `ats1`뿐이며, **`ats5`는 없음**

### 3.2 `ats_integration=ats5`는 ats1로 조용히 fallback됨(주의 필요)

`src/components/contents/loginless-entry/loginless-entry.tsx:21-28`:

```ts
const LOGINLESS_SESSION_ENDPOINTS: Record<string, string> = {
  [ATS_TYPE_ATS2]: '/api/ats/ats2/loginless/session',
  [ATS_TYPE_ATS1]: ATS1_LOGINLESS_SESSION_ENDPOINT,
  [ATS_TYPE_ATS3]: '/api/ats/ats3/loginless/session',
  [ATS_TYPE_ATS4]: '/api/ats/ats4/loginless/session',
  [ATS_TYPE_ATS6]: '/api/ats/ats6/loginless/session',
};
const DEFAULT_LOGINLESS_SESSION_ENDPOINT = ATS1_LOGINLESS_SESSION_ENDPOINT;
```

알 수 없는 `ats_integration`은 **에러가 나지 않고 기본값(ats1용 엔드포인트)으로 fallback된다**. `/loginless?ats_integration=ats5&…`를 열어도 ats1의 세션 생성 API가 호출될 뿐이며, ats1은 임시 세션 Cookie를 전제로 하므로 의도한 동작이 되지 않는다.

**ATS 종류 `ats5`를 신설하는 경우에는 이 상수 맵과 응시 입구의 추가를 동시에 해야 한다.** fallback이 조용히 작동하므로, 추가 누락이 런타임 에러가 되지 않아 알아차리기 어렵다.

## 4. 응시용 URL을 링크로 쓸 수 없음

`services/external-api/app/services/job_candidates/main.py:281-285`가 반환하는 `interview_url`은 다음 형태.

```
{APP_URL}/{ats_integration}?company_code={company_code}&job_code={job_code}
```

- `/ats6`은 **POST 전용**이며 GET 핸들러가 없다(`src/app/(ats)/ats6/route.ts:21`). 주소창에 붙여 넣거나 SMS의 링크로 탭하면 **405**
- 이 URL은 `client_entry_id`를 포함하지 않는다(POST 바디로 넘기는 전제). 지원자마다 다른 URL을 배포하는 형태가 아니다
- PR #2324 §2.2의 시산에서는 `/loginless?…` 형식을 SMS에 실으면 URL만으로 138자가 되어, SMS 본문 상한 140자에 거의 들어가지 않는다

단축 GET 엔드포인트(`GET /e/{registration_code}` 안)는 PR #2324 §2.3에 있다. `registration_code`는 생성되어 있지만 어디에서도 참조되지 않으며, Prisma 쪽은 UNIQUE가 아니라 `@@index`뿐(`prisma/schema.prisma:538`)이라는 점에 주의.

## 5. 알림(SMS·메일) 전송 기반이 없음

`services/external-api/app/`을 `sms` / `sendgrid` / `twilio` / `message_platform`으로 검색해 **해당 0건**. 사전 등록이 성공해도 지원자에게는 아무것도 전송되지 않는다.

의사 등록에서는 API가 반환하는 `interview_url`을 사람 손으로 지원자 역할에게 전달하는 것으로 "URL 발송"을 대체한다.

설계 검토는 PR #2324에 있지만, 같은 문서 §5에 미결이 5건 남아 있어 착수하지 못하고 있다(발송 결과 추적 유무·기업 설정 보유 방식·동기/비동기·멱등성과 재전송의 맞물림·인프라 의존).

## 6. 사전 등록 API의 확정 사양(의사 등록으로 확인 완료)

구현에 착수해도 바뀌지 않는 동작. 항구 문서 쪽에도 "알려진 유의점"으로 기재 완료.

- **멱등**: (`company_code` × `ats_integration` × `client_entry_id`)로 기존의 유효한 사전 등록이 있으면 신규 생성하지 않고 기존 것을 반환한다(`services/external-api/app/services/job_candidates/main.py:96-104`·`:258-274`)
- **유효 기간 1년**(동 `:107`)
- **모집 검색 조건**: `deleted=false`이고 `is_active=true`인 것만 히트(동 `:241-256`). 또한 토큰의 기업에 속하는지 검증하며, 벗어나면 404(동 `:92-94`)
- **면접 계정의 메일**: `{client_entry_id}@ats6.loginless.com`이라는 결정론적 메일(`src/app/api/ats/ats6/loginless/session/route.ts:12`·`:47`). 사전 등록에서 넘긴 `email`과는 별개
- **지원자 정보 취득은 `job_applicants.applicant_id`로 대조**(`services/external-api/app/services/job_candidates/main.py:175-191`). 입장 전에는 404, 미제출 상태에서는 `report_submission_state: "planned"`

## 7. 보안상의 알려진 구멍(인계됨)

- **`/loginless` 직접 접근으로 사전 등록 체크를 회피할 수 있다**. `{지원자 앱 호스트}/loginless?company_code=…&job_code=…&client_entry_id=<미등록 임의 값>&ats_integration=ats6`을 직접 열면 사전 등록이 없어도 응시할 수 있다(ATS6 연동에서 보고 완료. `docs/ats/ats6/qa-check-guide.md` §7 참조)
- ats5 연동도 같은 로그인리스 입구를 쓰는 한 이 동작을 이어받는다

## 8. 미결 사항

| # | 논점 | 내용 |
|---|---|---|
| 1 | 알림 발송 주체 | 제안 자료에서는 "SMS·메일 발송"이 본부~ats5 레인에 놓여 있다. app0 쪽에서 보낼지 ats5 쪽에서 보낼지 미결 |
| 2 | 발송 수단과 문안 | SMS·메일을 둘 다 보낼지 한쪽만 보낼지. 본문·제목·발신인이 미결 |
| 3 | 응시용 URL의 형태 | 링크로 열 수 있는 GET 엔드포인트를 신설할지. 토큰에 무엇을 쓸지(PR #2324 §2에 안 있음) |
| 4 | ATS 종류의 값 | `ats5`를 신설할지 `ats6`을 유용할지. 신설하는 경우 응시 입구 `/ats5`와 로그인리스 경로도 필요(§3.2의 fallback에 주의) |
| 5 | `additional_info`의 저장 위치 | 전화번호를 포함한 5개 항목을 어느 테이블에 둘지. 이력서 옮겨 적기·채팅 분배에 어떻게 공급할지 |
| 6 | 점포·직종에 따른 분기 | 제안 자료 6페이지의 "A점포 → app0 AI 면접 / B점포 → ats7" 분배를 어디에서 판정할지 |
| 7 | 테스트 기업·모집 | ats5용 `company_code` / `job_code`가 미발급. 당분간은 ATS6의 확인용 기업(`test-ats6`)으로 대용한다 |

## 9. 의사결정 기록

### 9.1 `qa-check-guide.md`를 작성하지 않았다

`docs/ats/` 아래에서 `qa-check-guide.md`를 가진 것은 연동이 구현 완료이고 확인용 기업·모집이 발급되어 있는 ATS6·ats2·ATS3이다. 설계·요건 단계에 있는 ats4(`docs/ats/ats4/`)는 갖고 있지 않다.

ats5는 후자와 같은 상태로, 전용 응시 입구도 ATS 종류도 알림도 없고, 확인용 기업·모집도 미발급(§8의 7). QA 담당자가 판정할 수 있는 기대 결과가 확정되지 않았으므로 작성하지 않았다. **구현과 확인 환경이 갖춰진 시점에 추가한다.**

### 9.2 절차서를 `pre/` 아래에 두었다

앞으로 `pre/`(사전 등록) 이외의 구분(응시 후 연동 등)이 늘어나도 수용할 수 있도록 절차서는 `docs/ats/ats5/pre/`에 두었다.

`ats5-test.html`은 사전 등록·입장·지원자 정보 취득을 1개 페이지에서 다루어 `pre/`에 한정되지 않는 점, 그리고 다른 ATS(`ats6` / `ats2` / `ats3` / `ats1`)가 테스트 도구를 디렉터리 바로 아래에 두고 있는 점에서 `docs/ats/ats5/` 바로 아래에 그대로 두었다.

### 9.3 항구 문서는 정상 상태로 썼다

`docs/ats/ats5/` 아래는 "연동은 이렇게 동작한다 / 이렇게 사용한다"를 정상 상태로 기술하고, `docs/ats/ats6/integration-check-guide.md`와 같은 톤으로 맞췄다. 시점에 의존하는 정보(본 파일의 §1~§8)는 항구 문서에 쓰지 않는다.

그 결과 **절차서는 "사양서대로의 형태"로 일원화되어 있어, 그대로 실행하면 Step 2에서 422, Step 3은 발송되지 않는다**. 구현이 갖춰지기 전까지 절차서를 사용하는 경우에는 이 파일의 §1을 함께 읽을 것.

## 10. TODO 관리

구현 착수 시의 순서(PR #2324 §6을 본 조사 결과로 보정한 것).

### Phase 1: 사전 등록 API를 사양서에 맞춘다
- [ ] `JobCandidateCreateRequest`에 `additional_info`를 추가하고 `extra: forbid`와 양립시킨다(§2.1)
- [ ] 전화번호를 포함한 추가 항목의 저장 위치를 정하고 Prisma 마이그레이션을 추가(§2.2 / §8의 5)
- [ ] `ats_integration` 하드코딩을 해소(§2.3 / §8의 4)

### Phase 2: 응시 경로
- [ ] ATS 종류 `ats5`를 신설하는 경우 `src/types/ats-integration.ts`와 `LOGINLESS_SESSION_ENDPOINTS`와 응시 입구를 세트로 추가(§3.2의 fallback에 주의)
- [ ] 링크로 열 수 있는 응시용 URL(단축 GET 엔드포인트)을 신설(§4 / §8의 3)

### Phase 3: 알림
- [ ] Message Platform 클라이언트와 전송 서비스(PR #2324 §3)
- [ ] 발송 주체·수단·문안 확정(§8의 1·2)

### Phase 4: 확인 환경
- [ ] ats5용 테스트 기업·모집 발급(§8의 7)
- [ ] `docs/ats/ats5/qa-check-guide.md` 추가(§9.1)
- [ ] `ats5-test.html`의 "현황 422" 표시 재검토(구현 완료 후에는 불필요해짐)
