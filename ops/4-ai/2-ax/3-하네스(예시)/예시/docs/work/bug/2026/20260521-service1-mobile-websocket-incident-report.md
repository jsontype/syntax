# 1. 인시던트 개요

## 1.1 발생 사건

service1 취업(service1) 운영 및 Service2 운영의 모바일 단말에서, AI 면접 화면의 STT (Speech-to-Text) WebSocket(`/ws/speech_recognition/stream`)이 `readyState: 0`(CONNECTING) 상태로 10초 타임아웃되어 음성 입력이 동작하지 않게 됐다. 오늘 릴리스한 frontend PR #4057이 app1-gcp-infra 측의 URL Map 호스트 설정 불일치를 드러나게 한 것이 원인.

보고자의 브라우저 콘솔에 출력된 에러:

```
[VTT-DEBUG] WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다
  {readyState: 0, url: 'wss://app.interview-practice.service1.app0.example/ws/speech_recognition/stream'}
```

## 1.2 영향 범위

| 항목 | 내용 |
| --- | --- |
| 영향을 받은 서비스 | service1 취업(service1) 운영 / Service2 운영(`app.interview-practice.service1.app0.example`, `app.service2.service1.app0.example`) |
| 영향을 받은 고객 수 | **0명(실사용자 영향 없음)**. Cloud Logging상의 WS 실패 항목은 모두 QA 실시 중인 테스트에서 비롯된 것으로 판정 |
| 영향을 받은 기능 | AI 면접 모바일판의 음성 인식(STT) 기능. PC판은 VAD 기반의 구 경로를 사용하므로 영향 없음 |
| 비즈니스 임팩트 | 실사용자 피해 없음. QA에서 발견되어 릴리스 당일 중에 인프라 수정으로 복구 |

### Service2 운영의 504 전체 내역(참고)

Service2 운영의 `web-service2-production` Cloud Run에 도달한 504 = 6건의 상세. **전 건 QA 기인으로 판정**.

| # | 시각(JST) | IP | UA | 추정 |
|---|---|---|---|---|
| 1 | 10:54:52 | 203.0.113.10 | iPhone iOS 18.2.1 / CriOS | QA 기인일 가능성이 높음 |
| 2 | 10:56:02 | 203.0.113.24 | iPhone iOS 18.7 / Safari 26.4 | 실사용자(Apple Private Relay) |
| 3 | 10:59:11 | 203.0.113.25 | iPhone iOS 18.7 / Safari 26.4 | 실사용자(iCloud Private Relay) |
| 4 | 10:59:41 | 203.0.113.26 | iPhone iOS 18.7 / Safari 26.4 | 실사용자(Apple Private Relay) |
| 5 | 11:02:12 | 203.0.113.27 | iPhone iOS 18.7 / Safari 26.4 | 실사용자(iCloud Private Relay) |
| 6 | 11:02:42 | 203.0.113.28 | iPhone iOS 18.7 / Safari 26.4 | 실사용자(Apple Private Relay) |

주: 로그 집계상 #2~#6은 Apple Private Relay를 경유해 서로 다른 IP로 보이지만, 최종적으로 **팀 내 QA 담당자(담당자A／담당자B)의 실기기 테스트에서 비롯된 것**으로 판정. 실사용자 접근이 아니다.

## 1.3 발견 경로·담당자

| 항목 | 내용 |
| --- | --- |
| 발견자 | 담당자A, 담당자B |
| 주 담당자 | 엔지니어(dev1) |
| 기술 담당자 | 엔지니어(dev1) |
| 발견 경로 | 내부 발견(QA 실시 중에 확인) |
| 발견 일시 | 2026-05-21(목) 10:58 JST 경(Slack 통보 시각) |

---

# 2. 타임라인(JST)

| 일시 | 이벤트 | 대응자 | 비고 |
| --- | --- | --- | --- |
| 2026-05-21 08:10:25 | frontend PR #4057을 `live_production_service1`에 머지 |  | STT WebSocket 연결 대상을 Cloud Run 직접 URL → `wss://${currentHost}`로 변경 |
| 2026-05-21 08:11:13 | ai-backend PR #1667을 `live_production_service1`에 머지 |  | 본 건에 영향 없음(fairness_test 라우터 추가만) |
| 2026-05-21 08:21:43 | `api-service1-production` Cloud Run 배포 완료 |  |  |
| 2026-05-21 08:42 | `app1-service2-prod` Cloud Build 성공(commit `512b86c`) |  |  |
| 2026-05-21 08:45:35 | `web-service1-production` Cloud Run 배포 완료 |  | 이 시점부터 사건 발생 |
| 2026-05-21 08:46 | `app1-service1-prod` Cloud Build 성공(commit `006c5c0`) |  | Service2 측도 마찬가지로 영향 시작 |
| 2026-05-21 10:58 | Slack(@channel)으로 장애 통보 | 담당자B | QA 실시 중에 발견 |
| 2026-05-21 11:06:53 | 보고 세션 `b416e8b9-0d38-4433-aa09-c71620d351c6`에서 사건 발생(Android 10 / Chrome) |  | web Cloud Run에 200 / 299.8초로 기록 |
| 2026-05-21(오후) | 조사 착수 | 엔지니어 | `docs/work/bug/2026/20260521-service1-mobile-websocket-timeout.md`에서 사실 정리 |
| 2026-05-21(오후) | 근본 원인 특정 | 엔지니어 | `app1-gcp-infra` URL Map의 `host_rules.hosts`가 bare 도메인 그대로 |
| 2026-05-21(오후) | app1-gcp-infra PR #401 작성 | 엔지니어 | host_rules + timeout_sec를 최초 커밋 |
| 2026-05-21(오후) | terraform apply 실패(Serverless NEG에서는 timeout_sec 미지원) | 엔지니어 | 에러 확인 후 timeout_sec를 revert |
| 2026-05-21(오후) | revert 커밋 push, 재 apply로 복구 완료 | 엔지니어 | _복구 완료 시각은 확인 필요_ |
| 2026-05-21(오후) | 고객 통지 |  | _미확정_ |

---

# 3. 대응 내용

## 3.1 임시 대응

실시하지 않음. 근본 대처(인프라 수정)와 임시 대응(frontend hook을 Cloud Run 직접 URL로 되돌리기)을 모두 검토했으나, 인프라 측 수정이 1줄로 끝나고 apply 반영도 몇 분이면 완료될 전망이었으므로, 근본 대처만 가장 빠르게 실시하는 방침을 선택.

## 3.2 항구 대응

`app1-gcp-infra`의 URL Map `host_rules.hosts`를 bare 도메인에서 `app.` 프리픽스가 붙은 것으로 수정해, `/ws/*`를 api Cloud Run으로 올바르게 라우팅하도록 수정.

- 수정 PR: [company1/app1-gcp-infra#401](https://github.com/company1/app1-gcp-infra/pull/401)
- 수정 대상:
  - `environments/production-service1/main.tf`: `hosts = [var.main_domain]` → `hosts = ["app.${var.main_domain}"]`
  - `environments/production-service2/main.tf`: 위와 같음(횡전개)

---

# 6. 장애 상세

## 6.1 장애 지표

| 항목 | 내용 |
| --- | --- |
| 장애 발생 시간(분) | 약 2026-05-21 08:45 ~ 복구 완료(terraform apply 반영 시각). 실사용자 피해가 없으므로 SLA 산정 대상 외 |
| SLA 영향 | **없음**(실사용자 접근은 검출되지 않았고, QA 중에 발견·수정) |
| 가동률에 대한 영향 | 없음 |

## 6.2 기술 상세

- **에러 메시지**: 프론트엔드 콘솔 `[VTT-DEBUG] WebSocket 연결 타임아웃 - 10초가 지나도 연결이 수립되지 않습니다 {readyState: 0}`
- **HTTP LB 로그**: `/ws/speech_recognition/stream`으로 오는 WebSocket Upgrade 요청이 `web-service1-production` Cloud Run에 504 = 27건 / 200 = 19건으로 기록. 504는 모두 정확히 300초에 타임아웃
- **영향 컴포넌트**:
  - HTTP(S) Load Balancer URL Map(`app1-service1-prod`, `app1-service2-prod`)
  - `web-service1-production` Cloud Run(WS 요청을 잘못 받아 504를 반환하고 있었음)
  - `api-service1-production` Cloud Run(본래 WS 요청을 받아야 하지만 도달 0건)

---

# 7. 원인 분석

## 7.1 직접 원인

`app1-frontend` PR #4057에서 STT WebSocket의 연결 대상을 「Cloud Run 직접 URL」에서 「frontend 도메인 경유(`wss://${currentHost}`)」로 변경했으나, `app1-gcp-infra`의 URL Map에서 `host_rules.hosts`가 bare 도메인(`var.main_domain` = `interview-practice.service1.app0.example`)을 가리키고 있었기 때문에, 브라우저가 접속하는 `app.interview-practice.service1.app0.example` 호스트가 host_rule에 매치되지 않고 `default_service`(web Cloud Run)로 전달되어 504 타임아웃이 됐다.

## 7.2 근본 원인

1. **인프라 설정의 사전 검증 부족**: frontend 측에서 연결 대상 호스트를 변경하는 PR을 머지하기 전에, 대상 환경의 인프라 측(URL Map / host_rules)이 `app.` 프리픽스가 붙은 호스트를 올바르게 처리할 수 있는 상태인지 확인하지 않았다.
2. **동작 중인 다른 환경(app2-entry-interview)과의 설정 차이 간과**: app2 측은 이미 `hosts = ["app.${var.main_domain}"]`로 올바르게 설정돼 있었지만, app1-gcp-infra 측(service1 / Service2)이 동기화되지 않았다. 인프라 리포지토리 간의 구성 차이를 감지하는 구조가 없다.
3. **PC와 모바일의 경로 차이 파악 부족**: PC판은 VAD 기반의 구 경로를 사용해 본 건의 WS 경로를 타지 않으므로, PC 동작 확인만으로 운영에 투입되어 모바일 경로의 문제를 QA 전까지 알아차리지 못했다.

---

# 8. 재발 방지책

| # | 대책 내용 | 재발 방지가 작동하는지 확인하는 방법 | 담당자 | 기한 | 상태 |
| --- | --- | --- | --- | --- | --- |
| 1 | frontend에서 WS / API의 연결 대상 호스트를 변경하는 PR을 낼 때는, 대상 환경 전체의 URL Map / host_rules가 그 호스트를 처리할 수 있는 상태인지를 PR 리뷰 관점에 포함한다(PR 템플릿에 추가) | PR 템플릿에 체크 항목이 있고 리뷰어가 확인하고 있음 |  |  | 미착수 |
| 2 | app1-gcp-infra와 app2-gcp-infra의 URL Map / host_rules 차이를 정기적으로 검출하는 구조(CI / drift check) 도입을 검토 | CI 잡이 정기 실행되고 차이가 있으면 통지됨 |  |  | 미착수 |
| 3 | 모바일 경로의 E2E 테스트(최소한 STT WebSocket 연결까지)를 운영 릴리스 전에 staging에서 반드시 실행한다 | 릴리스 체크리스트에 항목이 있고 각 릴리스에서 실시 기록이 남음 |  |  | 미착수 |
| 4 | Cloud Run(Serverless NEG)을 backend로 하는 backend_service에는 `timeout_sec`를 설정할 수 없다는 사양을 인프라 규약 문서에 기재 | 문서에 기재돼 있고 PR 리뷰에서 참조됨 |  |  | 미착수 |

---

# 9. 교훈·개선점

## 9.1 잘된 점

- 조사 파일(`docs/work/bug/2026/20260521-service1-mobile-websocket-timeout.md`)을 Phase별(정보 정리 → 사실 정리 → 원인 분석 → 수정)로 운용해, 원인 특정까지 추측과 사실이 섞이는 것을 막을 수 있었다
- 동작 중인 app2 production-entry-interview를 레퍼런스로 삼아, 수정 방침을 1줄 차분까지 좁힐 수 있었다
- log-collector로 Cloud Logging을 수집해 「web Cloud Run에 504가 광범위하게 나오고 있다」는 것을 일찍 파악할 수 있었기 때문에, 「모바일 한정의 단발 버그」라는 초기 보고에서 「service1·Service2 두 브랜드의 광범위 장애」로 사건 인식을 올바르게 갱신할 수 있었다

## 9.2 개선이 필요한 점

- frontend PR #4057 릴리스 전에 「인프라 측 host_rules에 `app.` 설정이 있는가」를 크로스체크하지 못했다
- 최초 커밋에 포함한 `timeout_sec = 3600`이 Cloud Run(Serverless NEG)에서는 미지원이라는 점을 사전에 검증하지 못해, terraform apply 실패로 한 번의 왕복 손실이 생겼다
- 릴리스 직후에 모바일 경로를 포함한 QA를 실시하는 구조가 없어, 발견이 QA 시점까지 늦어졌다

---

# 10. 첨부 자료

- 조사 파일: `docs/work/bug/2026/20260521-service1-mobile-websocket-timeout.md`(app1-frontend-2 리포지토리)
- 프론트엔드 콘솔 에러: 보고서 §1.1에 옮겨 적음
- Cloud Logging 집계(web-service1-production 측 504/200 건수, UA별): 조사 파일 §3.4

---

# 11. 관련 링크

| 종류 | 링크 | 비고 |
| --- | --- | --- |
| Slack 스레드 | (미기입: 담당자B의 5/21 10:58 게시 스레드 URL을 첨부) | 인시던트 대응 채널 |
| GitHub Issue/PR(수정) | [company1/app1-gcp-infra#401](https://github.com/company1/app1-gcp-infra/pull/401) | 본 인시던트의 수정 PR |
| GitHub PR(원인) | [company1/app1-frontend#4057](https://github.com/company1/app1-frontend/pull/4057) | 직접 원인이 된 frontend PR |
| GitHub PR(동시 릴리스·무관) | [company1/app1-ai-backend#1667](https://github.com/company1/app1-ai-backend/pull/1667) | 같은 날 릴리스지만 본 건과 무관 |
| 모니터링 대시보드 | (미기입) | Cloud Monitoring |
| 로그 | Cloud Logging(프로젝트 `app1-service1-prod`, `app1-service2-prod`의 HTTP LB / Cloud Run 로그) | 조사 파일 §3.4에 쿼리 조건 있음 |
| Runbook | (해당 없음) |  |
| 과거의 유사 인시던트 | `docs/work/bug/2026/20260518-websocket-speech-recognition-timeout.md`(다른 브랜드·다른 경로지만 증상명이 유사) | 참고 |
| 기타 | 배포 로그: Cloud Build `app1-service2-prod` trigger `9faa9d41-...` commit `512b86c` / `app1-service1-prod` trigger `b0ce1bb3-...` commit `006c5c0` |  |

---

| 발견자 |
| --- |
| 담당자A, 담당자B |
