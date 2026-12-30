# company2 ATS1 연동에서 PDF가 업로드되지 않음(500 에러)

company2(company2)의 운영 환경에서 기업 리포트의 ATS1 연동을 실행했더니 `Failed to upload PDFs to Ats1` 에러가 화면에 표시되고, ATS1 쪽에 PDF가 전혀 연동되지 않았다. 리포트 상태는 「제출 완료」인데도 `POST /api/ats/ats1/pdf-upload`가 500을 반환하고 있다.

- **발견일**: 2026-06-02
- **대상 기업**: company2 (`company2`) / 운영 사용 중
- **환경**: production (`https://app.entry-interview.app0.example`)
- **재현 URL**: `https://app.entry-interview.app0.example/company-report/custom/company2/45db240c-d9cd-4c9...?code=company2-452f73e6-ef65-483f-af36-6039f9910e1c`(session_id 끝부분이 보고에서 생략됨)
- **URL 공유일**: (보고에 기재 없음)
- **발생 일시**: JST 2026-06-02 12:00:44(로그로 확정 / UTC 03:00:44.426)
- **대상 사용자**: session_id `ce664495-f4c1-431b-aa8f-578d8e2789df`(로그로 전체 자릿수 확정) / company_code: `company2` / job_code: `company2-452f73e6-ef65-483f-af36-6039f9910e1c` / user_id: `fea885c3-2deb-4ad2-a628-33cabab9ced1`
- **디바이스**: Windows 10/11·Chrome 148.0.0.0·Desktop(조작자의 action-log로 확정. ※ 에러 자체는 서버 쪽 Cloud Run에서 발생해 단말과 무관)
- **표시 오류/증상**: 화면에 `Failed to upload PDFs to Ats1: Failed to upload PDFs to Ats1` 표시. 리포트 상태는 「제출 완료」. ATS1 쪽에 PDF 미연동.

---

## 1. 문의 내용(원문)

> 운영의 company2(company2)에서 ATS1 연동을 했는데 PDF가 연동되지 않는다.
> - 리포트 상태는 「제출 완료」로 돼 있다
> - 화면에 `Failed to upload PDFs to Ats1: Failed to upload PDFs to Ats1`라고 표시된다
> - ATS1 쪽에 PDF가 전혀 연동되지 않은 것을 확인 완료

> 대상 리포트
> company-report/custom/company2/45db240c-d9cd-4c9...?code=company2-452f73e6-ef65-483f-af36-6039f9910e1c
> (session_id 추정: 45db240c-d9cd-4c9... / company_code: company2)

> 콘솔 로그(브라우저)
> ```
> POST https://app.entry-interview.app0.example/api/ats/ats1/pdf-upload 500 (Internal Server Error)
> Failed to upload PDFs to Ats1: Failed to upload PDFs to Ats1
> ```

> 환경: production

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 보고자(company2 운영 담당 / 문의 시작점) | (기재 없음 — 브라우저·OS 불명) | ❌ ATS1 연동에서 PDF 업로드가 500으로 실패, ATS1 쪽에 미연동 |

### 2.2 성공/실패의 차이(해당하는 경우)

보고에 성공 케이스가 함께 기재돼 있지 않으므로 차이표는 작성하지 않는다(미확정).

---

## 보충: 관련 가능성이 있는 PR(조사 포인터·미판정)

호출자로부터 「PR #4167이 관련 있는지」 확인 요청을 받았으므로 PR에 관한 사실만 기록한다. **관련 있음/없음의 판정은 하지 않는다**(Phase 3에서 code-researcher가 확정 사실과 대조해 판단한다).

### PR #4167의 사실

- **제목**: feat(ats2): ats2 엔트리를 loginless화(client_entry_id로 계정 발급)
- **URL**: https://github.com/company1/app1-frontend/pull/4167
- **상태 / 머지 일시**: MERGED / 2026-06-01T23:23:14Z(= JST 2026-06-02 08:23) ← 인시던트 발견일 2026-06-02와 근접
- **주목적**: ats2 엔트리의 로그인 방식 loginless화(복수 계정 문제 해소). 본류는 ats2 대응.
- **변경 파일(5건)**:
  - `src/app/(ats)/ats2/route.ts`(수정)
  - `src/components/contents/loginless-entry/loginless-entry.tsx`(수정)
  - `src/app/api/ats/ats2/loginless/session/route.ts`(신규)
  - `src/app/(ats)/ats2/__tests__/route.test.ts`(신규)
  - `src/app/api/ats/ats2/loginless/session/__tests__/route.test.ts`(신규)

### ats1을 건드린 부분(diff상의 사실)

- `loginless-entry.tsx`에서 loginless session의 전송 대상 맵에 ats1을 명시적으로 추가:
  - `LOGINLESS_SESSION_ENDPOINTS`에 `[ATS_TYPE_ATS1]: '/api/ats/ats1/loginless/session'`을 추가
  - 기본 전송 대상은 기존대로 ats1의 loginless session(`DEFAULT_LOGINLESS_SESSION_ENDPOINT`). PR 작성자의 설명으로는 「동작 불변·가독성 향상」.
- 건드린 것은 ats1의 **loginless session(면접 입구의 인증/세션 발급)**.

### 이번 인시던트와의 접점(사실만)

| | 인시던트에서 실패한 부분 | PR #4167이 건드린 ats1 부분 |
|---|---|---|
| 엔드포인트 | `POST /api/ats/ats1/pdf-upload`(리포트 제출 시의 PDF 연동) | `/api/ats/ats1/loginless/session`(면접 입구의 인증) |
| 단계 | 리포트 제출(출구) | 엔트리/로그인(입구) |
| PR 변경 파일에 포함되는가 | **포함되지 않음**(`/api/ats/ats1/pdf-upload`는 변경 대상 외) | 해당(맵 추가 기재만) |

→ 현시점의 사실: PR #4167은 ats1의 **loginless session** 주변을 건드렸지만, 인시던트의 **`/api/ats/ats1/pdf-upload`** 에 대한 직접 변경은 없다. 머지가 6/2 아침으로 근접한 점, 공통 타입(`@/types/ats-integration`)을 건드린 점은 Phase 3에서 접점 유무를 검증할 관점으로 남겨 둔다. **이 시점에서는 원인으로 단정도 배제도 하지 않는다.**

---

## 3. 타임라인(Phase 2)

### 3.1 참조한 로그 소스

- **증상 카테고리**: 서버 에러(`POST /api/ats/ats1/pdf-upload`가 500) → 지원자 프런트(web) Cloud Run의 stderr/stdout
- **취득 카테고리 / 환경**: `web` / `app2-entry-prod`(project: `app2-entry-interview-prod`, service: `web-entry-interview-production`)
- **대상 Cloud Run 리비전**: `web-entry-interview-production-00308-qrr`
- **대상 인스턴스**: `0007b734…cca786`(실패가 일어난 단일 인스턴스)

### 3.2 사용한 쿼리

```bash
# 해당 인시던트의 ERROR 엔트리 특정(jsonPayload.message에 출력돼 있었음)
gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="web-entry-interview-production" AND timestamp>="2026-06-02T11:55:00+09:00" AND timestamp<="2026-06-02T12:05:00+09:00" AND jsonPayload.message:"ATS1 PDF upload failed"' \
  --project=app2-entry-interview-prod --limit=5 --order=asc --format=json

# 실패 인스턴스의 전후 컨텍스트(원본 로그 저장)
gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="web-entry-interview-production" AND timestamp>="2026-06-02T11:59:30+09:00" AND timestamp<="2026-06-02T12:01:30+09:00" AND labels.instanceId="0007b734…cca786"' \
  --project=app2-entry-interview-prod --limit=500 --order=asc --format=json
```

- 원본 로그 저장 위치: `.claude/logs/20260602131232_app2-entry-prod_web_ats1-incident.json`(실패 인스턴스의 11:59:30~12:01:30 JST, 무가공)
- ※ 프런트의 emoji 붙은 console.log(📤 / 📄 / 📡 등)는 Cloud Logging에 텍스트 검색 가능한 형태로 남아 있지 않았다(취득할 수 있었던 것은 아래 표의 엔트리뿐).

### 3.3 추출 타임라인(모두 JST. UTC+9)

| 시각 (JST) | 소스 | 심각도 | 이벤트 | 비고 |
|---|---|---|---|---|
| 11:59:41.061 | FE(action-log) | INFO | `page-transition` → `/company-report/custom/company2/ce664495-f4c1-431b-aa8f-578d8e2789df` | 조작자가 리포트 화면을 연다. company_code=`company2` / job_code=`company2-875b9893-…` / user_id=`ef59a076-…` / ats_integration=`ats1` / ats_id=`hUInVXYqwP6olz8fJslj06cYYR3sGHRA2aDWXsCzeyg`. 단말: Windows 10/11·Chrome 148·Desktop |
| ~12:00:14 경 | BE(web) | — | (ATS1 연동 실행 → PDF 생성을 위해 `/api/pdf-export/[company]` 호출 시작) | 시작 시각은 로그상 명시적인 마커가 없어, 아래 TimeoutError가 「30000ms」라는 점에서 역산한 추정(명시 로그 없음) |
| 12:00:44.417 | BE(web/pdf-export) | (stderr) | `Failed to generate PDF for tab recruiter: TimeoutError: Timed out after 30000 ms while waiting for the WS endpoint URL to appear in stdout!` | 스택: `ChromeLauncher.launch (puppeteer-core/.../BrowserLauncher.js:133)` → `a.getBrowser` → `a.createPage` → `a.generatePdfFromUrl`(모두 `/app/.next/server/app/api/pdf-export/[company]/route.js`). **Chrome(Puppeteer)이 30초 안에 기동하지 못해 WS endpoint를 반환하지 않았다** |
| 12:00:44.426 | BE(web/ats1 route) | ERROR | `"ATS1 PDF upload failed"` / `error.message = "PDF generation failed"` | `src/app/api/ats/ats1/pdf-upload/route.ts`의 구조화 로그. `context.requestBody = { company:"company2", sessionId:"ce664495-f4c1-431b-aa8f-578d8e2789df", tabs:["recruiter","final","transcript"] }`. `result.success=false`이므로 500을 반환 |

### 3.4 확정 사실

- **화면의 500의 정체**: 서버 쪽에서 `uploadAts1InterviewReportPdf`가 `success:false` / `message:"PDF generation failed"`를 반환했고, `/api/ats/ats1/pdf-upload`가 status 500으로 응답했다(route.ts L49-56 그대로). 예외 throw가 아니다.
- **PDF 생성 실패의 직접 트리거**: PDF 생성(`/api/pdf-export/[company]`)의 **첫 번째 탭 `recruiter`에서 Puppeteer의 Chrome 기동이 30000ms 타임아웃**(`TimeoutError: Timed out after 30000 ms while waiting for the WS endpoint URL to appear in stdout!`). 스택은 `ChromeLauncher.launch`(puppeteer-core).
- **대상 특정**: session_id=`ce664495-f4c1-431b-aa8f-578d8e2789df`(보고에서 끝이 생략된 `45db240c-d9cd-4c9…`와 일치·전체 자릿수 확정), company=`company2`, tabs=`[recruiter, final, transcript]`.
- **발생 시각**: JST 2026-06-02 12:00:44.426(UTC 03:00:44.426). 운영 `web-entry-interview-production` 리비전 `-00308-qrr`.
- **`Failed to generate PDF for tab` 로그는 `recruiter` 1건뿐**(같은 인스턴스·해당 시간대에서 다른 탭 분은 나오지 않음). 첫 탭의 Chrome 기동 단계에서 실패했으며, `successCount===0`이라 전체 실패로 처리된 것과 정합한다.

### 3.5 미확정 사항(Phase 3 / 추가 조사)

- **「📤 API: Starting PDF upload」「📄 Starting PDF generation」「📡 Calling PDF export API」 등의 시작 마커가 Cloud Logging에 남아 있지 않다**(텍스트 검색으로 조회되지 않음). 따라서 ATS1 연동 트리거부터 pdf-export 호출까지의 정확한 시작 시각·경로는 이 로그만으로는 추적하지 못했다(TimeoutError가 30000ms라는 사실에서 역산한 추정뿐).
- **Chrome이 기동하지 못한 원인(일과성 vs 상시)**: 해당 리비전/인스턴스의 리소스(메모리·/tmp·동시 실행), Chrome 바이너리 배치, 콜드 스타트 부하 등 중 하나. 본 타임라인에서는 「30초 안에 WS endpoint를 반환하지 않았다」는 사실까지이며, 근본 요인은 미확정.
- **재현성 / 영향 범위**: 동일 기업의 다른 세션이나 다른 기업에서 같은 종류의 `ChromeLauncher.launch` 타임아웃이 같은 시간대에 발생했는지(횡단 확인은 미실시).
- **PR #4167과의 접점**: 본 타임라인은 `pdf-export`의 Chrome 기동 실패를 보여 주며, PR #4167(ats1 loginless session)이 변경한 부분과는 다른 경로다. 확정 사실과 대조한 판정은 Phase 3(code-researcher)에 남긴다.

---

## 4. 코드 조사 결과(Phase 3)

### 4.1 해당 코드 위치

#### 주요 파일과 행 번호

| 파일 | 행 | 역할 |
|---|---|---|
| `src/services/ats/report-pdf-generator.service.ts:30-57` | `getBrowser()` | Puppeteer Chrome 기동 구현. `puppeteer.launch()`를 호출하는 부분 |
| `src/services/ats/report-pdf-generator.service.ts:59-87` | `createPage()` | 브라우저 페이지 생성 |
| `src/services/ats/report-pdf-generator.service.ts:90-143` | `generatePdfFromUrl()` | URL에서 PDF 생성(`page.goto`의 `timeout:30000`이 여기) |
| `src/services/ats/report-pdf-generator.service.ts:146-153` | `generateReportPdf()` | `/api/pdf-export/[company]` route에서 호출되는 엔트리 |
| `src/services/ats/report-pdf-generator.service.ts:167-173` | `getReportPdfGeneratorService()` | 모듈 수준의 싱글턴 |
| `src/app/api/pdf-export/[company]/route.ts:38-65` | `GET` 핸들러 내부 루프 | 탭마다 `generateReportPdf()`를 호출한다. 첫 번째 탭이 예외를 반환하면 즉시 500을 반환 |
| `src/services/ats/ats1/file-upload.ts:99-107` | `uploadInterviewReportPdf()` 내부 fetch | `NEXT_PUBLIC_APP_URL/api/pdf-export/[company]`로의 HTTP 호출. `pdfResponse.ok`가 false이면 `{ success:false, message:"PDF generation failed" }`를 반환(재시도 없음) |
| `src/app/api/ats/ats1/pdf-upload/route.ts:29-56` | `POST` 핸들러 | `uploadAts1InterviewReportPdf`의 결과가 `success:false`이면 HTTP 500을 반환 |

#### Chrome 기동 옵션(`getBrowser()` L40-54)

```
puppeteer.launch({
  headless: true,
  executablePath,           // PUPPETEER_EXECUTABLE_PATH 환경 변수(필수)
  userDataDir: '/tmp/chrome',
  args: [
    '--no-sandbox',
    '--disable-setuid-sandbox',
    '--disable-dev-shm-usage',
    '--no-first-run',
    '--no-zygote',
    '--disable-gpu',
    '--font-render-hinting=none',
    '--disable-blink-features=AutomationControlled',
  ],
  // protocolTimeout: 지정 없음(puppeteer-core ^24.22.3의 기본값: 180000ms)
  // timeout(launch timeout): 지정 없음(기본값: 30000ms)
})
```

`puppeteer.launch()`의 `timeout` 옵션은 미지정 → 기본값 **30000ms**. 이는 로그의 `Timed out after 30000 ms while waiting for the WS endpoint URL`과 일치한다.

#### PUPPETEER_EXECUTABLE_PATH의 설정 경로(Dockerfile)

`Dockerfile`의 runner 스테이지에서 기동 스크립트 `/usr/local/bin/start-app.sh`를 생성하고, 그 안에서 `find /opt/chrome -name "chrome" -type f | head -1`의 결과를 `PUPPETEER_EXECUTABLE_PATH`에 동적으로 설정한다. 바이너리는 `chrome-downloader` 스테이지에서 `@puppeteer/browsers install chrome@stable`로 다운로드해 `/opt/chrome`에 복사한다.

#### generatePdfFromUrl의 타임아웃 설정

- `page.goto()`의 `timeout: 30000`(L96)
- `page.waitForFunction()`의 `timeout: 10000`(L107). 타임아웃 시에는 경고만 남기고 처리를 계속
- `page.pdf()`의 timeout: 미지정(기본값 30000ms)
- `puppeteer.launch()`의 `timeout`: 미지정(기본값 30000ms) ← 이번에 실패한 부분

### 4.2 Chrome 기동이 30초 타임아웃되는 요인 중 코드·설정으로 뒷받침되는 것

#### A. launch timeout이 기본값 30000ms(코드로 직접 뒷받침됨)

`getBrowser()`의 `puppeteer.launch()`에 `timeout` 옵션이 지정돼 있지 않아 puppeteer-core의 기본값 30000ms가 적용된다. 이는 로그의 에러 메시지와 완전히 일치한다. Cloud Run의 콜드 스타트나 고부하 시에 Chrome 프로세스의 WS endpoint 출력이 30초를 넘으면 즉시 에러가 된다.

#### B. `--single-process` 미지정(코드로 확인 가능)

`args`에 `--no-zygote`는 포함돼 있지만 `--single-process`는 미지정. `--no-zygote`만으로는 샌드박스 밖의 프로세스 기동을 완전히 회피할 수 없어, Cloud Run의 메모리 제약 아래에서 프로세스 기동이 지연될 수 있다.

#### C. 싱글턴 + 브라우저 캐시의 동작(코드로 확인 가능)

`getReportPdfGeneratorService()`는 모듈 수준의 싱글턴(`let instance`)을 반환하고, 내부의 `this.browser`도 `null` 체크로 캐시한다. Cloud Run 콜드 스타트 시에는 `instance`도 `this.browser`도 `null` → 반드시 새로 `puppeteer.launch()`가 실행된다. 웜 인스턴스에서도 `this.browser`가 이미 크래시됐거나 닫힌 상태인데 `null`로 돌아가지 않았다면, 망가진 브라우저 참조를 재사용하려 할 가능성이 있다(`getBrowser()`에는 alive 체크가 없음).

#### D. 내부 루프에서 첫 탭이 실패하면 즉시 500 반환(코드로 직접 뒷받침됨)

`src/app/api/pdf-export/[company]/route.ts` L47-65의 `for (const tab of tabs)` 루프는 첫 번째 탭이 `catch`에 들어가면 즉시 `NextResponse.json({ error:... }, { status:500 })`을 반환한다. `tabs=["recruiter","final","transcript"]`인 경우, `recruiter`의 Chrome 기동 타임아웃이 발생한 시점에 나머지 2개 탭은 시도되지 않은 채 500이 반환된다. 이는 로그가 「`Failed to generate PDF for tab recruiter` 1건뿐」인 것과 정합한다.

#### E. PDF 생성 호출 경로에 재시도 없음(코드로 직접 뒷받침됨)

`file-upload.ts` L103-107의 `fetch(pdfUrl)`은 한 번 호출할 뿐이며, `!pdfResponse.ok`인 경우 즉시 `{ success:false, message:"PDF generation failed" }`를 반환한다. PDF 생성 수준의 재시도 메커니즘은 존재하지 않는다. 반면 ATS1으로의 파일 업로드(`uploadPdfFile`)에는 `MAX_RETRIES: 3`의 재시도가 있다(types.ts / file-upload.ts L200-229). 즉 「일시적인 Chrome 기동 지연」에 대해 재시도로 자가 복구할 수 있는 구조가 없다.

#### F. Cloud Run 메모리·/dev/shm(코드로 간접적으로 뒷받침됨)

`--disable-dev-shm-usage`가 포함돼 있으므로 `/dev/shm` 의존은 회피하고 있다. 다만 Cloud Run의 할당 메모리가 부족하면 Chrome 기동 프로세스 자체가 OOM kill될 가능성이 있다. Cloud Run의 메모리 설정은 `cloudbuild/web.yaml`의 `gcloud run deploy` 명령에 `--memory` 플래그가 지정돼 있지 않다(기본값 = 512 MiB 또는 Cloud Console에서 설정한 값). Dockerfile과 Cloud Build 설정만으로는 메모리 상한의 구체적인 값을 코드상에서 확인할 수 없다.

### 4.3 「일과성으로 실패할 수 있는가」, 「상시 망가져 있는가」

코드에서 읽어 낼 수 있는 구조:

- **launch timeout이 30000ms 고정, 재시도 없음**: 한 번이라도 Chrome 기동이 30초를 넘으면 즉시 전체 실패. 콜드 스타트 시나 메모리 압박 시에 발생하기 쉽다.
- **상시적인 설정 실수는 코드상에서 검출되지 않았다**: `--no-sandbox`·`--disable-dev-shm-usage`·`executablePath`는 올바르게 설정돼 있어, 통상의 가동 환경에서는 문제없이 기동할 수 있는 구성이다.
- **판단**: 「상시 망가져 있다」가 아니라 「콜드 스타트·고부하·메모리 압박 시에 확률적으로 실패할 수 있다」는 구조. 다만 재시도가 없으므로 실패했을 때 자가 복구할 수 없다는 점은 설계상의 약점으로 존재한다.

### 4.4 PR #4167 / #4176과의 접점(확인 결과)

PR #4167의 변경 파일(5건)은 아래와 같으며, `pdf-export`·`report-pdf-generator`·`ats1/file-upload` 중 어느 것도 건드리지 않았다.

- `src/app/(ats)/ats2/route.ts`
- `src/components/contents/loginless-entry/loginless-entry.tsx`(ats1 loginless session의 엔드포인트 상수 추가만)
- `src/app/api/ats/ats2/loginless/session/route.ts`(신규)
- `src/app/(ats)/ats2/__tests__/route.test.ts`(신규)
- `src/app/api/ats/ats2/loginless/session/__tests__/route.test.ts`(신규)

git log로 `src/services/ats/report-pdf-generator.service.ts`와 `src/app/api/pdf-export/[company]/route.ts`의 최근 변경을 확인해도 PR #4167의 커밋(`00b18fa47`)은 포함되지 않는다. PR #4176(revert)도 마찬가지다(변경은 모두 `.claude/` 문서뿐).

**결론: PR #4167 / #4176은 이번 인시던트(Chrome 기동 타임아웃)의 경로를 건드리지 않았다. 본 건의 요인이 아니다.**

### 4.5 수정 방침 후보(최소 diff로 / 구현은 하지 않고 방침만 제시)

#### 후보 A: `puppeteer.launch()`에 `timeout`을 명시 지정해 연장(최소 diff)

- **대상**: `src/services/ats/report-pdf-generator.service.ts`의 `getBrowser()` L40
- **내용**: `puppeteer.launch({ ..., timeout: 60000 })`처럼 `timeout`을 60000ms 이상으로 연장한다
- **효과**: 콜드 스타트 시의 지연을 흡수할 수 있다
- **한계**: 근본적인 타임아웃 원인(메모리 부족·Cloud Run 콜드 스타트)은 해소되지 않는다. 지연이 60초를 넘으면 재발한다

#### 후보 B: PDF 생성 호출(`fetch(pdfUrl)`)에 재시도 추가

- **대상**: `src/services/ats/ats1/file-upload.ts` L99-107
- **내용**: `fetch(pdfUrl)`을 `ATS1_CONSTANTS.MAX_RETRIES`(현재 3)와 같은 방식의 재시도 루프로 변경한다
- **효과**: 일과성 Chrome 기동 타임아웃에 대해 자가 복구할 수 있게 된다
- **유의점**: 재시도 1회당 최대 30초가 걸리므로 3회 재시도하면 최대 90초의 대기가 발생한다. Cloud Run의 요청 타임아웃(기본 60초) 안에 들어오는지 확인해야 한다

#### 후보 C: `getBrowser()`의 `args`에 `--single-process` 추가

- **대상**: `src/services/ats/report-pdf-generator.service.ts` L44
- **내용**: `'--single-process'`를 args에 추가한다
- **효과**: 프로세스 기동 오버헤드를 줄여, 메모리 제약이 있는 환경에서 기동 성공률이 올라갈 가능성이 있다
- **유의점**: `--single-process`는 크래시 시 모든 페이지가 영향을 받는 트레이드오프가 있다. PDF 생성은 1페이지뿐이므로 영향은 제한적

#### 후보 D: Cloud Run의 메모리 할당 증가(인프라 설정 변경)

- **대상**: Cloud Run 서비스 `web-entry-interview-production`의 메모리 설정(Cloud Console 또는 `cloudbuild/web.yaml`에 `--memory` 추가)
- **내용**: 현재 할당 메모리가 부족한 경우 2 GiB 이상으로 늘린다
- **효과**: Chrome 프로세스의 OOM kill을 방지할 수 있다
- **유의점**: 현재 메모리 설정값은 코드상에서 확인할 수 없으므로, Cloud Console에서 실제 값을 확인한 뒤 판단해야 한다

#### 후보 E: pdf-export route의 탭 루프를 「첫 탭 실패 시 즉시 500」에서 「모든 탭 시도 후 집계」로 변경

- **대상**: `src/app/api/pdf-export/[company]/route.ts` L47-65
- **내용**: 현재 `for` 루프 안에서 catch하면 즉시 500을 반환하는 구현을, 모든 탭을 시도한 뒤 성공/실패를 집계해 반환하도록 변경한다
- **효과**: 특정 탭만 PDF 생성에 실패한 경우 다른 탭의 결과를 살릴 수 있다
- **한계**: 이번에는 `recruiter`(첫 번째 탭)의 Chrome 기동 자체가 실패했으므로, 이것만으로는 근본 해소가 되지 않는다

#### 권장 우선순위(코드 조사 소견 기준)

일과성 Chrome 기동 지연에 가장 즉효성이 있는 것은 **후보 B(PDF 생성 재시도) + 후보 A(launch timeout 연장)** 조합이다. 후보 D(메모리 증가)는 Cloud Console에서 현재 값을 확인한 뒤 판단한다. 후보 E는 병행해서 대응할 수 있는 견고화다.

---

## 5. 타임라인(Phase 4: 추가 로그 수집 — 가설 검증)

### 5.1 참조한 로그 소스

- **증상 카테고리**: 서버 에러(Chrome 기동 타임아웃 일과성 vs 상시 / 동시 요청 / 콜드 스타트 / 크래시 흔적)
- **취득 카테고리 / 환경**: `web` / `app2-entry-prod`(service: `web-entry-interview-production`)
- **조사 포인트**: (1) 실패 인스턴스의 기동 시점 (2) pdf-upload 동시 요청 유무 (3) 실패 직전 크래시 흔적 (4) 재시도 성공 로그

### 5.2 사용한 쿼리

```bash
# JST 11:45~12:10의 넓은 창(1000건 상한 도달 → 11:45~11:51만 커버)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-06-02T11:45:00+09:00" "2026-06-02T12:10:00+09:00"

# JST 11:55~12:10으로 시간 범위를 좁혀 다시 취득(688건, 인시던트 시각을 완전히 커버)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-06-02T11:55:00+09:00" "2026-06-02T12:10:00+09:00"
```

### 5.3 원본 로그 파일(무가공)

- [신규 취득: 2건]
- `/Users/dev2/work/app1-frontend-4/.claude/logs/20260602152153_app2-entry-prod_web.json`(1000건 / JST 11:45:02~11:51:37)
- `/Users/dev2/work/app1-frontend-4/.claude/logs/20260602152221_app2-entry-prod_web.json`(688건 / JST 11:55:06~12:09:45)

※ 원본 로그는 `.claude/logs/` 아래에 JSON으로 저장. 아래 §5.4는 관련 엔트리만 추출·정리한 것이다. 다른 관점으로 다시 추출할 때는 원본 로그를 다시 참조할 것(재취득 불필요).

### 5.4 추출 타임라인(본 인시던트 관련 엔트리만)

**추출 기준**:
- 실패 인스턴스 `...d6696acca786`의 전체 엔트리 + ats1/pdf-export 관련 전체 인스턴스 엔트리
- JST 11:45~12:10 전 범위(실패 인스턴스의 가동 시작 확인도 포함)
- 제외한 노이즈: 헬스 체크·정적 파일(`.woff2`, `.js`)·무관한 사용자의 일반 요청

**건수**: 원본 로그 1688건 → 추출 40건(타임라인에 기재하는 관련 이벤트)

| 시각 (JST) | 소스 | 심각도 | 이벤트 | 비고 |
|---|---|---|---|---|
| 11:45:02.247 | BE(web) | INFO | 실패 인스턴스 `...acca786`의 첫 로그 엔트리(`POST /api/action-logs 200`) | 이 인스턴스는 **11:45 이전부터 가동**하고 있었다(로그 창 시작점에 곧바로 엔트리가 존재). 콜드 스타트 직후가 아니라 웜 인스턴스 |
| 11:55:06.966 | BE(web) | INFO | 실패 인스턴스의 11:55 창 내 첫 엔트리(`POST /api/action-logs 200`, company2 session 45db240c의 interview 화면이 referer) | company2 면접 세션 중의 트래픽 |
| 11:58:22.437 | BE(web) | INFO | `PATCH /api/interview-sessions/ce664495-f4c1-431b-aa8f-578d8e2789df 200` / `POST .../interview-reports/submission-state 200` | 면접 종료·리포트 submission-state 갱신 |
| 11:58:22.599~ | BE(web) | INFO | `POST /api/ai-backend/api/feedback_report/generate/` / `interview_summary/` / `quality-monitor/quality/` / `concatenate_videos/` 4건이 **동시 병행**으로 308 → 200 응답(60.19s / 10.34s / 7.68s / 53.87s) | 면접 종료 직후의 백그라운드 비동기 처리군. 이 동안 인스턴스는 busy |
| 11:58:27.448 | BE(web) | INFO | `GET /interview-results/custom/company2/45db240c-... 200` | 조작자가 interview-results 화면으로 이동 |
| 11:59:16.216 | BE(web) | INFO | `GET /interview-results/custom/company2/45db240c-... 200` | interview-results 재접속(브라우저 뒤로 가기?) |
| 11:59:27.088 | BE(web) | INFO | `GET /feedback-report/custom/company2/45db240c-... 200` | feedback-report 화면 이동 |
| 11:59:40.766 | BE(web) | INFO | `GET /company-report/custom/company2/45db240c-... 200`(172ms) | company-report 화면을 연다. §3.3의 action-log 11:59:41과 일치 |
| 11:59:41.061 | FE(action-log) | INFO | `page-transition → /company-report/custom/company2/45db240c-...`(기존 §3.3의 엔트리) | atas_integration=ats1 확인 완료 |
| **11:59:42.217 (추산)** | BE(web) | — | **`POST /api/ats/ats1/pdf-upload` 요청 수신 추산 시각**(응답 12:00:13.322, latency=31.104885306s에서 역산) | 로그에 직접적인 「수신」 엔트리는 존재하지 않는다(Cloud Run은 응답 완료 시에 HTTP 로그를 출력하기 때문) |
| **11:59:42.071** | BE(audit) | INFO | `cloudaudit.googleapis.com/data_access`: `dev1@company1.jp`가 `run.services.get`(`web-entry-interview-production`)을 실행 | pdf-upload 요청 수신 추산과 **거의 같은 시각**(71ms 차이)의 GCP 관리 조작. 조사를 위한 Cloud Console 접근으로 추정 |
| 11:59:42.393 | BE(audit) | INFO | 같은 `run.services.get` 2번째(`dev1@company1.jp`) | 위와 동일 |
| 12:00:11.848 | BE(web) | INFO | `PUT .../interview-reports/submission-state 200`(56ms) | submission-state가 「제출 완료」로 갱신됨 |
| 12:00:11.936 | BE(web) | INFO | `POST /api/ats/ats1/webhook 200`(1.347s) | ATS1 webhook 전송 성공 |
| 12:00:13.322 | BE(web) | ERROR | **`POST /api/ats/ats1/pdf-upload 500`(31.105s)** | pdf-upload 요청의 HTTP 응답 로그. latency=31.105s는 거의 Chrome launch timeout(30s) + 약간의 처리 시간 |
| 12:00:44.417 | BE(web/pdf-export) | DEFAULT | `Failed to generate PDF for tab recruiter: TimeoutError: Timed out after 30000 ms while waiting for the WS endpoint URL to appear in stdout!`(기존 §3.3의 엔트리) | Chrome 기동 30초 타임아웃 발생(stderr). `ChromeLauncher.launch → getBrowser → createPage → generatePdfFromUrl` |
| 12:00:44.426 | BE(web/ats1) | ERROR | `ATS1 PDF upload failed`(기존 §3.3의 엔트리) | pdf-upload route의 구조화 에러 로그 |
| 12:00:44.517 | BE(web) | INFO | `GET /api/feedback-reports/.../jobs/... 200` / `GET /api/users/.../interview-sessions 200` | 500 반환 후의 페이지 재렌더링(company-report 화면이 결과를 취득) |
| 12:00:47.900 | BE(web) | WARNING | `GET /api/ats/ats1/pdf-upload 405`(5.86ms) | GET 메서드로 호출됨(POST만 받는 라우트로의 잘못된 요청, 브라우저의 프리플라이트 등으로 추정) |
| 12:00:48.188 | BE(web) | WARNING | `GET /api/ats/ats1/pdf-upload 405`(5.60ms) | 위와 동일, 2번째 |
| 12:08:11.654 | BE(web) | INFO | 실패 인스턴스 `...acca786`의 마지막 로그 엔트리 | 인스턴스는 12:08까지 가동 지속(타임아웃이나 크래시에 의한 강제 종료가 아닌 정상 종료) |

### 5.5 검증 항목에 대한 답(사실만)

#### 검증 1: 실패 시각을 처리한 인스턴스의 기동 시점(콜드 스타트 직후인가)

- **인스턴스**: `0007b734d9f3af13...d6696acca786`(실패 인스턴스)
- **로그 창 내의 첫 엔트리**: JST 11:45:02(JST 11:45~11:51의 1000건 로그 맨 앞)
- **판정**: 이 인스턴스는 **11:45 이전부터 가동하던 웜 인스턴스**다. 로그 창 시작인 11:45 시점에도 곧바로 요청을 처리 중이었으며, 콜드 스타트를 나타내는 엔트리(`Starting`/`Default STARTUP`/`STARTUP` 등)는 취득한 전체 로그에서 **발견되지 않았다**.
- **보충**: JST 11:55~12:08의 649개 엔트리 전부가 이 인스턴스이며, 면접 세션·리포트 처리·여러 사용자의 요청을 계속 처리하고 있다.

#### 검증 2: pdf-upload 처리 중에 같은 인스턴스에서 pdf-export나 ats1의 동시 요청이 있었는가

- **pdf-upload 요청 존재 기간**: JST 11:59:42.217(추산)~12:00:13.322
- **같은 기간의 pdf-export HTTP 요청**: **0건**(`/api/pdf-export/[company]`에 대한 HTTP 엔트리는 로그 창 전체에서 발견되지 않았다)
- **이유**: `/api/pdf-export/[company]`는 `pdf-upload` route에서의 **내부 Server-to-Server fetch 호출**이며, Cloud Run의 HTTP 액세스 로그로 외부에서 기록되는 구조가 아니다. Cloud Run 내부 통신(같은 인스턴스 안의 루프백)으로 로그에 나타나지 않는다.
- **같은 기간의 다른 pdf-upload 요청**: **0건**(같은 인스턴스·다른 인스턴스를 포함해 동시 병행한 pdf-upload 요청은 확인되지 않았다)
- **결론**: 동시 요청에 의한 레이스 컨디션의 증거는 **로그에서 확인할 수 없었다**.

#### 검증 3: 실패 직전 Chrome 크래시·비정상 종료의 흔적

- **검색 대상**: `SingletonLock` / `ProtocolError` / `Target closed` / `Browser closed` / `Navigation failed` / `ECONNREFUSED` / `EAGAIN` / `OOM` / `Cannot allocate memory` / `SIGKILL` / `killed` / `memory`
- **실패 인스턴스(11:45~12:00:44)의 전체 엔트리를 검색한 결과**: **발견되지 않았다**
- **직전 활동**: 11:58:22~11:58:22에 `feedback_report/generate`(60.19s)·`concatenate_videos`(53.87s)가 병행 실행 중이었고, pdf-upload 요청 수신 추산 시각(11:59:42) 시점에 이 처리들이 완료됐는지는 latency로 확인할 수 있다(60.19s → 11:58:22 + 60s = 11:59:22에 완료. concatenate_videos는 53.87s → 11:59:16에 완료).
- **보충**: `feedback_report/generate`는 12:00:13 응답에 대해 `60.19s`의 지연 시간을 보이며, pdf-upload 요청(11:59:42 추산) 시작 시점에는 앞선 무거운 병행 처리군이 **이미 완료돼 있었다**.

#### 검증 4: 재시도에 의한 성공 로그 유무

- **로그 창(JST 11:55~12:10) 내의 성공 로그**: `/api/ats/ats1/pdf-upload 200` 엔트리는 **발견되지 않았다**
- **같은 창 내의 ats1 관련 전체 요청**: `ats1/webhook 200`(12:00:11), `ats1/pdf-upload 500`(12:00:13), `ats1/pdf-upload 405 ×2`(12:00:47~48)의 총 4건뿐
- **현재 로그 창(~12:10)에서는 확인할 수 없다**: 보고자의 재시도가 12:10 이후에 이루어졌다면 취득한 로그 범위 밖이 된다. 12:10 이후의 취득은 미실시.

### 5.6 Gantt 차트(면접 완료~실패까지)

```mermaid
gantt
    title 인시던트 타임라인 (JST 2026-06-02)
    dateFormat HH:mm:ss
    axisFormat %H:%M:%S

    section 면접 후처리(병행)
    feedback_report/generate (60.19s) : 115822, 60s
    concatenate_videos (53.87s)       : 115822, 54s
    interview_summary (10.34s)        : 115822, 11s
    quality-monitor/quality (7.68s)   : 115822, 8s

    section 사용자 조작
    interview-results 표시     : milestone, 115827, 0s
    feedback-report 표시       : milestone, 115927, 0s
    company-report 표시        : milestone, 115940, 0s
    submission-state PUT 200   : milestone, 120011, 0s
    ats1/webhook POST 200     : milestone, 120011, 0s

    section pdf-upload (31.10s 실패)
    POST /api/ats/ats1/pdf-upload : crit, 115942, 31s

    section Chrome 기동(30s 타임아웃)
    puppeteer.launch() timeout : crit, 115942, 30s
```

## 6. 근본 원인 결론(systematic-debugging 적용 후)

### 6.1 트리거(환경적·일과성)
- 실패는 **웜 상태의 web 인스턴스에서 첫 Chrome cold-launch가 30초(puppeteer-core의 launch 기본 timeout) 안에 끝나지 못한** 것이다. 재시도(company2·QA env company39)에서는 성공 → 일과성으로 확정.
- 콜드 스타트가 아니다 / 명시적인 crash·SingletonLock·OOM 로그는 web 인스턴스에 없다. `feedback_report/generate`·`concatenate_videos`는 **백엔드(api) 서비스**의 처리이며 web 인스턴스와 메모리를 공유하지 않는다(전제에서 제외).
- 로그만으로는 이 순간의 CPU/메모리 고갈을 직접 단정할 수 없다(메트릭 미취득). 트리거 자체는 「타이밍에 의존하는 일시적인 Chrome 기동 지연」이며, 단일한 결정적 코드 결함이 아니다.

### 6.2 진짜 문제(코드 수준·수정 대상)
트리거는 일과성이지만, **시스템에 그 일과성에 대한 내성이 전혀 없다**는 점이 본질적인 버그다:

1. **PDF 생성에 재시도가 없다** — ATS1 업로드(`uploadPdfFile`)는 `MAX_RETRIES:3`을 갖고 있는데, 그 상류인 PDF 생성(`fetch(pdfUrl)` → `puppeteer.launch`)은 단발이며 실패하면 즉시 종료(`file-upload.ts:99-107` / `pdf-export/[company]/route.ts:47-65`). 재시도 메커니즘이 비대칭.
2. **launch timeout이 기본값 30초·`protocolTimeout` 미조정**(`report-pdf-generator.service.ts:40-54`). 일시적인 기동 지연을 흡수할 수 없다.
3. **check-then-act 레이스 + 고정 공유 `userDataDir:'/tmp/chrome'`**(같은 파일 30-57행). concurrency=10인 web에서 동시 실행되거나 이전 프로세스의 잠금이 남아 있으면 프로파일 충돌 → WS endpoint 미출력 행(hang)의 잠재 요인.
4. **browser alive 체크 없음** — crash 후 dead 상태의 `this.browser`를 재사용하는 별개 계통의 취약성.
5. **아키텍처상의 코드 스멜** — 사용자용 2vCPU/2Gi·concurrency=10의 web 인스턴스에서 무거운 Chrome 렌더링을 함께 실행한다. 그 결과 「PDF는 미연동인데 리포트는 제출 완료」 + 범용 에러 문구만 보이는 UX가 된다.

### 6.3 PR #4167 / #4176과의 관계
무관(확정). 두 PR은 ats2 loginless 경로만 다루며, `pdf-export`/`report-pdf-generator`/`ats1/file-upload`에는 변경이 미치지 않는다. company2가 loginless라 해도 실패는 Chrome 프로세스 기동 단계(인증·페이지 렌더링보다 앞)에서 발생하므로 loginless화는 원인이 될 수 없다. **#4176의 revert는 본 건의 대처가 되지 않는다.**

### 6.4 수정 방침(안)
- **최소(핵심안)**: ① PDF 생성에 재시도 추가(ATS1 업로드와 대칭화) ② `puppeteer.launch`의 `timeout` 연장 + `protocolTimeout` 설정
- **견고화**: ③ `userDataDir`를 launch마다 고유 디렉터리로(또는 폐지) ④ getBrowser의 레이스 가드(launch 중인 Promise 공유) + browser.connected 체크
- **인프라/설계(별도 PR 검토)**: web 인스턴스의 메모리 증설, 또는 PDF 생성 전용 서비스 분리
- **UX**: PDF 생성 실패 시 사용자에게 명시(API가 `data.error`를 반환 / 프런트가 구체적인 메시지를 표시)
