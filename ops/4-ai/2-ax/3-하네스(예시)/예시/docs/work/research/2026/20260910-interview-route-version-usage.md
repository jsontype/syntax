# 면접 루트 버전(v0 / v2 / v3) 이용 실태 조사

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 완료

## 이 파일의 역할

버전 디렉터리(`/v0` `/v2` `/v3`)를 삭제할 수 있는지 판단하기 위한, 이용 기업·경로·실트래픽에 관한 사실.

- 하류: [`discussion/2026/20260908-interview-route-design.md`](../../discussion/2026/20260908-interview-route-design.md)
- 관련: [`research/2026/20260908-interview-route-version-matrix.md`](docs/work/research/2026/20260908-interview-route-version-matrix.md)(코드 측의 루트 × 버전 대응), PR #5405

## 목적과 범위

「어느 기업·어느 모집이 `/v0` `/v2` `/v3` 루트를 사용하는가」를 실데이터로 확정한다.
대상은 production(entry-interview / service1 / service2)과 development.
코드 측의 루트 구성·컴포넌트 실체는 대상 외(위의 매트릭스를 참조).

조사 시점: 2026-09-10 / `main` = `348b35cf8`
조작 범위: SELECT / describe / list만.

## 결론

- **버전이 정해지는 경로는 3계통이다**(`jobs.interview_url` / `job_route_urls.url` / FE의 config 파일). `jobs.interview_url`만 보면 운영의 v2 이용 기업 13개사 중 1개사밖에 잡히지 않는다.
- **`/v3`는 service1 전용**. DB에는 전체 환경을 통틀어 dev의 1행밖에 없고, service1의 전체 30문항이 `questions.config.ts`에서 `/v3/interview/focused/...`를 직접 가리킨다. entry-interview 운영에서는 2025-11 이후 1건도 사용되지 않았다.
- **`/v2/interview/*`는 실제 고객사 7곳이 사용 중**. 다만 모두 `custom` / `ap/custom` 형식이고 `promptVersion`은 기업 코드다(`/v2/interview/trial`을 쓰는 것은 company1 사내 12개 모집뿐).
- **`/v0`은 사실상 미사용**. 운영의 실제 접속은 2026-09-04의 하루·4 req뿐이고, 실제 고객사는 company3의 1개 모집뿐이다.
- **`/v2/feedback-report/*`는 `/v2/interview/*`와 별개**이며, service1이 41일 연속으로 사용하고 있다(452 req).
- **`selected`는 관측 범위(2026-07-28 이후)에서 QA뿐이다**(service2의 10세션 / 2일, entry·service1은 0건). 실제 지원자의 이용은 없다(§11).
- **3개 배포 단위 모두에서 버전 없는(v1) 면접 화면과 versioned 면접 화면이 같은 기간에 병용되고 있다**(§7). entry는 versioned가 2.1%, service1은 모의 면접 v1과 본편 질문 v3, service2는 6,223 req : 19 req.
- **ai-backend의 버전은 씬·섹션 단위로 군데군데 비어 있고**, 존재하지 않는 버전을 요청하면 500이 된다(§8). `selected`는 v2만, `tutorial` / `trial_part_time`은 v1만 있고, `self_perception`은 v3가 없다.

## 사실

### 1. 버전이 정해지는 경로는 3계통

| # | 출처 | 종별 | 운영의 versioned 해당 수 |
| --- | --- | --- | --- |
| 1 | `jobs.interview_url` | DB(모집 단위) | `/v0` 4행 / `/v2` 12행 / `/v3` 0행 |
| 2 | `job_route_urls.url` | DB(채용 플로의 스텝 단위) | `/v2` 34행(13개사) |
| 3 | FE의 config 파일(코드 안) | 리포지토리 | 아래 4개 파일 |

계통 3의 실체:

- `src/configs/service1/configs/questions.config.ts` — url 30건 모두 `/v3/interview/focused/...`(service1의 전체 질문 동선)
- `src/configs/interview-forms/configs/company2-ap-interview-v1.config.ts:8` — `completionUrl: '/v2/interview/ap/custom/company2-ap_v2'`
- `src/configs/interview-forms/configs/company2-ap-interview-v2.config.ts:8` — 위와 같음
- `src/configs/applicant-summary/configs/company6-case-interview-solution.config.ts:10` — `redirectUrl: '/v2/interview/custom/company6-solution_v2'`

계통 1의 해석 순서는 `src/libs/interview-config.ts:21`의 Cookie(쿼리에서 유래)→ Job(DB)→ Env(`NEXT_PUBLIC_INTERVIEW_URL`)→ Default.
`job_route_url_masters`에 versioned URL은 없어 **신규 모집에서 v2가 다시 생기는 일은 없다**(기존 행의 이전만으로 충분하다).

### 2. production / entry-interview의 DB 집계

`jobs` 504행 / `job_route_urls` 592행. 생존 행 = `jobs.is_active AND NOT jobs.deleted`(`job_route_urls`는 추가로 `NOT deleted`).

| source | bucket | 행 수 | 생존 행 | 기업 수 |
| --- | --- | --- | --- | --- |
| `jobs.interview_url` | NULL(env / default로) | 168 | 101 | 56 |
| `jobs.interview_url` | 버전 없음 | 320 | 278 | 147 |
| `jobs.interview_url` | `/v0/` | 4 | 4 | 2 |
| `jobs.interview_url` | `/v2/` | 12 | 12 | 1 |
| `jobs.interview_url` | `/v3/` | 0 | 0 | 0 |
| `job_route_urls.url` | 버전 없음 | 558 | 297 | 25 |
| `job_route_urls.url` | `/v2/` | 34 | 20 | 13 |
| `job_route_urls.url` | `/v0/` `/v3/` | 0 | 0 | 0 |

`jobs.interview_url`이 versioned인 16건의 내역:

| company_code | job_code | interview_url | 구분 |
| --- | --- | --- | --- |
| company3 | `company3-171cb6ab-…` | `/v0/interview/custom/company3?stt=1` | **실제 고객사** |
| company1 | `company1-3389e938-…` / `5b3748ed-…` / `company1-performance` | `/v0/interview/trial` | 사내 ×3 |
| company1 | `24c8bc46-…` / `72aa3b81-…` / `78763063-…` | `/v2/interview/trial` | 사내 ×3 |
| company1 | `00c7dffe` / `1981ad3a` / `25a211ac` / `27df8900` / `36d9bf5f` / `a4901e0d` / `d51452c3` / `e719cb9e` / `eced9ee3` | `/v2/interview/trial?stt=1` | 사내 ×9 |

`job_route_urls.url`이 `/v2/`인 13개사 중 사내·데모를 제외한 **실제 고객사는 7곳**.
모두 `custom` / `ap/custom` 형식이고 `promptVersion`에는 기업 코드가 들어간다.

| company_code | url |
| --- | --- |
| baito-company12 | `/v2/interview/custom/baito-company12`(모집②③) |
| company48 | `/v2/interview/custom/company48` |
| company2-ap | `/v2/interview/ap/custom/company2-ap_v2`(4개 모집) |
| company9 | `/v2/interview/custom/company9` |
| company42 | `/v2/interview/custom/company42`（job deleted） |
| company43 | `/v2/interview/custom/company43` |
| company44 | `/v2/interview/custom/company44`（job deleted） |

사내·데모 범위: `company1` / `company1-ai-intv` / `company1-ap` / `company1-dev-ia-full` / `company1admin` / `demo-oem`.
company6은 DB에 행이 없고, 계통 3(`company6-case-interview-solution.config.ts`)에서 `/v2/interview/custom/company6-solution_v2`로 들어간다.

### 3. production / service1·service2, development의 DB 집계

service1 / service2의 `jobs` 마스터는 entry-interview 운영과 동일한 내용이다(`dump-master-data`에 의한 동기화).
따라서 company1 사내 행은 3개 환경에 똑같이 존재하지만, 실제 접속은 §4대로 entry-interview뿐이다.

| 환경 | `jobs` `/v0/` | `/v2/` | `/v3/` | `job_route_urls` `/v2/` |
| --- | --- | --- | --- | --- |
| service1 | 4 | 12 | 0 | 2 |
| service2 | 3 | 12 | 0 | 1 |

**service1의 `/v3`는 DB에 전혀 나타나지 않는다**(계통 3에서 유래).

development(`jobs` 399행)에서 versioned인 것은 9건. `/v3/interview/trial`을 DB에서 가리키는 것은
**전체 환경을 통틀어 dev의 `company1-llm-v3`(AI 면접 테스트 (Gemini v3)) 1건뿐**.
나머지는 company3 / company49 / company1의 `/v0/interview/trial`, company2-ap의 `/v2/interview/ap/custom/*`와 `/v2/interview/mobile/ap/trial`, company1의 `company1-llm-v2`.

### 4. 실제 요청 수

`company1-logging-platform-prod.logging_app.run_googleapis_com_requests`(보존은 2026-08-01 이후).
`/interview/*`의 실수치는 SPA의 클라이언트 전환이 서버에 오지 않아 과소 집계되며, 상대 비교용이다.

최근 30일(2026-08-11~09-10):

| service | bucket | requests | 가동 일수 |
| --- | --- | --- | --- |
| web-entry-interview-production | `/interview/*` | 18,586 | 31 |
| web-entry-interview-production | `/v2/interview/*` | 478 | 23 |
| web-entry-interview-production | `/v0/interview/*` | 4 | **1**（09-04） |
| web-entry-interview-production | `/v3/interview/*` | **0** | 0 |
| web-service1-production | `/interview/*` | 1,019 | 31 |
| web-service1-production | `/v2/feedback-report/*` | 331 | 31 |
| web-service1-production | `/v3/interview/*` | 278 | 26 |
| web-service2-production | `/interview/*` | 6,714 | 31 |
| web-service2-production | `/v2/interview/*` | 19 | **1**（09-03） |

루트 패밀리별(2026-08-01~09-10, 41일):

| service | route family | requests | 가동 일수 |
| --- | --- | --- | --- |
| entry-interview | `/v2/interview/trial` | 216 | 21 |
| entry-interview | `/v2/interview/custom` | 120 | 12 |
| entry-interview | `/v2/interview/mobile/ap/custom` | 93 | 12 |
| entry-interview | `/v2/interview/ap/custom` | 83 | 18 |
| entry-interview | `/v2/interview/trial-career` | 6 | 2 |
| entry-interview | `/v0/interview/mobile/custom` | 3 | 1 |
| entry-interview | `/v0/interview/custom` | 1 | 1 |
| service1 | `/v3/interview/focused` | 242 | 34 |
| service1 | `/v3/interview/mobile/focused` | 106 | 18 |
| service1 | `/v2/feedback-report/{uuid}` | 452 | 41 |
| service2 | `/v2/interview/selected` | 13 | 1 |
| service2 | `/v2/interview/mobile/selected` | 6 | 1 |

v2의 실제 고객사 경로 내역(entry-interview): `ap/custom/company2-ap_v2` 55 req / 18일,
`mobile/ap/custom/company2-ap_v2` 32 req / 12일, `custom/company6-solution_v2` 20 req / 4일(09-03~09-09),
`custom/company48` 12 req / 4일(08-13~08-20), 나머지는 사내.

v3의 내역(service1): `gakuchika` 70 / `mobile/gakuchika` 21 / `strength` 19 / `core_values` 12 /
`mobile/strength` 12 / `mobile/core_values` 12 / `weakness` 7 / `self_pr` 6 / `job_expectation` 5 외.

### 5. 장기 이력(action-log)

`app2_entry_interview_action_logs`의 page-transition 이벤트(2025-11 이후):

| month | `/v0` | `/v2` | `/v3` | 버전 없음 |
| --- | --- | --- | --- | --- |
| 2026-06 | 67 | 37,555 | **0** | 2,624,447 |
| 2026-07 | **0** | 33,158 | **0** | 1,558,817 |
| 2026-08 | **0** | 20,394 | **0** | 2,430,385 |
| 2026-09(10일 시점) | 31 | 20,083 | **0** | 377,029 |

- **`/v3`는 entry-interview 운영에서 2025-11 이후 1건도 없다**
- `/v0`은 2026-07·08이 0건. 2026-09의 31건은 company3의 09-04(하루)뿐
- dev에서도 `/v3`의 마지막 이용은 2026-03(103건)이고 이후 0
- staging은 최근 60일간 versioned 루트로의 요청이 0건

### 6. 배포 단위와 버전 env의 현황

가동 중인 배포 단위는 6개(1 GCP 프로젝트 = 1 Cloud Run web 서비스 = 1 Cloud Build trigger).
service3 / service4는 Terraform 전체 주석 처리 + 프로젝트 삭제 완료로 폐지.

| 계통 | 환경 | Cloud Run | trigger 브랜치 | `_NEXT_PUBLIC_STT_VER` | `_NEXT_PUBLIC_TTS_VER` |
| --- | --- | --- | --- | --- | --- |
| entry | development | web-app2-development | `release/20260929` | v2 | 미설정 |
| entry | staging | web-app2-staging | `main` | v2 | 미설정 |
| entry | production | web-entry-interview-production | `live_production_entry_interview` | v2 | 미설정 |
| service1 | production | web-service1-production | `live_production_service1` | 미설정 | 미설정 |
| service2 | production | web-service2-production | `live_production_service2` | v1 | v2-streaming |
| service2 | stg | web-service2-stg | `live_stg_service2` | v2 | v2-streaming |

`_NEXT_PUBLIC_FEEDBACK_REPORT_PROMPT_VERSION`은 6개 단위 모두 `v1`.
LB의 `host_rules`는 `app.<domain>` 1개 호스트뿐이고, **기업별 호스트·경로·backend·Cloud Armor 정책은 1건도 없다**
(`app2-gcp-infra/environments/production-entry-interview/main.tf:1381-1402`). 기업 식별은 실행 시 해석뿐이다.

신규 substitution 1개를 추가하려면 1 env당 3개 파일·`main.tf` 4곳(cloudbuild trigger / run-frontend / run-job / run-job-seed)이 필요하며,
6개 단위로 합계 18개 파일·24곳. frontend의 `cloudbuild/web.yaml` 참조가 **배포 브랜치에 올라간 뒤**에
apply하지 않으면 strict substitution 에러가 난다(app1 `650135c`의 커밋 메시지에 명기).
Terraform과 gcloud 실물 사이에 drift 없음.

### 7. 배포 단위별 버전 병용 상황

Cloud Run 요청 로그를 면접 화면 루트인지 여부로 분류한 결과(2026-08-01~09-10, 41일).
분류는 `A` = 버전 없는 면접 화면(`/interview/**` 중 `thank-you` / `result`를 제외),
`D` = versioned 면접 화면(`^/v[0-9]+/interview/`).

| 배포 단위 | A: 버전 없음(v1) | D: versioned | 병용 |
| --- | --- | --- | --- |
| web-entry-interview-production | 24,754 req / 41일 | 522 req / 26일(`/v2` `/v0`) | v1 + v2 + v0 |
| web-service1-production | 989 req / 41일 | 348 req / 35일(`/v3`) | v1 + v3 |
| web-service2-production | 6,223 req / 41일 | 19 req / **1일**(`/v2`) | v1 + v2 |

**3개 배포 단위 모두에서 버전 없는(v1) 면접 화면과 versioned 면접 화면이 같은 기간에 병용되고 있다.**

service1의 `/interview/*` 전체 5개 경로:
`thank-you/{uuid}` 565 req(비면접)/ `trial` 443 / `trial/{uuid}` 312 / `mobile/trial` 126 / `mobile/trial/{uuid}` 108.
→ **service1은 버전 없는 `trial`(모의 면접)을 41일 연속 사용하면서 `/v3/interview/focused/*`도 가동하고 있다.**

service2의 `/interview/*` 전체 10개 경로(주요):
`thank-you/service2/{uuid}` 2,599(비면접)/ `trial` 1,788 / `mobile/trial` 932 / `mobile/trial/{uuid}` 872 /
`trial/{uuid}` 830 / `focused/self_pr` 691 / `mobile/focused/self_pr` 425 / `mobile/focused/self_pr/{uuid}` 419 / `focused/self_pr/{uuid}` 266。
→ **버전 없는 면접 화면이 6,223 req인 데 비해 `/v2/interview/selected`는 19 req / 1일(09-03). 비율은 6,223 : 19.**

entry-interview의 내역(route family): `/interview/custom` 10,544 / `/interview/mobile/custom` 5,722 /
`/interview/trial` 4,024 / `/interview/tutorial` 3,764 / `/interview/trial-career` 174 외.
versioned는 전체의 2.1%. `/interview/en/trial` `/interview/trial-applicant` `/interview/focused/*`는 41일간 접속 0건.

### 8. ai-backend의 버전은 씬·섹션 단위로 군데군데 비어 있다

버전의 진실 공급원은 `app1-ai-backend`의 `app/yaml/interviews/<scene>/config.v<N>.yaml`과
`app/yaml/sections/<section>/config.v<N>.yaml`. **존재하지 않는 버전을 요청하면 `FileNotFoundError`로 500이 된다**
(`app/utils/yaml_loader/main.py:25-29`의 `check_file_exists`가 raise하고,
`interview_config_resolver.py:419` / `interview_context.py:73` / `interview_acknowledgement.py:137`의 호출 측에 catch가 없다).

씬(전체 73)의 버전 커버리지:

| 대상 | 버전 |
| --- | --- |
| `trial` | v1 / v2 / v3 / v4 |
| `trial_changing` | v1 / v2 |
| `trial_part_time` / `trial_applicant` / `trial_en` / `tutorial` | **v1만** |
| `presentation` | v1 / v4 |
| **`selected`** | **v2만** |
| `self_pr` / `gakuchika` / `strength` / `core_values` / `weakness` 외 service1의 질문 씬 | v1 / v2 / v3 / v4 |
| **`self_perception`** | **v1 / v4(v3 없음)** |

- v1을 가진 씬은 73개 중 54개, v4를 가진 씬도 54개. **어느 버전도 전체 씬을 덮지 못한다**
- 섹션(전체 150)은 더 성기며, v1 = 95 / v2 = 55 / v3 = 51 / v4 = 59
- `selected` 씬은 `_build_selected_options`가 `prompt_version`을 각 섹션으로 전파하므로(`interview_config_resolver.py:432-449`), `selected`를 다른 버전으로 동작시키려면 대상 섹션 측의 같은 버전 yaml도 필요

**`self_perception`은 `questions.config.ts`가 `/v3/interview/focused/self_perception`을 가리키는데 `config.v3.yaml`이 없다**
(env화와는 독립된 기존 부정합. 실제 접속 유무는 미확인).

### 9. 각 버전의 LLM과 v4의 커버리지

`config.v<N>.yaml`의 `model_name`에서 확정한 버전과 LLM의 대응.

| 버전 | `model_name` | 비고 |
| --- | --- | --- |
| v1 | (4o-mini 계열) | ai-backend의 기본값(`app/core/settings.py:77`의 `PROMPT_VERSION: str = "v1"`) |
| v2 | Gemini 2.5 Flash | |
| v3 | `gemini-3-flash-preview-genai-oidc` | |
| v4 | `gemini-3.5-flash-lite-genai-oidc` | `thinking_level: minimal`을 병기. **flash보다 가벼운 티어** |

**v4는 frontend에서 한 번도 전달된 적이 없다.** `promptVersion`에 `v4`를 넘기는 루트는 존재하지 않고
(각 page의 리터럴은 v1 / v2 / v3뿐), `src` 안의 `'v4'`는 GCS 서명 URL의 버전
(`src/app/api/interview-sessions/[sessionId]/video-url/route.ts:51`)이라 무관하다.
ai-backend 측도 `'v4'` 참조는 `gcs_utils.py:341`의 서명 URL뿐이다.

배포 단위별 v4 커버리지:

| 배포 단위 | 사용하는 씬 | v4의 상황 |
| --- | --- | --- |
| service1 | `trial` + 질문 30개 씬 | **31/31 완비**(추가 불필요) |
| service2 | `trial` / `self_pr` / `selected` | `trial` `self_pr`은 v4 있음. **`selected`만 v4가 없음**(`interviews/selected/`는 v2만) |
| entry | `trial` / `tutorial` / `trial_changing` / `trial_part_time` / `trial_applicant` / `trial_en` / `presentation` | `trial`과 `presentation`만 v4 있음. **나머지 5개 씬에 v4가 없음** |

`selected` 씬이 전파하는 대상 섹션(`SELECTED_AVAILABLE_SECTIONS`, 29건)은
**v1 / v2 / v3 / v4 모두 누락 0건**(`app/types/interview_sections.py:232`).
따라서 service2를 v4로 만들기 위해 필요한 추가는 `app/yaml/interviews/selected/config.v4.yaml` **1개 파일뿐**이다.

### 10. `/try/` 아래는 운영에서 사실상 미사용

`/try/*`에 대한 실제 요청은 41일간 **전체 service 합계 1건**(entry의 `/try/interview-setup/speaker-check`, 08-25 하루뿐).
`/try/interview/self-pr`과 `/try/interview/mobile/self-pr`은 **service1·service2 모두 0건**.

| service | `/try/*` requests |
| --- | --- |
| web-service1-production | 0 |
| web-service2-production | 0 |
| web-entry-interview-production | 1 |
| web-app2-staging(최근 60일) | 0 |

service2의 자기 PR 동선은 버전 없는 focused뿐이다(`focused/self_pr` 691 + `/{uuid}` 266 + `mobile/focused/self_pr` 425 + `/{uuid}` 419 = **1,801 req / 41일 연속**).

「0건」이 측정 누락이 아니라는 근거:

- **클라이언트 전환(RSC)도 로그에 남는다.** service1의 `/interview/trial` 443건 중 431건이 `?_rsc=` 포함(SPA 내 전환)
- `/try`의 입구는 `redirect`만 하는 Server Component(`force-dynamic`)이므로, 도달하면 반드시 로그에 나온다
- `/try/:path*`는 middleware matcher에 포함되어 있다(`src/middleware.ts:118`)

파생해서 확정된 것:

- **service1 모의 면접의 실제 동선은 `/try`가 아니라 버전 없는 `/interview/trial`**. `/try/interview-setup/*` → `/try/interview/self-pr`이라는 설계상의 플로는 운영에서 사용되지 않는다
- **`/try/feedback-report/*`는 죽은 루트**(0건). 이용자는 `/v2/feedback-report/{uuid}`에 직접 도달하고 있다(452 req / 41일)
- `/try` 아래 12개 페이지 중 `promptVersion` 리터럴을 가진 것은 `self-pr/[sessionId]/page.tsx:44`와 `mobile/self-pr/[sessionId]/page.tsx:42` 2개뿐

### 11. `selected`의 실제 이용 현황

`/v2/interview/selected`를 이전·삭제할 수 있는지 판단할 자료.

**`interview_sessions.scene_type`은 전체 기간을 다루지 않는다.** 이 컬럼은
`prisma/migrations/20260715003101_add_interview_session_scene_type/migration.sql`에서 추가된 것으로,
실데이터의 첫 비 NULL 값은 entry / service2가 2026-07-28, service1이 2026-08-18. 그 이전은 모두 NULL
(entry 23,092행 / service1 10,221행 / service2 28,740행). **말할 수 있는 것은 2026-07-28 이후뿐이다.**

| 환경 | `scene_type = 'selected'` | 기간 |
| --- | --- | --- |
| production entry-interview | **0** | — |
| production service1 | **0** | — |
| production service2 | **10건**(완주 8) | 2026-07-29와 2026-09-03의 이틀뿐 |

service2의 10건 내역: 2026-07-29(사용자 2명 / 5건 / 10:06~12:27), 2026-09-03(사용자 3명 / 5건 / 10:41~14:05).
전건 `ats_integration = 'service2'`, **전건 `job_id`가 NULL**, 메일은 전건 `service2.loginless.com`(사용자 5명).
**2026-07-29 클러스터는 요청 로그 보존 시작(2026-08-01)보다 이전**이므로 §4에서는 관측하지 못했다.

2026-09-03의 실태: `/service2`(303) → `/v2/interview/selected` → 세션 ID가 붙은 페이지로 가는 입장 흐름이 일관되게 성립했고,
**4xx / 5xx는 0건**(200이 14건, 307이 5건 = 모바일 리다이렉트의 정상 동작). PC·모바일 UA가 모두 섞여 있다.
`feedback_reports` 생성률은 9/10으로 `trial` / `self_pr`과 같은 수준이므로 **면접 자체는 정상적으로 완주됐다**.

**2026-07-29와 2026-09-03의 두 클러스터는 모두 QA이다**(제품 쪽 확인, 2026-09-11).
**따라서 관측 범위(2026-07-28 이후)의 `selected` 세션 10건은 모두 QA이며, 실제 지원자의 이용은 없다.**

entry-interview의 action-log(2025-11 이후)에서 `/v2/interview/selected`는
**2026-05-20 하루에 160 이벤트뿐**(기업은 company1뿐, 3개 모집에 각각 사용자 1명, 모바일은 0). 다른 모든 달은 0.

**`/v2/interview/selected`에 도달하는 경로는 DB가 아니라 외부에서 생성한 링크의 쿼리이다.**

```
/service2?interview_scene=selected&interview_url=/v2/interview/selected&sections=…&client_entry_id=…
```

이 값은 해석 순서(Cookie → Job → Env → Default)의 **Cookie 쪽**에 들어가고, setup 화면에서 `pushWithQuery`로
클라이언트 전환한다. `jobs.interview_url` / `job_route_urls.url`에 selected를 가리키는 행이 1건도 없는 것은 이 때문이다
(service2의 모든 selected 세션에서 `job_id`가 NULL인 것도 같은 이유).

**함의**: 구 URL용 `rewrites`를 제거할 조건은 「DB 행의 이전 완료」가 아니라
**「Service2 쪽이 링크 생성을 `/interview/selected`로 전환했음을 확인할 수 있는 것」**이다.

판별 자료로 쓸 수 없었던 것:

- **클라이언트 IP**: `remoteIp`는 전건 `fda3:e722:ac3:cc00:…`(IPv6 ULA = LB 내부 주소). 실제 클라이언트 IP는 이 테이블에 없어 사내 / 사외 판별은 불가
- **메일 도메인**: 로그인리스 입장이라 일률적으로 `service2.loginless.com`. 실제 지원자도 같은 값
- **기업용 리포트 유무**: selected는 `interview_reports`가 0건이지만, **service2는 2026-07-28 이후 모든 scene에서 0건**(`trial` 1,640건 중 0, `self_pr` 642건 중 0). 「리포트 없음 = 테스트」라고는 할 수 없다

### 12. entry의 버전 없는 `/interview/trial`을 쓰는 기업

entry의 배포 단위를 `v4`로 하면 버전이 바뀌는 유일한 실제 트래픽 경로(§9의 env 참조 루트).
요청 로그의 경로 `/interview/trial/{uuid}`에서 UUID를 추출해 `interview_sessions.job_id → jobs.company_code`
로 기업을 해석했다(전건을 이 경로로 해석할 수 있어 `job_applicants` 경유 fallback은 필요 없었다).

`scene_type = 'trial'`인 1,325 세션의 버전별 내역:

| 유래 | 세션 | 기업 수 |
| --- | --- | --- |
| **버전 없는 `/interview/trial`** | **1,208** | **33** |
| `/v2/interview/trial` | 65 | 2(company1 계열) |
| `/v0/interview/trial` | 0 | 0 |
| 로그 보존 범위 밖(2026-08-01 전 생성) | 54 | 14(버전 미특정) |

**91%가 버전 없는 루트에서 왔다.** 실제 이용 기업의 계층별 구분:

| 계층 | 기업 수 |
| --- | --- |
| **최근 30일에 실제로 면접이 진행됨** | **33개사**(실고객 30 / 사내 3) |
| 최근 60일 | 54개사 |
| 최근 90일 | 63개사 |
| 전체 기간(2025-11~) | 80개사(사내·데모 계열 제외 67개사) |
| **설정상 이 루트에 들어올 수 있음(상한)** | **110개사**(살아 있는 모집만 103 / 사내 제외 91) |

세션 수 상위:

| company_code | sessions | finished | 기간 |
| --- | --- | --- | --- |
| **company38** | **844** | 829 | 2026-08-02~09-10 |
| **company96** | **152** | 140 | 2026-08-12~09-11 |
| **company10** | **81** | 71 | 2026-08-06~09-10 |
| company1(사내) | 32 | 19 | 2026-08-04~09-10 |
| company69 | 14 | 12 | 2026-08-05~09-10 |

이하 1~9건이 company12 / company47 / company77 / company78 / company12-newgrad / company70 / company22-crew /
company79 / company48 / company67 / company58 / company80 / company81 / company82 / company71 / company83 / company53 /
company84 / company85 / company86 / company4 / company87 / company88 / company51-sys / company37 / company52.

- **상위 3개사가 1,077 / 1,208 = 89%**, company38 단독으로 70%
- **모바일은 거의 미사용**(33개사 중 company1의 1 세션뿐. §7-4의 `/interview/mobile/trial` 3 req와 정합)

설정 쪽 상한(`jobs`, app2-entry-interview-prod):

| 군 | 모집(전체 / 생존) | 기업(전체 / 생존) |
| --- | --- | --- |
| A: `interview_url`이 버전 없는 `/interview/trial*` | 113 / 95 | 64 / 63 |
| B: `interview_url IS NULL`(env fallback) | 168 / 101 | 56 / 48 |
| **A ∪ B** | **281 / 196** | **110 / 103** |

→ 실제로 움직이는 33개사와의 차이인 **약 70~77개사는 「설정은 있지만 최근 30일은 움직이지 않았다」**.

장기 이력(action-log에는 `company_code`가 실려 있다): 버전 없는 `/interview/trial`은 **2025-11부터 계속 이용**되었고,
2026-07 이후 기업 수가 급증(10~14개사 → 38개사). **최근 30일에 들어오지 않은 실고객도 다수**
(company24 288,257 events~2026-07-29, company34 32,644~2026-05-13, company89, company25, company90, company91,
company92, company41, company93, company30, company39 / company39, company94, company95 외). **채용 사이클에 따라 재개 시 버전의 영향을 받는다.**
action-log의 events는 user-action을 포함하므로 §7-4의 요청 수와는 자릿수가 다르다. 기업 수·모집 수의 지표로 읽는다.

### 13. entry의 모집 개최 기간과 버전 전환을 끼워 넣을 수 있는 시기

§12의 `first_day` / `last_day`는 `interview_sessions`의 `MIN/MAX(created_at)`(`scene_type` 컬럼이 채워지기 시작한
2026-07-28 이후로 끊은 관측 구간 내 값)이며, **모집의 개최 기간이 아니다**. 개최 기간은 `usage_periods`
(`prisma/schema.prisma:185`, `start_date` / `end_date`)에 있다. 아래는 2026-09-11 시점, 살아 있는 모집만.

상위 3개사의 실제 기간:

| company | 모집 | end_date | 상태 |
| --- | --- | --- | --- |
| **company38** | 2026년도 company38 Job Tour(기계·화학공학 계열 / 화학·재료 계열 / 전기전자 계열) | **2026-10-31** | 진행 중 |
| company38 | DX 코스 | 2026-09-13 | 진행 중 |
| **company96** | 2028년도 AI 면접 서비스 | **2026-09-14** | 진행 중 |
| **company10** | 2028년 신입 영업 부문 코스(종합직) | **2026-09-15** | 진행 중 |

- **시작 예정(`start_date > now()`)인 모집은 33개사 모두 0건**
- **`usage_periods` 행이 없는(기간 무제한) 모집은 14건**. 그중 실고객은 company69 / company12-newgrad / company53.
  **company69는 2026-04부터 6개월 연속 가동** 중이어서 기간으로 전환 타이밍을 피할 수 없다
- company10의 또 다른 진행 중 1건(~2026-12-31)은 `/interview/custom/company10_v2`라서 env에 의존하지 않는다

장기 이력(action-log의 page-transition, 기업 × 월):

| company | 2025-12 | 2026-01 | 02 | 03 | 04 | 05 | 06 | 07 | 08 | 09 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **company38** | | | | | | | | 8 | **2,470** | 344 |
| **company96** | | | | | | | | 29 | 90 | **425** |
| company24 | | | | | | | 15 | **858** | — | — |
| company10 | 104 | 24 | | | | | | | 60 | 197 |
| company4 | 3 | 8 | 39 | 24 | | 112 | 33 | 6 | 3 | — |
| company69 | | | | | 30 | 69 | 57 | 9 | 24 | 21 |

- **company38은 2026-07에 시작한 신규 기업**(7월 8건 → 8월 2,470건). 이전부터 써 온 것이 아니다
- **company96는 우상향으로 2026-09가 최다**(29 → 90 → 425) = 전형의 최성수기. 기간도 09-14까지
- company24는 2026-07에 858건을 돌리고 07-29에 종료. **재개 시 버전의 영향을 받는다**

**설정과 실태의 불일치는 실고객에서는 0건.** `end_date` 이후에 돈 trial 세션 5건은 모두 사내(company1 4 / company1admin 1, 종료 1~3일 후).

**모든 회사의 기간이 비는 시기는 존재하지 않는다**(company22-crew 2027-03-31, company4 2029-12-30까지 진행 중). 다만 트래픽 양에는 단차가 있다.

| 시기 | 남아 있는 진행 중 실고객 | 영향 |
| --- | --- | --- |
| ~2026-09-15 | 17개사(company38 / company96 / company10의 성수기가 겹침) | **최악** |
| 2026-09-18~09-30 | 약 10개사(그중 company47 「테스트①②③」·company70 「트라이얼용」·company51-sys 「트라이얼용」·company52 「트라이얼(ES 없음)」은 명칭으로 보아 테스트 용도) | 중 |
| **2026-10-01 이후** | company38(잔불 3.6건/일) + company12·company4(연동 테스트) / company71 / company22-crew + 기간 무제한 3개사 | **소** |
| 2026-11-01 이후 | 위에서 company38이 빠짐 | 최소 |

#### 「company38이 70%」는 관측 구간 전체(8월의 스파이크 주도)의 수치이며 현재 구성비가 아니다

company38은 정상 트래픽이 아니라 **마감이 몰아가는 스파이크**로, 코스마다 한 번 스파이크가 난 뒤 drip으로 떨어진다.
세션의 98%는 Job Tour 3개 코스(825건)이고, DX 코스는 20건(2%).

| 코스 | 스파이크 | 이후 |
| --- | --- | --- |
| 화학·재료 계열(555건) | 08-10: 112 / 08-11: 305 | 1~5건/일 |
| 전기전자 계열(102건) | 08-10: 20 / 08-11: 44 | 1~3건/일 |
| 기계·화학공학 계열(168건) | 08-28: 14 / 08-30: 24 / 08-31: 37 / 09-01: 50 | 0~2건/일 |

**3개 코스 모두 09-01까지 스파이크를 이미 통과**했고, 09-02~09-10의 8 가동일은 29 세션(**3.6건/일**).

최근 7일(2026-09-05~09-11, 229 세션)의 구성비:

| company | sessions | 구성비 | end_date |
| --- | --- | --- | --- |
| **company96** | 106 | **46%** | 2026-09-14 |
| **company10** | 59 | **26%** | 2026-09-15 |
| company38 | 40 | 17% | 2026-10-31 |
| 기타 12개사 | 24 | 11% | — |

**현재 부하의 72%를 차지하는 company96와 company10은 09-15까지 종료한다.**
company38을 10-31까지 기다려 회피할 수 있는 것은 현재 부하의 17%분뿐이다.

→ **버전 전환 권장 시기는 2026-10-01 이후.** 10-01에 잃는 것은 company38의 잔불(최근 수준이 이어지면 10월은 약 110 세션,
관측 구간 합계의 약 13%)과 후술하는 제3파 리스크뿐이며, 1개월을 앞당길 수 있다.
**company96·company10이 09-15에 빠지므로, 9월 후반 이후는 10-01이든 11-01이든 「실제 전형이 적은」 상태는 같다.**

**남는 리스크는 company38의 「제3의 마감 파도」.** 스파이크는 08-11(2개 코스)·09-01(1개 코스)·09-13(DX)에 관측되었고,
company38가 10월에 회차를 한 번 더 설정해 두었다면 50~350건 규모의 스파이크가 설 수 있다.
`usage_periods`에는 10-31까지의 1행밖에 없고, **회차별 마감일은 DB에 존재하지 않는다**(스파이크 날짜는 결과에서 역산).
판정하려면 company38의 전형 일정을 CS를 통해 확인해야 한다.

**10월에 새로 시작하는 버전 없는 trial 모집은 0건**(전 기업 대상으로 확인). 10월에 기간이 겹치는 것은 실고객 15개사 / 20개 모집이며,
그중 세션 실적이 있는 곳은 company38 / company4 / company71 / company12뿐.
2025-10의 전년 동기 데이터는 존재하지 않는다(action-log의 가장 오래된 테이블이 `run_googleapis_com_stdout_20251115`).

**`jobs.interview_url` 설정만으로는 실제로 들어온 루트를 잘못 짚는다.** `company58`과 `company86`는 살아 있는 모집의
`interview_url`이 `/interview/custom/{company}`인데도 버전 없는 trial에서 온 세션이 관측되었다(company58 3 / company86 1).
Cookie 덮어쓰기 경로이거나 세션 후의 설정 변경 중 하나인데 특정하지 못했다. **§12의 「상한 110개사」는 엄밀한 상한이 아니다.**

## 미확인 사항

- **staging의 DB 실데이터**. BigQuery 페더레이션 연결 `app2-alloydb-dwh-staging`이 실패한다. 원인은 연결 대상 `app2-readpool`(READ_POOL)이 STOPPED인 것. 필요하면 readpool 기동을 인프라 담당에게 의뢰한다
- **2026-08-01 이전의 service1 / service2 실제 트래픽**. 두 프로젝트에 action-log sink가 없고, 요청 로그 보존도 2026-08-01 이후뿐
- **HTTP LB 로그를 통한 경로별 집계**. LB 로그는 BigQuery에 들어오지 않고 network-platform 쪽의 Cloud Logging에만 있다
- **`/v0/interview/custom/*`와 `/interview/custom/*`의 동작 차이 실기 확인**. 정적으로는 `applicantSummaryId`를 넘기는지 여부가 다르다(company3 이전 전에 확인 필요)
- **`/v3/interview/focused/self_perception`에 대한 실제 접근 유무**. `config.v3.yaml`이 없으므로 접근이 있었다면 500이 났을 것이다. §4의 경로별 내역에서는 상위에 나타나지 않았다(`REGEXP_EXTRACT`로 씬별로 분해하면 확인할 수 있다)
- **service3의 배포 단위가 가동 중인가.** `app1-gcp-infra/environments/production-service3/terraform.tfvars:1`에 `project_id = "app1-service3-prod"`가 있지만, 조사 계정에서는 `gcloud projects describe` / `logging sinks list` / `run services list`가 모두 「존재하지 않거나 권한이 없음」으로 실패한다. Terraform 쪽이 전부 주석 처리된 점과 합쳐 보면 폐지된 것으로 보이지만 단정할 수 없다. 가동 중이라면 네 번째 배포 단위가 된다
- **2026-07-28 이전의 service2 `selected` 이용**. `scene_type`은 미투입, service2에 action-log sink 없음, 요청 로그는 2026-08-01 이후, `temporary_ats_sessions`에 `interview_url` / scene 컬럼은 없다(schema 확인 완료). 참조할 수 있는 다른 컬럼·테이블이 없어 **Service2 쪽에 링크 생성 시작 시기를 확인하는 것이 가장 빠르다**
- **company38의 10월 제3 마감 파도 유무.** 회차별 마감일은 DB에 없어, CS를 통해 company38의 전형 일정을 확인하는 것이 확실하다
- **company97 / company98 / company45 / company23 / company99 / company43 / company61의 10월 움직임.** 기간은 10월에 겹치지만 관측 구간 내 세션 실적이 없다
- **`usage_periods`가 실제로 입장을 제한하는가.** 기간 종료 후에도 사내 5건의 세션이 실시되었으므로 **엄격한 게이트가 아닐 가능성**이 있다. 이것이 무너지면 §13의 시기 논의의 전제도 약해진다
- **company69 / company12-newgrad / company53의 기간 행 없음이 의도한 무제한 운용인지 설정 누락인지**
- **company58 / company86가 버전 없는 trial에 들어온 경로**(Cookie 덮어쓰기 / 세션 후 설정 변경). AUDIT 로그에 `jobs` 갱신이 남아 있으면 원인 구분 가능
- **`/interview/trial`의 버전 전환(v1 → v4)을 실고객 30개사에 일제 적용해도 되는가.** env는 배포 단위당 값이 하나라서 entry에서는 단계 적용을 할 수 없다(§12)
- **사내 / 실고객의 최종적인 선 긋기.** `company_code` 명명으로 판단한 것이며, 계약 상황은 영업 쪽 정보가 필요하다(예: `company39-abc`를 데모용으로 분류)
- **2026-08-01 전에 생성된 54 세션 / 14개사의 버전.** 로그 보존 범위 밖이라 버전 미특정. 당시 v2를 가리킨 것은 company1 사내 12개 모집뿐이므로 대부분은 버전 없는 루트에서 온 것으로 추측되지만 확정은 아니다
- **Service2의 `selected` 연동 링크가 실고객에게 배포되어 있는가.** 관측 범위의 이용은 모두 QA이고 실제 지원자의 이용이 없으므로 미출시 가능성이 있다. 출시되었다면 구 URL의 `rewrites`를 끊기 전에 Service2 쪽 전환이 필수이고, 미출시라면 제거의 자유도가 올라간다
- **QA 절차서에 구 URL(`interview_url=/v2/interview/selected`)이 적혀 있는가.** `rewrites`를 제거하면 QA 쪽 절차도 교체해야 한다(리포지토리 밖이라 미확인)
- **`selected` 씬에서 선택 가능한 섹션 목록**(`SELECTED_AVAILABLE_SECTIONS`)과 각각의 v1 yaml 유무. service2를 env `v1`로 할 경우 필요한 추가분을 견적하는 데 필요하다

## 참조

- `src/libs/interview-config.ts:21`(해석 순서)
- `src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts:20`(`isValidInterviewUrl`)
- `prisma/schema.prisma:219`(`JobRouteUrl`)
- BigQuery: `EXTERNAL_QUERY` 연결 — entry-interview `100000000011.asia-northeast1.entry-interview-alloydb-dwh-production` / dev `100000000012.…app2-alloydb-dwh-development` / service1 `100000000013.…service1-alloydb-dwh-production` / service2 `100000000016.…service2-alloydb-dwh-production`
- BigQuery: `company1-logging-platform-prod.logging_app.run_googleapis_com_requests`, `app2-entry-interview-prod.app2_entry_interview_action_logs.run_googleapis_com_stdout_*`
- `app2-gcp-infra/environments/production-entry-interview/main.tf`, `app1-gcp-infra`(service2 / service1)
- `cloudbuild/web.yaml`, `Dockerfile:59-66`
