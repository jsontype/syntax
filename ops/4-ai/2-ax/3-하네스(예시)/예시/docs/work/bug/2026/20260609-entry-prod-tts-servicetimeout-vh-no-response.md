# 2회차 면접 중 VH가 10분 이상 응답하지 않음(Azure TTS ServiceTimeout)

## 환경
- **환경**: production(entry 운영)
- **GCP 프로젝트**: `app2-entry-interview-prod`
- **Cloud Run 서비스**: `api-entry-interview-production`
- **user_id**: `edfd22ff-1421-4648-aeef-71df223b97d6`
- **대상 세션(2회차)**: `e7d872af-2f10-4a4f-aed8-5faa3a89255c`
- **1회차 세션(정상 완료)**: `82bf39d1-aeed-4841-a3cb-28f78cbd25d3`

## 문의 원문
> 이 user_id인 분은 2회차 면접 중 2분 50초쯤 지난 무렵부터 10분 이상 면접관의 응답이 없었다.

## 결론
2회차 면접의 self_pr 섹션(시작 후 약 2분 반)에서 **Azure 음성 합성(synthesize_speech / TTS)이 `ServiceTimeout`(USP error: timeout waiting for the first audio chunk)으로 실패**해 VH의 응답 음성이 생성되지 않았다. 프런트엔드는 TTS 실패에서 복구(재시도)하지 않았고, 사용자는 음성 인식 스트림만 계속 살아 있는 채 무응답 상태로 10분 이상 기다렸다. 최종적으로 07:08(JST 16:08)에 면접이 종료되고 리포트 생성이 실행되었다.

## 타임라인(UTC / JST=+9h)

### 1회차 면접(session a7d3b282…) — 정상
| UTC | JST | 이벤트 |
|-----|-----|----------|
| 06:32:56 | 15:32:56 | request_index=0 greeting start(시작) |
| 06:47:33 | 15:47:33 | request_index=14 closing `is_finished=True`(정상 완료) |

### 2회차 면접(session 7f520f9c…) — 이상
| UTC | JST | severity | 이벤트 |
|-----|-----|----------|----------|
| 06:52:20 | 15:52:20 | INFO | request_index=0 greeting start(**2회차 시작**) |
| 06:52:51 | 15:52:51 | INFO | request_index=1 self_pr start |
| 06:53:26 | 15:53:26 | INFO | request_index=2 self_pr start |
| 06:54:00 | 15:54:00 | INFO | request_index=3 self_pr start |
| 06:54:12 | 15:54:12 | INFO | request_index=4 self_pr start(**마지막으로 처리된 사용자 응답**) |
| 06:54:14 | 15:54:14 | ERROR | (빈 페이로드 / 트레이스백 헤더) |
| 06:54:24~ | 15:54:24~ | WARNING | `[STT-DEBUG] Google Speech stream을 재생성합니다: 400 Audio Timeout Error`(약 10초마다 지속) |
| **06:54:54** | **15:54:54** | **ERROR** | **Speech synthesis failed. Reason: ResultReason.Canceled** |
| 06:54:54 | 15:54:54 | ERROR | `[canceled] reason=CancellationReason.Error errorCode=CancellationErrorCode.ServiceTimeout details=USP error: timeout waiting for the first audio chunk` |
| 06:54:54 | 15:54:54 | ERROR | Exception occurred during speech synthesis / 음성 합성에 실패했습니다: ResultReason.Canceled |
| 06:54:54~07:04+ | 15:54:54~16:04+ | WARNING | STFT 스트림 재생성(Audio Timeout)이 **약 10분간 지속** |
| 07:08:16 | 16:08:16 | INFO | interview summary / feedback report 생성 시작(**면접 종료**) |
| 07:08:45 | 16:08:45 | INFO | analysis_result.json 저장(리포트 생성 완료) |

- 2회차 시작(15:52:20)부터 TTS 실패(15:54:54)까지 **약 2분 34초** → 문의의 「2분 50초쯤」과 일치
- TTS 실패(15:54:54)부터 리포트 생성(16:08:16)까지 **약 13분** → 「10분 이상 응답이 없었다」와 일치

## 근본 원인(확정 사실)
- request_index=4(self_pr)의 사용자 응답은 backend에서 정상 처리되었고 transcription도 GCS에 저장되었다(06:54:12). **LLM의 응답 텍스트 생성까지는 성공**.
- 그 직후 **Azure 음성 합성(TTS)이 `ServiceTimeout`(첫 음성 청크를 기다리다 타임아웃)으로 Canceled**(06:54:54). VH의 발화 음성이 생성되지 않아 프런트로 음성이 돌아가지 않았다.
- TTS 실패는 1회뿐이며, 이후 synthesize_speech의 재시도·성공 로그는 없음 → **프런트 쪽에서 TTS 실패로부터의 자동 복귀가 없었다**.
- 한편 마이크(Google STT 스트림)는 살아 있어, 무음이 이어지므로 `400 Audio Timeout`으로 약 10초마다 스트림 재생성을 약 10분간 반복했다=면접 화면은 열린 채 사용자가 VH의 응답을 계속 기다린 상태.

## 프런트 쪽 TTS 실패 핸들링의 실태(코드 조사로 확정)
백엔드의 TTS 실패(ServiceTimeout)가 「10분 이상의 무응답」이 된 이유는 **프런트 쪽에 TTS 실패로부터의 복구가 전혀 없기 때문**임을 코드 수준에서 확인했다.

| 지점 | 문제 |
|------|------|
| `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:144-163` | `createResponse()`의 `.catch()`가 `console.error`만 하고 **상태 전이를 하지 않음** → `VH_PROCESSING` 상태 그대로 무한 대기 |
| `src/hooks/audio-hooks/use-voice-synthesis.hook.ts:36-79` | TTS(`synthesizeSpeechApiSynthesizeSpeechPost`) 실패 시 **재시도 없음**. 대화 API(`use-get-dialogue-request.hook.ts`)는 최대 3회 재시도가 있는데, TTS는 단발 실패로 즉시 종료 |
| `src/hooks/audio-hooks/use-voice-synthesis.hook.ts`(`errorMessages`) | 에러를 state에 저장하지만 `interview-screen` 쪽에서 아무도 읽지 않음 → **사용자에게 에러 표시 없음**(console.error만) |
| `vh-orchestrator.tsx:167-182`(최초 인사) | `createGreeting()`에 `.catch()`가 없어, TTS 실패 시 아무 말 없이 시작 불능이 될 수 있음 |
| 5초 강제 진행 타이머(`interview-screen-client.tsx` 부근의 `VH_FORCE_START_PROCESSING`) | `VH_PROCESSING` 중에는 `userSendMessageRequest`가 갱신되지 않으므로 **발동하지 않아 구제가 되지 않음** |

→ 결론: **TTS 재시도 없음·상태 복귀 없음·사용자 통지 없음**의 삼중 결여 때문에, TTS가 한 번 실패하면 면접이 무응답인 채로 굳어 버린다.

## Azure 음성 서비스 쪽 조사(서비스 전체·실패율로 확정)
「해당 요청에 국한된 것인가, Azure 쪽의 장애인가」를, user_id에 의존하지 않고 서비스 전체의 TTS 실패를 집계해 원인 구분했다.
**처음에는 절대 수(06-06=59, 06-07=47)를 보고 「성능 저하 기간」으로 추정했으나, 실시 수(모수)로 정규화한 뒤 철회했다.**

### TTS 합성 실패율(분모=「Speech synthesis result reason」 로그 수 / 분자=「Speech synthesis failed」)
| 날짜(UTC) | 시도 수(분모) | 실패 수 | 실패율 |
|-----------|------------|--------|--------|
| 2026-06-03 | 1,645 | 6 | 0.36% |
| 2026-06-05 | 4,972 | 8 | 0.16% |
| 2026-06-06 | ≥10,000※ | 59 | ≤0.59%(실제 값은 더 낮음) |
| 2026-06-07 | ≥10,000※ | 47 | ≤0.47%(실제 값은 더 낮음) |
| 2026-06-08 | 2,213 | 18 | **0.81%(최고율)** |
| 2026-06-09 | 3,431 | 10 | 0.29% |

※06-06/07은 취득 상한(10,000)에 도달했으므로 분모는 하한값. 실제 분모는 더 크고 비율은 더 낮다.

### 판정: Azure 쪽의 「일시적 성능 저하」가 아니라, 만성적(상시적)인 저비율의 알려진 에러
- 실패 「율」은 대체로 **0.16~0.81%** 범위에서 흔들릴 뿐이며, **06-06/07이 두드러지지 않는다**(오히려 실시가 적었던 06-08이 최고율). 06-06/07의 절대 수 증가는 **실시 수(모수)의 증가** 때문이다.
- 에러 `CancellationReason.Error / errorCode=ServiceTimeout / details=USP error: timeout waiting for the first audio chunk`는 **Azure의 합성 엔드포인트가 첫 음성 청크를 시간 안에 반환하지 않은** 서버 쪽 현상. 자사 코드의 타임아웃이 아니다.
- **웹상의 공식 정보에서도 Microsoft는 이 에러를 「intermittent(가끔 발생하는) transient한 서비스 쪽 에러」라고 설명**하며, 권장 대책은 **클라이언트 쪽 재시도(몇 초 백오프·최대 3회 정도)**.
  - Microsoft Q&A: https://learn.microsoft.com/en-us/answers/questions/1046682/text-to-speech-usp-error-timeout-waiting-for-the-f
  - Microsoft Q&A: https://learn.microsoft.com/en-us/answers/questions/1337806/text-to-speech-error-synthesis-canceled-errorcode
  - GitHub Issue (speech-sdk #1692): https://github.com/Azure-Samples/cognitive-services-speech-sdk/issues/1692

### 증폭 요인(자사 쪽에 재시도·복귀가 없음)
- **백엔드: v1/v2 모두 TTS 재시도 없음**. `app/services/speech_synthesis.py:135-176`은 `speak_ssml_async().get()`을 1회 호출할 뿐이며, 실패 시 로그를 출력한 뒤 바로 `RuntimeError`. v2(`app/services/v2/speech_synthesis.py`)도 재시도 메커니즘 없음.
- **프런트: 재시도·상태 복귀·사용자 통지 없음**(이 문서의 위 섹션 참조).
- → Azure의 단발 타임아웃이 어느 계층에서도 흡수되지 않고, 그대로 「10분 이상의 무응답」으로 직결되었다.

**결론**: 이 incident는 「Azure의 일시적 장애」가 아니라, **Azure TTS에서 상시적으로 약 0.2~0.8% 발생하는 알려진 intermittent 에러**를 자사 쪽이 재시도도 복귀도 하지 않고 그대로 통과시킨 결과. Azure 쪽은 시간이 지나면 낫는 성질의 것이 아니라 **항상 일정 비율로 일어날 수 있으므로**, **클라이언트 쪽 재시도 + 상태 복귀가 항구 대책으로 필수**(Microsoft 권장과도 일치).

## 미해명점 / 추가 조사 필요
- self_pr에서 request_index 1~4가 모두 `post_sub_status=start`인 채였던 점(응답이 불충분하다고 판정되어 다시 질문했을 가능성) — 이번 무응답의 주원인은 아니지만 만약을 위해 확인.
- 급증한 실패 그룹이 몇 세션/몇 사용자에게 분산되어 있었는지(에러 로그에 user_id가 없어 미대조). 성능 저하 기간 중 같은 종류의 무응답이 다른 사용자에게도 일어났을 가능성.

## 수정 방침(안) ※구현은 별도 PR
보고자 견해(일시적 장애)를 감안해, **프런트 쪽의 「자동 재시도 + 상태 복귀」를 최우선**으로 한다.
1. **프런트(최우선)**: `synthesizeVoice`/`createResponse`에 TTS 자동 재시도(몇 회)를 추가하고, 최종적으로 실패하면 `VH_PROCESSING`에서 상태를 복귀시켜 무한 대기를 해소한다. 최초 인사 `createGreeting()`에도 `.catch()`를 추가.
2. **프런트(차순위)**: 복귀 후 사용자에게 에러 통지·면접 계속/재개 동선을 제공(`errorMessages`를 화면에서 이용).
3. **백엔드**: Azure TTS의 ServiceTimeout에 대한 서버 쪽 재시도 / fallback(다른 리전 or 다른 음성)을 검토.
4. **모니터링**: `Speech synthesis failed` / `ServiceTimeout`을 운영 알림 대상에 추가하고 TTS 실패율을 시각화.

## 관련
- 알려진 패턴 15(API 지연·TTS)의 파생. 이번에는 지연이 아니라 **TTS의 하드 실패(ServiceTimeout)**가 원인.
- 로그 취득 커맨드: `gcloud logging read` (project=app2-entry-interview-prod, service=api-entry-interview-production, severity>=WARNING, 2026-06-06T06:53:50~07:15:00Z)
