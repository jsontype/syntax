# service1 취업 피드백 리포트 URL 공유 설계·구현 계획

작성일: 2026-11-07
최종 갱신: 2026-11-07
상태: 완료

## 이 파일의 역할

- 상류: `discussion/2026/20261107-service1-report-share-url.md`
- 관련: Figma 8689:17180, [#5681](https://github.com/company1/app1-frontend/pull/5681)(`authorizeInterviewSessionRead`)과 route별 [#5682](https://github.com/company1/app1-frontend/pull/5682)~[#5690](https://github.com/company1/app1-frontend/pull/5690)

## 전제

본인이 리포트의 공유 URL을 발급해, 로그인할 수 없는 제3자가 리포트를 열람할 수 있게 한다. D-1~D-10에 따른다.

전제가 되는 수정(머지 완료): 리포트 화면의 컴포넌트는 sessionId를 경로에 넣어 API를 호출하므로(`use-get-messages.hook.ts:34`, `use-get-tabs.hook.ts:54`, `use-get-interview-session.ts:58`, `use-report-status.hook.ts:24`), 공유 상대의 브라우저에는 sessionId가 보인다. 지금의 `/api/feedback/[sessionId]/*`는 열람 토큰 헤더가 없으면 인가하지 않으며, `/v2/feedback-report/<sessionId>`는 로그인만 하면 타인의 리포트도 열 수 있다. 이 상태로 공유 페이지를 공개하면 기한도 중지도 통하지 않는 열쇠(sessionId)를 함께 넘기게 된다. [#5681](https://github.com/company1/app1-frontend/pull/5681)~[#5690](https://github.com/company1/app1-frontend/pull/5690)으로 소유자·열람 토큰·내부 토큰으로 제한한 뒤, 공유 토큰을 4번째 수단으로 추가한다.

스코프 밖: `/v2/feedback-report/<sessionId>` 경로 자체([#5689](https://github.com/company1/app1-frontend/pull/5689) 등으로 소유자 한정이 되면 충분), 관리 화면 공유의 재구성.

## 설계

### 용어

| 용어         | 의미                                                                              |
| ------------ | --------------------------------------------------------------------------------- |
| 공유 토큰 | 본 계획에서 발급하는, 리포트 1건을 제3자에게 보여 주기 위한 랜덤 문자열               |
| 열람 토큰 | 기존의, 관리 화면이 발급하는 지원자 리포트 열람용 JWT(30분). 공유 토큰과는 별개 |

### 플로우

```mermaid
sequenceDiagram
  participant U as 본인(로그인 중)
  participant A as app1-frontend
  participant V as 공유 상대(미로그인)
  U->>A: POST /api/interview-sessions/{id}/share-links {expiresAt}
  A->>A: 로그인 본인인지 확인 → 토큰 생성 → 해시를 저장
  A-->>U: 공유 URL /share/feedback-report/{token}
  U->>V: URL 전달
  V->>A: GET /share/feedback-report/{token}
  A->>A: 해시로 대조 → sessionId 확인
  A-->>V: 리포트(열람 전용). 화면 내 API는 토큰을 헤더에 실음
```

- 대조는 쿼리 1개로 한다. 조건: `token_hash` 일치, `revoked_at IS NULL`, `expires_at > now()`, 대상의 `interview_sessions.deleted = false`, `feedback_reports` 행이 있음. 하나라도 빠지면 이유를 구분하지 않고 404
- 열람 토큰과 공유 토큰의 헤더가 둘 다 붙어 있으면, 한쪽이라도 불일치하면 403(로그인이나 다른 쪽 토큰으로 구제하지 않음. 기존의 「헤더가 있으면 반드시 대조」와 동일)

### 데이터

migration 이름: `YYYYMMDDHHMMSS_add_service1_report_share_links`(D-9)

```prisma
model Service1ReportShareLink {
  id              BigInt    @id @default(autoincrement())
  sessionId       String    @map("session_id") @db.VarChar(191)
  createdByUserId String    @map("created_by_user_id") @db.VarChar(191)
  tokenHash       String    @unique @map("token_hash") @db.Char(64)
  tokenEncrypted  String    @map("token_encrypted") @db.VarChar(255)
  expiresAt       DateTime  @map("expires_at") @db.Timestamptz(6)
  revokedAt       DateTime? @map("revoked_at") @db.Timestamptz(6)
  createdAt       DateTime  @default(now()) @map("created_at") @db.Timestamptz(6)

  interviewSession InterviewSession @relation(fields: [sessionId], references: [id])
  createdBy        User             @relation(fields: [createdByUserId], references: [id])

  @@index([sessionId])
  @@map("service1_report_share_links")
}
```

- 토큰은 32바이트 난수를 base64url로 만든 것. 대조용으로 SHA-256의 16진수(`token_hash`)를 저장한다
- 본인이 나중에 같은 URL을 다시 복사할 수 있도록(D-8), 토큰을 AES-256-GCM으로 암호화한 값(`token_encrypted`. 키는 `SHARE_TOKEN_SECRET`에서 유도하고 nonce를 포함해 저장)도 보유한다. 복호화는 본인용 목록 API에서만 한다. 채택하지 않은 안: 평문 저장(DB가 유출되면 모든 링크를 쓸 수 있음), 해시만(다시 복사할 수 없어, 상대를 늘릴 때마다 재발급해야 하고 이전 URL이 죽음)
- 유효한 링크(`revoked_at IS NULL`이고 기한 내)는 1세션당 1행(D-8). 중지 후 재발급하면 새 행을 만들므로 과거 링크는 행으로 남는다. 1건 제약은 트랜잭션 안에서 앱이 지킨다(부분 unique는 Prisma로 표현할 수 없음)
- `created_by_user_id`는 소유자와 같은 값이 되지만, 누가 언제 발급했는지 남기기 위해 보유한다

### API·화면

- 인가는 4개 모두 `getServerSession`의 로그인 본인만(미로그인 401·타인 403·세션 없음 404). `getServerTrialSession`(체험 응시의 cookie)은 받지 않는다
- `GET /api/interview-sessions/[sessionId]/share-links`: 유효한 링크(id·URL·발급 일시·기한) 또는, 없으면 null. URL은 `token_encrypted`를 복호화해 조립한다. origin은 `NEXTAUTH_URL`에서 조립하고 Host 헤더는 쓰지 않는다
- `POST /api/interview-sessions/[sessionId]/share-links`: 발급. `expiresAt`은 필수이며, 미래이면서 90일 이내(D-6). 유효한 링크가 이미 있으면 409. 응답은 GET과 같은 형태
- `PATCH /api/interview-sessions/[sessionId]/share-links/[id]`: 기한 변경. 새 `expiresAt`은 미래이면서 변경 시점부터 90일 이내(D-6). URL은 바뀌지 않는다
- `DELETE /api/interview-sessions/[sessionId]/share-links/[id]`: `revoked_at`을 넣는다(「공유 중지」)
- 발급·기한 변경·중지는 서버 로그에 userId·sessionId·링크 id를 출력한다(토큰은 출력하지 않음). app1-frontend에는 감사 로그 구조가 없다
- 인가: `authorizeInterviewSessionRead`에 「공유 토큰 헤더가 있으면 대조하고, 그 세션에 한해 허가」를 추가한다. 헤더 이름은 열람 토큰과 구분한다. 공유 토큰을 붙여 호출된 API의 응답에는 `Cache-Control: no-store`
- 공유 페이지 `/share/feedback-report/[token]`
  - middleware: 인증 필수에서 제외하고 `mobileRedirect`도 통과시키지 않는다(`/custom/`과 같은 취급. 가족이나 선배가 스마트폰으로 연다)
  - 서버에서 토큰을 대조하고, 리포트 내용(분석과 조언·평가가 붙은 전사)과 이름을 표시한다(D-3, D-7)
  - 표시하지 않는 것: PDF 다운로드, 헤더의 사용자 메뉴, 빵 부스러기 내비게이션, 회원 가입 유도 모달(`showSignupModal=false`). 열람 전용은 `FeedbackReportService1`의 `isReadOnly` prop으로 나눠 표시한다(사용자 메뉴·빵 부스러기·PDF·「URL 공유」를 표시하지 않음). 공유용 contents를 분리하면 contents 내 hooks를 복제하게 되기 때문
  - `noindex`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store`
  - 토큰은 URL 경로에 평문으로 실린다. 액세스 로그·브라우저 이력·Sentry의 요청 URL에 남으므로, Sentry의 `beforeSend`(`sentry.server.config.ts` / `sentry.edge.config.ts` / `src/instrumentation-client.ts`에 이미 있음)에서 이 경로의 토큰을 마스킹하고, 서버 측 로그에 공유 페이지 URL을 출력하지 않는다
  - 막지 않은 유출 경로: 루트 레이아웃의 GA / GTM이 `page_location`에 토큰이 든 URL을 싣는 것, Cloud Run의 요청 로그, Sentry Replay의 녹화
- 공유 모달(리포트 오른쪽 위의 「URL 공유」와 실시 이력의 복사 버튼)
  - web의 `ShareUrlModal`을 참고한다. service1은 기한을 반드시 붙이므로 「무효화 일시」 체크박스는 없애고, 날짜와 시각을 항상 표시. 기본값은 30일 뒤의 00:00(D-2). 선택할 수 있는 날짜는 오늘부터 90일 뒤까지(D-6)
  - 유효한 링크가 없을 때: 기한을 선택하고 「URL 복사」로 발급해 클립보드로. 토스트로 완료를 알린다
  - 유효한 링크가 있을 때: 그 URL과 기한을 표시하고, 「URL 복사」「기한 변경」「공유 중지」의 3개를 표시한다(D-5·D-8). 중지하면 발급 전 표시로 돌아간다

## TODO

### Step 1: 테이블과 발급·조회·기한 변경·중지 API

- [x] `Service1ReportShareLink`와 migration. 토큰 암호화·복호화 lib와 테스트([#6234](https://github.com/company1/app1-frontend/pull/6234))
- [x] 발급·조회·기한 변경·중지 API와 테스트(미로그인·타인·체험 cookie 거부, 기한 범위, 유효 링크가 있을 때의 409, 중지 후 대조 실패, Host 헤더를 바꿔도 URL이 바뀌지 않음)([#6235](https://github.com/company1/app1-frontend/pull/6235). 소유자 확인의 인수 수정 [#6265](https://github.com/company1/app1-frontend/pull/6265))

### Step 2: 인가에 공유 토큰 추가

- [x] `authorizeInterviewSessionRead`에 공유 토큰 대조를 추가([#6266](https://github.com/company1/app1-frontend/pull/6266))
- [x] 테스트: 일치·불일치·기한 만료·중지됨·다른 세션·삭제된 세션·두 헤더에서 한쪽 불일치

### Step 3: 공유 페이지

- [x] `/share/feedback-report/[token]`과 열람 전용 표시([#6267](https://github.com/company1/app1-frontend/pull/6267)). middleware 제외와 헤더([#6269](https://github.com/company1/app1-frontend/pull/6269)), Sentry와 조작 로그의 마스킹([#6268](https://github.com/company1/app1-frontend/pull/6268))
- [x] 확인: 미로그인 브라우저(PC·스마트폰)에서 열 수 있음·기한 만료와 중지 후에는 404(2026-11-07, release/20261118. 발급·기한 변경·중지·재발급, 실시 이력의 복사, sessionId 직접 지정 거부도 확인)

### Step 4: 공유 모달

- [x] 리포트 오른쪽 위의 「URL 공유」 버튼과 모달(발급·복사·기한 변경·중지)(hooks [#6236](https://github.com/company1/app1-frontend/pull/6236), 화면 [#6237](https://github.com/company1/app1-frontend/pull/6237))
- [x] 실시 이력의 복사 버튼을 같은 모달로 교체(D-4)([#6237](https://github.com/company1/app1-frontend/pull/6237))

## 참조

- 관리 화면의 공유 모달: app1 `services/web/src/components/shared/share-url-modal/share-url-modal.tsx`
- 관리 화면의 공유 토큰 발급: app1 `services/web/src/app/api/interview-sessions/[sessionId]/feedback-report/share-tokens/route.ts`
- 기존 열람 토큰의 열람 페이지: `src/app/oauths/feedback-report/page.tsx`
- 읽기 인가: `src/libs/composites/interview-session-access/authorize-read.server.ts`
- 체험 응시의 세션: `src/libs/get-trial-session.ts`
- 인가가 없는 리포트 API의 예: `src/app/api/feedback/[sessionId]/messages/route.ts`
- 이름을 반환하는 API: `src/app/api/interview-sessions/[sessionId]/route.ts`(`user.nameKanji`)
- 스마트폰 분기: `src/middleware/mobile-redirect.ts`
- 실시 이력의 복사: `src/components/shared/service1/history-row/history-row.tsx`
