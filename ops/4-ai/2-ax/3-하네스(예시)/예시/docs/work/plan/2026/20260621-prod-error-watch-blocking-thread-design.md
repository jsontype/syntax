# prod-error-watch: 진행 불가 세션의 대응 문안 스레드 답글 설계

작성일: 2026-06-21
상태: 설계 승인 완료(구현 계획은 이제부터)
관련: `.claude/skills/prod-error-watch/`(SKILL.md / known-errors.yaml / scripts/aggregate_errors.py)

## 1. 목적

prod-error-watch 루프에서 **blocking 확정(지원자·기업에 실제 피해가 있고 미회복)** 세션을 검출하면,
본체 요약 게시물에 대한 **스레드 답글**로 CS가 즉시 대응할 수 있는 "대응 문안"을 낸다.
이를 통해 "Slack에서 알아챔 → 관리 화면에서 대응 → 지원자에게 안내"까지의 동선을 메시지 하나 안에서 끝낸다.

- 문안은 **지원자용 + 고객 기업(HR)용 둘 다**를 포함한다
- 대응 조작은 **web 관리 화면(면접 로그 상세 드로어)**에서 한다(AlloyDB 직접 조작·interview-count-reset 스킬은 불필요)
- `@here`(본체 메시지 쪽)가 붙는 blocking 확정 시에만 스레드를 낸다. 회복 완료·비blocking에는 내지 않는다

## 2. 트리거(대상 세션의 정의)

3단계의 서브에이전트가 **blocking 확정(미회복)**으로 판정한 세션만.
blocking의 정의를 다음과 같이 확장한다:

| 사건 카테고리 | 예 | 지원자/기업 영향 | blocking |
|---|---|---|---|
| 면접이 완료되지 않고 진행 불가 | dialogue-request-error(최종 실패)·interview_response 5xx·interview-response-valueerror(미회복) | 면접을 계속할 수 없음 | true |
| 지원자용 리포트 생성 에러 | feedback_report 생성 계열 5xx·도착 화면이 장시간 로딩/표시되지 않음 | 지원자가 리포트를 볼 수 없음 | **true(재분류)** |
| 기업용 리포트 생성 에러 | interview_summary 생성 계열 5xx·최신 리포트만 제출 가능 | 기업이 올바르게 제출/열람할 수 없음 | **true(재분류)** |

**대상 외(false 유지·스레드 내지 않음)**:
- 회복 완료(System B의 일과성 empty-content 등, 프런트 재시도로 회복)
- 내부 품질 모니터링 실패(quality-monitor-*. 결과물 리포트가 아님)
- 운영자의 재분석 노이즈(ops-benign: feedback-report-update 500 등)
- 로그인 실패·배포 세대 불일치 등 알려진 노이즈

> blocking 플래그는 known-errors.yaml에 정적으로 갖지만, 최종적인 "미회복 여부"는 3단계 서브에이전트가
> 해당 윈도의 로그로 판정한다(예: dialogue-request-error는 #4437 미배포 상태에서는 attempt:1이 섞이므로,
> 회복 완료면 일반 게시로 낮춘다).

## 3. 사건 종류 → 권장 CS 조작 매핑(① 블록의 내용)

web 면접 로그 상세 드로어 > 「···」 메뉴의 4가지 조작(`interview-logs-drawer.tsx`에서 확인 완료)에 대응시킨다:

| 사건 | 권장 조작(드롭다운 항목) | 효과·주의 |
|---|---|---|
| 면접이 진행 불가 | **면접 횟수 리셋** | 이 세션을 삭제하고 횟수를 리셋. 리포트 비표시·**취소 불가**. → 재응시 가능 |
| 지원자용 리포트 생성 에러 | **지원자용 리포트 재분석** | 지원자용 리포트를 재생성 |
| 기업용 리포트 생성 에러 | **기업용 리포트 재분석** | 기업용(요약) 리포트를 재생성 |
| (제출 완료를 되돌리는 운영 판단 시) | **반려** | 제출 완료된 리포트를 제출 예정으로 되돌림 |
| config.yaml 누락이 직접 원인인 생성 실패 | **dev 대응: config.yaml 배치**(recommended_op=dev_config) | CS 드롭다운 조작으로는 고쳐지지 않으므로 dev로 안내 |

서브에이전트가 사건에서 권장 조작 1개를 선정해 반환한다. 매핑은 데이터 구조(Record 등)로 정의하고,
처리 코드는 범용으로 유지한다(설정과 로직의 분리).

## 4. 스레드 답글 포맷(1세션 = 1답글·3블록)

```
🚨 대응 필요 세션({i}/{n})｜사건: {쉬운 말로 쓴 사건 표현}
session_id: {sid} / user_id: {uid} / 발생: {JST}
상세·리포트: https://company.entry-interview.app0-ai.example/company-report/{sid}

①【사내 CS 대응】권장 조작: {권장 조작명}
   web 면접 로그 상세 드로어 >「···」>「{권장 조작명}」
   {jobCode 추출 시: /jobs/{jobCode}/dashboard/interview-logs를 함께 기재}
   {리셋인 경우에만: ⚠ 세션 삭제 + 리포트 비표시 + 취소 불가. 사전에 리포트 확인}
   → 조작 완료 후 ②를 지원자에게 송부(필요한 경우)

②【지원자용 문안(복사·대응 완료 후 송부)】
   {지원자 이름}님
   AI 면접 도중에 문제가 발생하여 불편을 드려 죄송합니다.
   {리셋 시: 실시 횟수를 리셋하였으니, 번거로우시겠지만 다시 응시해 주시기 바랍니다.}
   {재분석 시: 리포트를 다시 생성하였습니다.}
   {면접 URL or 리포트 URL} / 문의: {창구}

③【고객 기업(HR)용 1차 통보】
   {기업명}의 지원자 1명이 AI 면접에서 {사건} 문제를 겪었습니다. {대응} 완료했습니다.
   대상: session_id {sid}({JST})
```

- **운영 호스트**: `company.entry-interview.app0-ai.example`(web `.env.production.template`의 PUBLIC_DOMAIN에서 확인).
  상세/리포트 화면은 session_id만으로 열 수 있는 `/company-report/{sessionId}`
- **리셋 화면**은 jobCode 필수(`/jobs/{jobCode}/dashboard/interview-logs`). jobCode를 로그에서 추출할 수 있을 때만 직접 링크를 함께 기재하고, 없으면 절차 안내
- **복수 세션**: 1세션 = 1답글. 확정 blocking이 여러 건이면 답글도 여러 개(보통 윈도당 0~2건). 5건 초과는 5건 + 「그 외 N건」으로 중단
- **`@here`는 본체 메시지 쪽에만**. 스레드에는 붙이지 않는다(스레드는 대응 실무 정보)
- 플레이스홀더 `{지원자 이름}{면접 URL}{창구}`는 CS가 채운다(로그에 성명·연락처는 없음)

## 5. 데이터 흐름·SKILL.md 반영

1. **3단계(서브에이전트 분석)의 반환 확장**: 확정 blocking 세션 배열을 반환한다. 각 요소:
   `{ session_id, user_id, ts_jst, event_plain(사건의 쉬운 표현·기술 세부나 발화는 포함하지 않음), recommended_op(reset/reanalyze_applicant/reanalyze_company/dev_config/revert), company_name(referer·job_code에서 추출, 불명이면 "귀사"), job_code(추출 가능하면) }`
2. **4단계(본체 게시)**: 기존대로 요약을 게시하고 반환값의 `message_ts`를 보관
3. **새 4.5단계(스레드 답글)**: 확정 blocking 세션마다
   `mcp__claude_ai_Slack__slack_send_message`(channel C0000000002, `thread_ts`=본체 message_ts)로 3블록 문안을 게시
4. **known-errors.yaml**: 지원자용/기업용 리포트 **생성** 에러 패턴을 `blocking: true`로 재분류.
   quality-monitor 계열·ops-benign·recovered는 그대로 둔다

## 6. 개인정보 취급(엄수)

- 스레드 본문에도 **지원자 발화·VH 응답 텍스트 본문은 싣지 않는다**
- 싣는 것은 session_id / user_id / 시각 / 사건 종류(쉬운 표현) / 권장 조작 / 기업명 / 리포트 링크뿐
- 지원자용 문안은 **플레이스홀더가 들어간 템플릿**(성명·연락처는 로그에서 가져오지 않으므로 자동으로 채우지 않는다)

## 7. 에러 내성

- 스레드 게시 실패: 1회 재시도. 다시 실패하면 본체 요약 끝에 "스레드 게시 실패(대상 session_id 열거)"를 추가하고 계속
- 본체 요약 게시가 pending_summary로 대피된 경우: 스레드는 다음 사이클에서 본체를 다시 게시한 후에 낸다(스레드는 본체 ts에 의존하므로)

## 8. 검증

- aggregate_errors.py의 리포트 생성 에러를 재분류한 뒤, 과거 로그(예: 6/19 18:10~ 사이클)에서 blocking 판정이 의도대로인지 재집계로 확인
- 서브에이전트 반환의 구조화 스키마를 더미 데이터로 1회 흘려, 포맷 조립이 깨지지 않는지 확인
- 평상시(blocking 없음)에는 스레드가 나오지 않는 것, 회복 완료(System B)에서 스레드가 나오지 않는 것을 확인

## 9. 스코프 밖(YAGNI)

- 지원자 성명·연락처 자동 채우기(로그에 없음)
- 관리 화면 조작의 자동화(리셋/재분석을 loop가 자동 실행하지는 않는다. 어디까지나 CS에게 안내)
- Sentry 연동(별도로 검토 중인 설계. 이 설계에는 포함하지 않음)
