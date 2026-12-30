# 트랜스크립트에 VH 인사 음성이 섞여 들어감(사용자의 첫 턴 첫머리)

- 환경: development(app2)
- 대상 채용 공고: `company2-ap-v2`(company2 / v2·ap·sound-only·Chirp WebSocket STT 경로)
- 보고자: 개발자가 리포트를 확인하던 중 발견
- 현상 세션:
  - `sessionId=4adec29a-6f9c-4cf0-add0-42bc3c370f4f` / `userId=fa3b1877-04c0-...`(※URL은 `6e9dbf75-3353-4a61-a729-493b44dae2b1`)
  - `sessionId=011b04a6-9f6c-44fd-abbb-65265b2da900` / `userId=7af42bb9-9686-4aba-a5a7-c4e17321f5f0`(같은 현상이 재현됨)

## 결론

사용자가 발화하지 않은 「ほあ、○○○。」는, **면접 시작 직후의 VH 인사(스피커 출력)가 마이크로 되돌아 들어가고, STT가 그것을 인식해 사용자 발화 버퍼(`userMessageRef`)에 누적한 것**이다. 인사 텍스트의 첫머리 「本日は(오늘은) company2」를 잘못 인식한 문자열이며, 그 뒤 사용자가 실제로 말한 내용이 뒤에 이어 붙어 첫 번째 사용자 턴으로 기록되었다.

근본 원인은 코드상의 **STT 정지 누락(no-op)**. `startVoiceToText()`를 한 번도 호출하지 않은 인사 재생 중에는 `stopVoiceToText()`가 early return하므로, mount 시 자동 기동한 MediaRecorder가 인사하는 내내 계속 녹음·전송해 버린다. 혼입은 사용자가 말하기보다 **전(인사 재생 중)**에 발생한다.

## 타임라인(코드로 재구성)

| 페이즈 | 지점 | 동작 |
|---|---|---|
| mount | `use-speech-to-text.hook.ts:747-751` | `initializeSpeechRecognition()`으로 MediaRecorder 생성 + WS 연결. 직후의 `stopVoiceToText()`는 `isProcessingRef=false`라 **즉시 return(no-op)** |
| WS 핸드셰이크 완료 | 같은 파일 `:360-366` | 서버의 `Recognition started` 수신으로 `recognizerReadyRef=true` + **MediaRecorder.start(100)**(`isProcessing`과 무관하게 녹음 시작) |
| 인사 시작 | orchestrator `:107-108` → client `:487-501` | `VH_START_SPEAKING`. `stopVoiceToText()`(493)는 `isProcessing=false`라서 **no-op**. `handleTurnChange()`(500)→`clearUserMessage()`(394)로 버퍼는 일단 비워짐 |
| 인사 재생 중 | hook `:559-576`, `:247-300` | 마이크가 인사 음성을 수음 → WS 전송 → `recognition_result`를 `onmessage`가 처리(`isProcessing` 가드 없음) → `is_final`을 **`userMessageRef`에 이어 붙여 누적**(290). `onSpeechStartCallback`은 `!isStart`에서 걸러지지만(326), **텍스트 누적은 멈추지 않는다** |
| 인사 종료 | orchestrator `:174-177` → client `:502-522` | `setIsStart(true)`→`VH_STOPS_SPEAKING`→`startVoiceToText()`(510)로 `isProcessing=true`. **여기서 clearUserMessage는 호출되지 않는다** → 인사에서 비롯된 텍스트가 잔존 |
| 사용자 첫 발화 | hook `:282-288` | 실제 발화의 `is_final`이 `userMessageRef`(=「ほあ、○○○。」)의 **뒤에 이어 붙음** → 「ほあ、○○○。네, 오늘은… ○○의 지원자 A입니다.」 |
| 턴 확정 | client `:455-458` | `CHECK_USER_SPEECH`→`createSendMessageRequest`→`addMessageToHistory(...,false)`로 사용자 첫 턴으로서 백엔드에 전송·기록 |

## 근본 원인(확정 사실)

1. **`stopVoiceToText()`가 `isProcessingRef.current`가 false일 때 early return한다**(`use-speech-to-text.hook.ts:715`). `isProcessingRef=true`가 되는 것은 `startVoiceToText()`뿐이며(`:658`), ap 경로에서는 인사 종료의 `VH_STOPS_SPEAKING`(client `:510`)이 첫 호출이다. 따라서 **인사 중의 `stopVoiceToText()`(client `:493`)와 mount 직후의 `stopVoiceToText()`(hook `:750`)는 둘 다 no-op**.
2. **MediaRecorder는 서버의 `Recognition started`에서 `isProcessing`과 관계없이 자동 start**(`:363-366`). `ondataavailable`의 전송 조건도 `WS open && recognizerReady`뿐이고 `isProcessing`을 보지 않는다(`:560`). → 인사하는 동안 녹음·전송이 지속.
3. **`recognition_result` 수신 처리에 `isProcessing` 가드가 없다**(`:247-300`). `is_final`은 항상 `userMessageRef`에 단순히 이어 붙는다(`:282-288`, Chirp3는 세그먼트 단위 is_final이라 중복 검출 병합은 비활성화되어 있음).
4. **인사 종료~사용자 첫 발화 사이에 `clearUserMessage()`가 없다**. `clearUserMessage`는 `handleTurnChange`(`VH_START_SPEAKING` 시)뿐(grep 확인). 따라서 인사 중에 누적된 텍스트가 첫 턴 첫머리에 남는다.
5. **2턴째 이후는 재현되지 않는다**: 이후의 `VH_START_SPEAKING` 시에는 `isProcessing=true`이므로 `stopVoiceToText()`가 실제로 녹음을 정지하고 `clearUserMessage()`도 실행된다. **첫 인사만이 「정지되지 않는 VH 발화 구간」**이 되어 있다.
6. **혼입 경로의 토대**(v2/ap 고유):
   - 마이크 트랙의 enable/disable(`video-box.tsx:342-347`의 `track.enabled=isMicOn`)은 v2/ap의 `ap-user-camera.tsx`에서는 사용되지 않는다. VH 발화 중에도 마이크는 살아 있다.
   - VAD(silero)도 사용하지 않는다. 발화 검출은 STT 서버의 결과에 의존.
   - VH 인사는 스피커 출력(`sound-only-viewer.tsx:42-49`, gain 0.6).
   - 데스크톱은 `echoCancellation`을 명시적으로 강제하지 않는다(`media-stream-provider.tsx:43-46`. `echoCancellation:true`는 모바일/태블릿만).

혼입 문자열의 음운적 뒷받침: 「ほあ」≈「本日は」(오늘은), 「○○○」≈「company2」(=인사 첫머리).

## 미해명점(로그 / 실기기 확인 필요)

- 왜 인사 전문(약 30초)이 아니라 **첫머리 일부만** 남았는가. 브라우저 기본 AEC가 수렴하기 전의 첫머리 버스트만 새어 들어갔다 / 음량·오인식 때문에 세그먼트가 첫머리 하나만 is_final이 되었다 등이 후보이지만, 단정하려면 프런트의 `[VTT-DEBUG] 최종 인식 결과` 로그 or Chirp 서버 쪽 로그와의 대조가 필요.
- 각 세션의 지원자 환경(헤드폰 유무 / 단말 / 브라우저). 에코의 양은 환경에 따라 다르다.
- 리포트의 타임스탬프 `[00:00:31]`의 산출원은 관리 대시보드(별도 리포지토리) / 백엔드 쪽.

## 수정 내용(구현 완료)

- 브랜치: `fix/stt-vh-greeting-leak-first-turn`
- 채택 방침: **`recognition_result` 처리를 `isProcessing`으로 가드**(근본 해결에 가까움). 각 `use-speech-to-text.hook.ts`의 `ws.onmessage` 안 `if (data.type === 'recognition_result') {` 직후에 `if (!isProcessingRef.current) return;`을 추가. STT 정지 중(인사 중·VH 발화 중 등 `isProcessing=false`)의 인식 결과를 폐기하고 `userMessageRef`로의 누적을 멈춘다.
- 적용 범위(이번 PR): `v2/ap`(이 현상의 실제 경로)와 `v2/mobile-ap`의 2개 파일에 적용.
- 미적용(별도 대응 예정): `v2/stt` `v2/mobile`. `v2/vad`(Web Speech API 버전)는 대상 외.
- 회귀 테스트: 적용한 2개 파일의 테스트에 케이스 A(인사 중 혼입 방지) / 케이스 B(VH 발화 중 혼입 방지)를 추가.

### 향후 검토 여지(이번에는 미대응)
- 다중 방어: v2/ap에서도 VH 발화 중에는 마이크 트랙을 비활성화하고, 데스크톱에도 `echoCancellation:true`를 부여.
- 효율화: 인사 중에도 MediaRecorder가 계속 동작해 서버로 음성을 전송하는 점(혼입은 가드로 방지했으나 전송 자체는 지속).

## 관련 파일

- `src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts`(STT hook 본체: no-op 정지 / 자동 start / is_final 연결)
- `src/components/contents/interview-screen/v2/ap/interview-screen-client.tsx`(전이 콜백: 493 stop, 510 start, 394 clear, 455-458 기록)
- `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:107-117, 168-182`(인사 생성·VH_START/STOPS_SPEAKING)
- `src/components/contents/interview-screen/v2/ap/ap-user-camera.tsx`(마이크 트랙 비활성화 없음)
- `src/components/shared/sound-only-viewer/sound-only-viewer.tsx:42-49`(VH 음성 스피커 출력)
- `src/app/providers/media-stream-provider.tsx:43-46, 111`(echoCancellation은 모바일만)
- `src/configs/interview-forms/configs/company2-ap-interview-v2.config.ts`(운영 경로의 확증)
