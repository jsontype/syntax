# 모바일 면접: 튜토리얼→운영 세션 전환 후 마이크가 완전 무음이 되어 모든 턴이 silence로 강제 진행

## 메타 정보

| 항목 | 내용 |
| --- | --- |
| 보고일 | 2026-07-07 |
| 환경 | QA(app2-dev) |
| 영향 | **본 면접이 통째로 성립하지 않는다**. 지원자의 음성이 한 턴도 인식되지 않고, 전체 24턴이 「...。」(silence)인 채로 VH가 강제 진행해 결과 화면까지 도달해 버린다 |
| 대상 | company_code=`company2` / job_code=`company2-limit-2`(튜토리얼이 있는 모바일 커스텀 면접) |
| 디바이스 | iPhone(iOS 18.7 / Safari 26.5), deviceType=mobile |
| user_id | `4a9b3a04-b925-4036-a1bb-5d124aa0f841` |
| 튜토리얼 세션 | `2d815e46-1d3e-4edd-a822-74aa67c87fcf`(12:12:21~12:13:36 JST·정상) |
| 본 면접 세션 | `25ed6c5b-d8cd-4670-a7ab-5e2941cd8650`(12:13:38~12:21:06 JST·전체 턴 무음) |
| 재현성 | 같은 날 같은 단말의 company3 세션(튜토리얼 없음)에서는 발생하지 않음. 튜토리얼이 있는 구성에서만 관측(1회) |
| 진짜 원인 | 특정 완료(확신도: 높음). 본 면접 세션이 getUserMedia를 다시 취득하지 않고, 튜토리얼에서 취득한 동일한 MediaStreamTrack을 iOS의 마이크 게이트가 해제되지 않은 타이밍에 새 MediaRecorder에 다시 연결 → 무음 고정. 상세는 「원인 분석(Phase 3 결론)」. iOS가 영구 게이트화하는 이유만은 앱 코드 밖이라 실기 검증 필요 |

---

## 1. 보고 원문(QA 담당)

> 지금 이걸로 확인하고 있었는데 ai-backend 쪽에서 타임아웃이 상당히 발생하고 있는 것 같고,
> AI 면접이 아직 도중인데 ws 에러인지 뭔지로 멋대로 중단되었습니다

※ 보고 시점의 체감. 로그 조사 결과, 「타임아웃」「멋대로 중단」은 모두 아래 §3의 무음화의 **결과**임이 확정(§4).

---

## 2. 전제 용어

| 용어 | 설명 |
| --- | --- |
| 튜토리얼 | 본 면접 전에 하는 음성 체크 포함 연습 파트(`greeting_tutorial` → `audio_check_speaker` → `audio_check_name` → `closing_tutorial`). 별도 세션으로 동작 |
| `mic_level_summary` | 프론트의 음성 환경 진단 로그. VH 발화 구간/지원자 턴 구간마다 마이크 입력 RMS를 집계해 Cloud Logging으로 전송(PR #4772에서 추가) |
| `gum_success` | `getUserMedia` 취득 성공 시에 나오는 진단 이벤트(`audio_env_snapshot`의 phase) |
| Audio Timeout Error | Google Speech 스트리밍 인식의 에러 code 11. 「실시간으로 음성이 전송되어 오지 않는다」 = 음성 바이트가 도착하지 않음 |
| silence=True | ai-backend의 `special_request_check`가 답변을 무언으로 판정한 플래그. 답변은 「...。」가 된다 |
| ws_close_code 1005 | 상태 코드 없는 클로즈. 비정상 절단이 아니며, 코드를 지정하지 않은 정상 클로즈에서도 나온다 |

---

## 3. 보고 요약(간결판)

> **튜토리얼은 정상 완료**(3턴 모두 음성 인식 성공, `is_finished=True`). 그 직후, **본 면접 세션으로 전환된 순간(12:13:38)부터 마이크 입력이 완전 무음(RMS=0.0000)이 되어, 면접 종료까지 한 번도 회복되지 않았다**.
>
> 이 때문에 ai-backend에서는 Google Speech의 Audio Timeout Error가 모든 턴에서 발생(총 24회, 스트림 재생성 반복). 지원자의 답변은 모두 「...。」(silence=True)가 되었고, VH는 무언 재촉 타이머(7.5초)로 전체 섹션을 강제 진행해 12:21:06에 결과 화면으로 전이했다. 이것이 보고된 「타임아웃 다발」「멋대로 중단」의 실체.
>
> **결정적인 단서**: 튜토리얼 시작 시에는 `ctx_created` → `gum_success` → `constraints_applied`가 기록되어 있지만, **본 면접 세션 시작 시에는 이것들이 없고 바로 `vtt_recorder_created` → `vtt_ws_open`**. 본 면접 세션은 getUserMedia를 다시 취득하지 않고 튜토리얼의 MediaStream을 돌려쓰고 있는 것으로 추측된다.

---

## 4. 확정 사실(로그 근거)

### 4-1. 타임라인(JST)

| 시각 | 이벤트 | 근거 로그 |
| --- | --- | --- |
| 12:12:08 | `/interview/mobile/custom/company2`에서 `ctx_created`(suspended) | web stdout |
| 12:12:19~20 | `ctx_created`(running) → `gum_success` → `constraints_applied` | web stdout |
| 12:12:21 | 튜토리얼 세션 `00cd070a` 시작(`vtt_recorder_created` → `vtt_ws_open`, api 쪽 WS accepted) | web + api |
| 12:12:51~13:25 | 「들립니다.」「테스트 타로입니다.」「네.」를 정상 인식. user_turn RMS 0.0015~0.0099 | api + web |
| 12:13:26 | `closing_tutorial`에서 `is_finished=True`. 「튜토리얼은 이상입니다~」를 TTS 합성 | api |
| 12:13:36 | 튜토리얼의 WS 클로즈(code 1005·clean). api 쪽 `WebSocket disconnected` | web + api |
| 12:13:38 | 본 면접 세션 `e81b37ee` 시작(`vtt_recorder_created` → `vtt_ws_open`). **`gum_success` 등의 재취득 이벤트 없음** | web + api |
| 12:13:40 이후 | **모든 user_turn에서 mic RMS=0.0000**(최초 구간 1063ms부터 면접 종료까지) | web `mic_level_summary` |
| 12:13:49~12:21:01 | api 쪽에서 `Audio Timeout Error`(Google Speech code 11) × **24회**. 그때마다 스트림 재생성 | api |
| 12:14:06~12:20:58 | turn 1~23 모두 「...。」`silence=True`. 섹션은 greeting → gakuchika → career_priority → company_motivation → offer_status → job_expectation → career_vision_student → persistence_experience 순으로 강제 진행 | api |
| 12:17:13 | 클라이언트 JS 에러 `Script error.`(크로스 오리진이라 상세 불명) 1건. 무음화 시작보다 뒤 | web |
| 12:21:05~06 | WS 클로즈(1005) → `/interview-results/custom/company2/e81b37ee-...`로 전이 | web |

### 4-2. 대조 사실: 같은 단말·같은 사용자의 company3 세션에서는 발생하지 않음

같은 날 11:58~12:08, 같은 iPhone·같은 user_id에서의 company3(`company3-202605`, session `2bf484af`):

- 튜토리얼 **없음**. `gum_success` 직후에 단일 세션으로 본 면접 시작(WS 접속도 1회뿐)
- 전체 20턴에서 실제 발화를 인식(confidence 0.77~0.99). 「...。」 silence는 0건, Audio Timeout도 0건
- user_turn RMS는 0.002~0.27로 항상 소리가 있음

→ 차이는 「튜토리얼 유무 = 세션 재생성 + 스트림 돌려쓰기 유무」. 단말·OS·사용자 기인은 생각하기 어렵다.

### 4-3. 보충 관측(company3에서도 보인 iOS 동작)

- VH 발화 중(스피커 재생 중)에는 마이크 RMS가 완전히 0이 된다(iOS의 보이스 프로세싱에 의한 OS 수준의 마이크 게이트). company3에서는 턴이 전환될 때마다 회복되었지만, company2 본 면접 세션에서는 회복되지 않은 채 고정되었다
- company3에서는 발화 앞부분이 잘린 흔적 2건(「ああ？」(아아?) conf 0.042 / 「難しい。」(어렵다.) conf 0.134). 이는 사양(VH 발화 중에는 `stopVoiceToText()`, `interview-screen-mobile.tsx:496,512`) + iOS 게이트의 복합이며, 이 건과는 별개의 기지 동작

### 4-4. Android에서도 동일한 시그니처의 재현을 확인(QA 시트 2건·2026-07-06)

QA 시트 보고 「인사 이후 면접이 전혀 진행되지 않음(이쪽 음성도 들어가지 않는 듯)」(Android·company2-limit-2·2026-07-06 17:50과 18:08의 2건) 중, **17:50 건(본 면접 세션 `120d1d68-b5bf-43c1-a2b4-76b727a8ae54`)은 캐시된 로그로 확인할 수 있었다**:

| 시각(JST) | 이벤트 |
| --- | --- |
| 17:49:00 | `gum_success` → 튜토리얼 세션 `dbea2574` 시작(`/interview/mobile/tutorial/...`) |
| 17:49:25~17:50:08 | 튜토리얼 3턴 정상. **user_turn RMS 0.0151~0.0246(정상)** |
| 17:50:18~19 | WS 클로즈(1005 clean) → 본 면접 세션 `764f8610`의 recorder/WS 생성. `gum_success` 없음 |
| 17:50:40 | 본 면접의 VH 인사(vh_speaking 19.6초) 종료 |
| 17:51:49 | **user_turn이 68.9초 계속·RMS 완전 제로**인 채 다음 VH 발화 없음 → 결과 화면으로 전이 |

→ 「튜토리얼은 정상 / 본 면접 전환 직후부터 마이크 RMS 완전 제로 / gum_success 누락」이라는 **iPhone(§4-1)과 동일한 시그니처**. 본 버그는 WebKit(iOS Safari) 고유가 아니라 **Android Chrome에서도 발생한다**. §원인 분석의 미해명 지점 중 「iOS 고유의 게이트 동작」설보다 「사용한 트랙의 재연결」설을 강하게 지지하는 재료.

iPhone과의 차이: iPhone은 무언 재촉 타이머로 강제 진행해 무음인 채 완주했지만, Android는 인사 후의 user_turn이 69초 계속되어도 다음 VH 발화가 시작되지 않는 「진행되지 않음」 증상이 되었다. 이 차이(강제 진행이 기능하지 않은 이유)에 대해 ai-backend 쪽 로그(1번째: 7/6 17:48~17:54 / 2번째: 7/6 18:04~18:13)를 추가 취득해 확인했다 → 결과는 아래 「ai-backend 쪽 확인 결과(1번째 764f8610)」「2번째(508b7e1f)의 확인 결과」를 참조. 2번째 건(18:08, 세션 `1ab95e3b-126c-44f1-a54e-23df500cd709`)도 web + api를 새로 취득해 확인 완료.

#### ai-backend 쪽 확인 결과(1번째 764f8610)

대상: 본 면접 세션 `120d1d68-b5bf-43c1-a2b4-76b727a8ae54`(user_id=`f7b224e5-4fc4-448a-aa9a-e2f90790f28b`). 직전 튜토리얼 세션 `d74782fd-04c2-40e6-a921-947f4ed601ae`(동일 user_id)의 클로즈도 포함해 시계열로 정리. 취득 범위: 2026-07-06 17:48:00~17:54:00 JST(api).

| 시각(JST) | 소스 | 이벤트 | 비고 |
| --- | --- | --- | --- |
| 17:49:00.944 | BE(WS) | `WebSocket /ws/speech_recognition/stream` accepted / connection open | 튜토리얼(dbea2574)용 |
| 17:49:01.611 | BE | `interview_response` request(turn=0) | text="오늘은 잘 부탁드립니다. 아오조라 대학의 아오조라 타로입니다"(고정 인사문) |
| 17:49:01.711 | BE | `interview_response` response(turn=0, post_section=greeting_tutorial) | user_id=5f291f4e |
| 17:49:31.887 | BE | `interview_response` response(turn=1, post_section=audio_check_speaker) | |
| 17:49:47.490 | BE | `interview_response` response(turn=2, post_section=audio_check_name) | |
| 17:50:07.484 | BE | `interview_response` response(turn=3, post_section=closing_tutorial, is_finished=True) | 튜토리얼 완료 |
| 17:49:00~17:50:18 | BE | Audio Timeout Error(code 11) 총 8회 | 튜토리얼(dbea2574) WS 구간 중에 기록된 건수(참고값) |
| 17:50:17.391 | BE(WS) | `WebSocket disconnected` / connection closed | dbea2574 쪽 |
| 17:50:19.766 | BE(WS) | `WebSocket /ws/speech_recognition/stream` accepted / connection open | 본 면접(764f8610)용 |
| 17:50:20.919 | BE | `interview_response` request(turn=0) | 튜토리얼과 동일한 고정 인사문 |
| 17:50:21.533 | BE | `interview_response` response(turn=0, post_section=greeting) | user_id=5f291f4e. **이 turn=0 응답 이후, 취득 범위 끝(17:53:56)까지 user_id=5f291f4e에 대한 `interview_response` 요청/응답은 1건도 존재하지 않는다**(silence=True의 「...。」를 포함해, turn=1 이후의 interview_response 자체가 로그상 0건) |
| 17:50:26.287~17:51:47.975 | BE | Audio Timeout Error(code 11) 총 17회(약 4~6.5초 간격) | 764f8610의 WS 구간(17:50:19~17:51:50) 중에 기록 |
| (해당 없음) | BE | `synthesize_speech` | turn=0 응답(인사)에 대응하는 `synthesize_speech` 호출은 취득 범위 안(17:48:00~17:54:00)에서 발견되지 않음(0건) |
| 17:51:49.695 | BE(WS) | `WebSocket disconnected` / connection closed | |
| 17:51:51.861 | BE(WS) | `WebSocket /ws/speech_recognition/stream` accepted / connection open | 764f8610 재접속 |
| 17:52:07.572 | BE(WS) | `WebSocket disconnected` | 이 시간대에는 다른 동시 실행 세션(eb4d94ea 등)의 WS 접속도 같은 로그 스트림에 섞여 있어, api 로그만으로는 어느 접속의 disconnected인지 특정 불가(뒤이은 17:52:18.406 disconnected도 동일) |

#### 2번째(508b7e1f)의 확인 결과

대상: 본 면접 세션 `1ab95e3b-126c-44f1-a54e-23df500cd709`(user_id=`3ac7d831-5478-4315-a087-74cb14f3b6e7`, company_code=company2 / job_code=company2-limit-2 / Android). 직전에 튜토리얼 시도가 2회 기록되어 있다: 1회차 `bc1c57b3-884a-404c-aa36-e0b37070c157`(18:04:16 시작, 18:04:38에 exit-confirm-click으로 중단), 2회차 `1e918108-b664-45e4-a16d-aa269f4c5fa9`(18:06:58~18:08:08, 정상 완료). 취득 범위: 2026-07-06 18:04:00~18:13:00 JST(web + api).

| 시각(JST) | 소스 | 이벤트 | 비고 |
| --- | --- | --- | --- |
| 18:04:16.580 | FE | `audio_env_snapshot`(gum_success) | 1회차 튜토리얼(99821ede) 시작 전 |
| 18:04:16.720 | FE | `audio_env_snapshot`(constraints_applied) | |
| 18:04:16.736 | FE | `audio_env_snapshot`(ctx_created) | |
| 18:04:16.573〜16.658 | FE | `vtt_ws_open` / `vh_speaking_start`（99821ede） | |
| 18:04:38.125 | FE | `exit-confirm-click`(sessionId=99821ede, interviewElapsedTime=0:43) | vh_speaking_end/mic_level_summary는 기록되지 않은 채 종료 |
| 18:04:39.502 | FE | `vtt_ws_close`（99821ede, code 1005, clean） | |
| 18:04:40.308 / 18:05:34.429 / 18:06:54.306 | FE | `audio_env_snapshot`(ctx_created) | select-interviewer / enter-name / config-check의 각 설정 화면 전이 시에 기록 |
| 18:06:55.321 | FE | `audio_env_snapshot`(gum_success) | 2회차 튜토리얼(06ef5c15) 시작 전 |
| 18:06:55.360 | FE | `audio_env_snapshot`(constraints_applied) | |
| 18:06:58.195〜58.352 | FE | `vtt_recorder_created` / `vtt_ws_open`（06ef5c15） | |
| 18:06:58.685 | BE | `interview_response` response（turn=0, post_section=greeting_tutorial） | user_id=548a5c3a |
| 18:07:19.755 | FE | `mic_level_summary`（segment=vh_speaking, duration=21093ms, rms_min/avg/max=0/0/0） | |
| 18:07:24.672 | BE | `interview_response` response（turn=1, post_section=audio_check_speaker） | |
| 18:07:25.947 | FE | `mic_level_summary`(segment=user_turn, duration=6190ms, rms_min/avg/max=0/0.0184/0.1708) | 정상(음성 있음) |
| 18:07:32.335 | FE | `mic_level_summary`（segment=vh_speaking, duration=6398ms, rms=0/0/0） | |
| 18:07:38.035 | BE | `interview_response` response（turn=2, post_section=audio_check_name） | |
| 18:07:38.977 | FE | `mic_level_summary`(segment=user_turn, duration=6610ms, rms_min/avg/max=0/0.0372/0.3504) | 정상(음성 있음) |
| 18:07:53.149 | FE | `mic_level_summary`（segment=vh_speaking, duration=14187ms, rms=0/0/0） | |
| 18:07:59.600 | BE | `interview_response` response(turn=3, post_section=closing_tutorial, is_finished=True) | 튜토리얼 완료 |
| 18:08:00.179 | FE | `mic_level_summary`(segment=user_turn, duration=6998ms, rms_min/avg/max=0/0.0257/0.348) | 정상(음성 있음) |
| 18:08:08.748 | FE | `vtt_ws_close`（06ef5c15, code 1005, clean） | |
| 18:08:10.170 | FE | `vtt_recorder_created`(508b7e1f) | **gum_success / ctx_created / constraints_applied는 기록 없음**(본 면접 세션 시작 시의 audio_env_snapshot 계열 이벤트는 0건) |
| 18:08:10.225 | BE(WS) | `WebSocket /ws/speech_recognition/stream` accepted / connection open | |
| 18:08:10.290 | FE | `vtt_ws_open`（508b7e1f） | |
| 18:08:11.346 | FE | `vh_speaking_start`（508b7e1f） | |
| 18:08:11.382 | BE | `interview_response` request(turn=0) | 튜토리얼과 동일한 고정 인사문 |
| 18:08:11.645 | BE | `interview_response` response(turn=0, post_section=greeting) | user_id=548a5c3a. **이 turn=0 응답 이후, 취득 범위 끝(18:12:57)까지 user_id=548a5c3a에 대한 `interview_response` 요청/응답은 1건도 존재하지 않는다** |
| 18:08:17.108~18:09:18.320 | BE | Audio Timeout Error(code 11) 총 13회(약 3~7초 간격) | 508b7e1f의 WS 구간 중에 기록 |
| 18:08:30.744 | FE | `vh_speaking_end`（508b7e1f） | |
| 18:08:30.766 | FE | `mic_level_summary`（segment=vh_speaking, duration=19400ms, rms=0/0/0） | |
| (해당 없음) | BE | `synthesize_speech` | turn=0 응답(인사)에 대응하는 `synthesize_speech` 호출은 취득 범위 안에서 발견되지 않음(0건. 1번째 764f8610과 동일 패턴) |
| 18:09:20.588 | FE | `exit-confirm-click`(sessionId=508b7e1f, interviewElapsedTime=1:09) | 사용자 조작에 의한 클릭 이벤트로 로그에 기록되어 있다 |
| 18:09:20.807 | BE(WS) | connection closed | |
| 18:09:21.269 | FE | `mic_level_summary`(segment=user_turn, duration=50056ms, rms_min/avg/max=0/0/0) | path는 이미 `/interview-results/custom/company2/508b7e1f-...`로 바뀌어 있다(이벤트 발생 시점에 결과 화면으로 전이 완료) |
| 18:09:21.675 | BE(WS) | `WebSocket disconnected` | |
| 18:09:21.923 | FE | `vtt_ws_close`（508b7e1f, code 1005, clean） | |
| 18:09:22.980 | BE(WS) | `WebSocket /ws/speech_recognition/stream` accepted / connection open | |
| 18:09:23.052 | FE | `vtt_ws_open`(508b7e1f) | path는 `/interview-results/...`. 취득한 web 로그(18:04:17~18:12:17) 범위 안에서, 이 user_id에 대한 type=error 로그 항목은 0건 |

#### 확정 사실 갱신과 방향성 정리(bug-analyst / Phase 2)

**이번 로그 수집으로 새로 확정된 사실**(로그에 적혀 있는 것):

1. Android 2건(`764f8610` / `508b7e1f`) 모두 **turn=0(인사)의 `interview_response`는 정상적으로 왕복했지만**(764f8610: 17:50:21.533 / 508b7e1f: 18:08:11.645, 둘 다 post_section=greeting), **turn=1 이후의 `interview_response`가 백엔드에 1건도 도달하지 않았다**(취득 범위 끝까지 0건. silence=True의 「...。」 강제 진행 요청을 포함해 전무). → iPhone(§4-1)이 무음이어도 매 턴 「...。」를 보내 24턴을 완주한 것과 **대조적**.
2. 두 건 모두 turn=0 인사에 대응하는 `synthesize_speech` 호출이 취득 범위 안에 존재하지 않는다(0건).
3. 마이크 무음 시그니처(본 면접 세션에서 `gum_success` 누락·`mic_level_summary` RMS 완전 제로·튜토리얼은 RMS 정상)는 iPhone(§4-1)과 동일. 특히 2번째 건은 「튜토리얼(06ef5c15) 정상 → 본 면접(508b7e1f)에서 gum_success 누락·RMS 제로」의 전이를 동일 파일 안에서 명확히 확인할 수 있었다.
4. 2번째 건은 18:09:20.588에 `exit-confirm-click`(interviewElapsedTime=1:09)이 기록되고 그 직후 결과 화면으로 전이 = **지원자의 수동 종료**. 1번째 건은 캐시 web 로그(~17:52)에 `exit-confirm-click`이 없고, 17:51:49(본 면접 시작 약 69초 후)에 `/interview-results/...764f8610`으로 전이한 기록뿐이어서, **전이 계기(수동 종료인지 자동 전이인지)는 로그상 특정되지 않음**.

**방향성 정리(사실 기반·원인은 단정하지 않음 / Phase 3에서 검증)**:

- 무음 시의 「...。」 강제 진행 요청은 **프론트의 무음 재촉 타이머(7.5초)를 시작점으로 프론트가 `interview_response`를 송신하는** 것(§4-1·iPhone 사례에서 확인된 동작). 그 turn=1 이후의 요청이 백엔드에 전혀 도달하지 않은 이상, 데이터는 「**백엔드가 응답하지 않았다**」가 아니라 「**프론트가 요청을 보내지 않았다(또는 송신 전에 실패했다)**」는 방향을 가리킨다. → Android Chrome 쪽에서 무음 재촉/강제 진행이 발생하지 않았음을 시사하는 재료.
- 다만 「프론트의 타이머가 발동하지 않았는지」「발동했지만 송신에 실패했는지」는 api + web 로그만으로는 **구분 불가**(FE console 상세/코드 확인이 필요 = Phase 3의 범위).

**새로운 미확정 사항**:

1. Android Chrome에서 무음 재촉(7.5초) → 강제 진행의 `interview_response`가 turn=1 이후 왜 송신되지 않았는가. §5-보충의 코드 조사는 iPhone의 「무음화」까지이며, **강제 진행의 platform 차이(iPhone은 도달 / Android는 도달하지 않음)는 미조사**.
2. 1번째 건(764f8610)의 결과 화면 전이 계기(수동 exit인지 자동인지). 캐시 web 로그 범위(~17:52)에서는 특정되지 않음.
3. 「iPhone은 매 턴 『...。』가 도달 / Android는 도달하지 않음」의 차이가 동일한 근본 버그(마이크 무음화)의 다른 발현인지, 독립된 프론트 문제(강제 진행 로직의 platform 차이)인지. 기지 버그와는 별개의 두 번째 논점으로 Phase 3에서 원인 구분이 필요.

### 4-4b. 원본 로그

`.claude/logs/`(모두 app2-dev):

- api(2026-07-07, iPhone 12:12~): `20260707122241_app2-dev_api.json`(12:12:21~12:16:26) / `20260707122333_app2-dev_api.json`(12:16:26~12:19:57) / `20260707122535_app2-dev_api.json`(12:19:57~)
- web stdout(2026-07-07, iPhone 12:12~): `20260707122248_app2-dev_web.json`(12:12:00~12:19:28) / `20260707122539_app2-dev_web.json`(12:19:28~)
- Android 재현·1번째 764f8610(§4-4) web: `20260706174922_app2-dev_web.json` / `20260706175206_app2-dev_web.json`(2026-07-06 17:45~17:52 JST·기존 캐시를 재사용)
- Android 재현·1번째 764f8610 api(신규 취득, 2026-07-06 17:48:00~17:54:00 JST): `20260707141125_app2-dev_api.json`(17:48:03~17:49:54, 1000건) / `20260707141236_app2-dev_api.json`(17:49:54~17:50:57, 403건) / `20260707141244_app2-dev_api.json`(17:51:00~17:52:30, 728건) / `20260707141254_app2-dev_api.json`(17:52:30~17:53:57, 550건)
- Android 재현·2번째 508b7e1f web(신규 취득, 2026-07-06 18:04:00~18:13:00 JST): `20260707141727_app2-dev_web.json`(18:04:17~18:12:17, 977건)
- Android 재현·2번째 508b7e1f api(신규 취득, 2026-07-06 18:04:00~18:13:00 JST): `20260707141745_app2-dev_api.json`(18:04:02~18:12:57, 816건)

**사용한 쿼리**(ENV_KEY는 모두 `app2-dev` 고정):

```bash
# 1번째(764f8610) api: 1000건 상한 때문에 6분간을 4분할해 취득
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-07-06T17:48:00+09:00" "2026-07-06T17:54:00+09:00" 'textPayload:*'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-07-06T17:49:54+09:00" "2026-07-06T17:51:00+09:00" 'textPayload:*'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-07-06T17:51:00+09:00" "2026-07-06T17:52:30+09:00" 'textPayload:*'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-07-06T17:52:30+09:00" "2026-07-06T17:54:00+09:00" 'textPayload:*'

# 2번째(508b7e1f) web + api
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev "2026-07-06T18:04:00+09:00" "2026-07-06T18:13:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-dev "2026-07-06T18:04:00+09:00" "2026-07-06T18:13:00+09:00" 'textPayload:*'
```

※ `textPayload:*`는 Cloud Run의 액세스 로그(httpRequest만 있는 항목, 헬스 체크 등)를 제외해 1000건 상한 안에 담기 위한 필터. session_id 자체는 `interview_response` 등의 로그 본문에 나타나지 않으므로 EXTRA_FILTER로는 좁힐 수 없어, 시간대를 분할해 전체 건수를 취득한 뒤, 사후에 `user_id` / gs:// 저장 경로 안의 session_id 문자열로 대조했다(복수 세션이 같은 dev 환경에 동시에 존재하므로, user_id와 session_id의 대응은 web 로그의 `jsonPayload.metadata.session_id`/`user_id`로 개별 확인 완료).

---

## 5. 추측(미확정·Phase 3에서 검증)

1. **본 면접 세션이 getUserMedia를 다시 취득하지 않고 있다**(`gum_success` 누락이 근거). 튜토리얼에서 취득한 MediaStream / AudioContext를 돌려쓰고 있다
2. 튜토리얼 종료 시의 뒷정리(MediaRecorder stop / AudioContext close / track.stop 등) 또는 iOS Safari의 스트림 돌려쓰기 제약으로, 전환 시점에 음성 트랙이 무음화(muted or ended)되었다
3. 경로가 `/interview/mobile/custom/company2` → `/interview/mobile/custom/company2/e81b37ee-...`로 클라이언트 전이하고 있어, 스트림은 context / store를 통해 route를 넘어 유지되고 있을 가능성이 높다(`useMediaStream` 주변)

### 5-보충. Phase 3 코드 조사 결과(code-researcher)

전제: 확정 사실(§4)과 모순되는 내용은 채택하지 않았다. file:line은 실제 파일을 Read/Grep으로 확인 완료. 추가로 원본 로그(`.claude/logs/20260707122248_app2-dev_web.json` / `20260707122539_app2-dev_web.json`)를 `event_type`으로 재집계해 코드상의 가설과 대조했다(상세는 각 항목에 기재).

#### A. 튜토리얼→본 면접 세션 전환의 코드 경로 — 확신도: **코드로 단정할 수 있었다**

- 튜토리얼은 `src/app/interview/mobile/tutorial/[sessionId]/page.tsx:12-47`(`MobileTutorialInterviewPage`, `isTutorialMode={true}`를 `MobileInterviewScreen`에 전달)에서 렌더링된다.
- 튜토리얼 종료 시의 리다이렉트는 `MobileInterviewScreen`의 `handleRedirect`. `isTutorialMode` 분기에서 `interviewConfig?.interviewUrl`(company2의 경우 `/interview/mobile/custom/company2`로 상정)로 `pushWithQuery`(`router.push`, 클라이언트 전이)한다. `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx:592-598`, `src/hooks/use-navigation-with-query.ts:50-56`. 호출원은 튜토리얼 완료 모달의 「시작하기」 버튼(`TutorialCompletionModal`의 `onStart`, `interview-screen-mobile.tsx:789-794` / `src/components/features/tutorial-completion-modal/tutorial-completion-modal.tsx:23-25`).
- push 대상인 `src/app/interview/mobile/custom/[company]/page.tsx:11-19`는 서버 컴포넌트로, 즉시 `uuidv4()`로 새 sessionId를 생성하고 `redirectWithQuery`로 세션이 붙은 URL(`/interview/mobile/custom/company2/{newSessionId}`)로 다시 리다이렉트한다.
- 본 면접 세션은 `src/app/interview/mobile/custom/[company]/[sessionId]/page.tsx:11-59`(`MobileCustomCompanyInterviewPage`, `isTutorialMode`는 전달되지 않아 기본값 `false`)에서 렌더링된다.
- 이에 따라 「`tutorial/[sessionId]` 페이지 → `custom/[company]/[sessionId]` 페이지」라는 **다른 라우트 세그먼트로의 전이**가 발생하고, 페이지 내 컴포넌트 `MobileInterviewScreen`은 완전히 언마운트→재마운트된다.
- 로그 재집계(`event_type` 단위)에서 `vtt_recorder_created` / `vtt_ws_open`은 **12:12:21.20(튜토리얼)과 12:13:38.79/.88(본 면접)에 각 2회** 기록되어 있는 반면, `audio_env_snapshot`(`gum_success`/`constraints_applied`/`ctx_created`)은 **12:12:08~12:12:20의 초기화 단계에만 존재한다**(12:13:38 전후에는 0건). 이는 A의 코드 구조(B 참조)와 완전히 정합한다.

#### B. MediaStream / AudioContext / MediaRecorder의 라이프사이클 — 확신도: **계층 구조는 코드로 단정할 수 있었다** / **무음화로의 인과는 코드가 강하게 시사한다**

- `useMediaStream`은 모듈 변수가 아니라 **React Context**(`MediaStreamContext`). 실체는 `MediaStreamProvider`. `src/hooks/use-media-stream.ts:1-46`, `src/app/providers/media-stream-provider.tsx:40-47,81`.
- `MediaStreamProvider`는 **`src/app/interview/mobile/layout.tsx:1-9`**라는 layout(page가 아님)에 배치되어 있다. Next.js App Router에서 공통 layout은 하위 페이지 전이(세그먼트 변경)를 넘어 언마운트되지 않는다. `tutorial/[sessionId]`와 `custom/[company]/[sessionId]`는 모두 이 layout의 자식이므로, 전이 중에도 계속 마운트된 상태다.
- `MediaStreamProvider`가 `getUserMedia`를 호출하는 것은 `initializeStream()`이라는 `useEffect` 하나(의존 배열 `[status, session?.user?.email, getValue, acquireStream]`)뿐. `src/app/providers/media-stream-provider.tsx:198-262`. 로그인 중에는 `status`/`email`이 변하지 않으므로, 이 effect는 **브라우저 세션 전체에서 1회만** 실행된다. → 본 면접 세션 시작 시에 `gum_success`/`constraints_applied`가 다시 취득되지 않는 이유가 여기에 있다.
- 마찬가지로 `ctx_created`를 내는 `AudioContextProvider`도 더 상위의 공통 조상인 `src/app/interview/layout.tsx:1-12`에 배치되어 있으며, `AudioContext` 생성 useEffect(`src/app/providers/audio-context-provider.tsx:51-66`)도 빈 배열 의존이라 1회만 실행된다.
- 한편 `vtt_recorder_created`/`vtt_ws_open`을 내는 `useSpeechToText`는 **페이지 레벨의 `MobileInterviewScreen`** 안에서 호출되는 훅(`interview-screen-mobile.tsx:404-412`). 페이지가 매번 언마운트/재마운트되므로 `initializeSpeechRecognition`(`use-speech-to-text.hook.ts:627-741`, 마운트 시 1회 실행: `:924-928`)은 세션마다 매번 새로 실행되어 새 `MediaRecorder`/WebSocket을 만든다.
- `useMediaStream({ optional: true })`(`use-speech-to-text.hook.ts:53`)의 `optional: true`는 「`MediaStreamContext`가 없는 경우에 null을 반환하는」 가드이며, 「새로 취득할지 기존 것을 쓸지」를 전환하는 분기가 아니다. **이 hook 자체에는 getUserMedia를 호출하는 코드가 존재하지 않으며**, 취득은 항상 상위 layout의 `MediaStreamProvider.acquireStream`(단 1회)에 맡겨져 있다. `src/hooks/use-media-stream.ts:12-46`.
- 클린업: `MediaStreamProvider.initializeStream`의 cleanup(`stopStreamTracks(userStreamRef.current)`, `media-stream-provider.tsx:255-261`)은 의존 배열이 변하거나 layout 자체가 언마운트될 때만 실행된다. 튜토리얼→본 면접 전이 중에는 layout이 언마운트되지 않으므로, **이 전이에서는 track.stop()이 호출되지 않는다**(§5-2의 「튜토리얼 종료 시의 뒷정리로 track이 stop된다」는 가설은 이 경로에 관해서는 코드상 부정적). `AudioContextProvider`의 `ctx.close()`(`audio-context-provider.tsx:58-60`)도 마찬가지로 호출되지 않는다. `useSpeechToText` 쪽의 cleanup(`cleanupSpeechRecognition`, `use-speech-to-text.hook.ts:776-780`)은 `MediaRecorder.stop()`만 수행하며, 바탕이 되는 `MediaStreamTrack`에는 영향이 없다.

#### C. 무음화가 일어날 수 있는 구체적 지점 — 확신도: **구조는 코드가 강하게 시사한다** / **iOS 쪽에서 영구 게이트화하는 이유는 코드로 확인할 수 없어 추가 로그 필요**

- 본 면접 세션의 새 `MediaRecorder`는 튜토리얼에서 이어받은 **동일한 `MediaStreamTrack` 객체**를 래핑해 만들어진다: `use-speech-to-text.hook.ts:646` `userStream.getAudioTracks()` → `:652` `new MediaStream(audioTracks)` → `:672` `new MediaRecorder(audioOnlyStream, recorderOptions)`. `userStream`은 `useMediaStream({ optional: true })`(`:53`)를 통해 취득한, layout에 계속 유지되는 동일 인스턴스(B절).
- `use-speech-to-text.hook.ts:474-483`에 「이탈 직후에는 MediaStream이 ended이므로 start()가 NotSupportedError가 된다」는 것에 대한 방어 코드(`tracksLive` 체크, PR `2fda6999a`)가 이미 존재하지만, 이는 탭 이탈 시의 ended track 대책이며, 이 건(페이지 내의 일반 전이)은 이 분기 조건(track ended)에 해당하지 않을 가능성이 높다.
- 원본 로그를 `event_type`으로 재집계한 결과, `AUDIO_CTX_STATE_CHANGE`(`logCtxStateChange`, `audio-context-provider.tsx:74-84`)도 `AUDIO_ROUTE_CHANGE`(`track_mute`/`track_unmute`/`track_ended`, `media-stream-provider.tsx:152-163`)도 **세션 전체를 통틀어 1건도 기록되어 있지 않다**. 즉:
  - 공유 `AudioContext`의 state는 한 번도 변하지 않았다(`running` 그대로). → 「AudioContext가 suspended 상태 그대로」라는 가설은 로그상 부정적.
  - 원래 `MediaStreamTrack`의 `muted`/`unmuted`/`ended` DOM 이벤트도 한 번도 발생하지 않았다. → RMS=0화는 W3C `track.muted` 플래그의 토글로는 관측되지 않았다.
- 여기에 더해 `mic_level_summary`의 실측값(본 면접 세션 시작 직후): 12:13:40 `user_turn` 1063ms에서 `rms_min/avg/max`가 **모두 정확히 0**, 이후의 `vh_speaking`/`user_turn` 구간도 모두 0(`20260707122539_app2-dev_web.json` 확인). 튜토리얼 중의 같은 종류 구간(예: 12:13:06 `user_turn` `rms_avg=0.0099`, 12:13:27 `user_turn` `rms_avg=0.0015`)에서는 항상 미세한 노이즈 플로어가 실려 있었던 데 비해, 본 면접 세션에서는 완전한 제로가 계속되고 있어, 「사용자가 단지 조용했다」보다 「신호 경로가 실제로 끊겨 있다」는 것을 시사한다.
- 이상에서, 「돌려쓴 동일 트랙을 새 `MediaRecorder`/`AnalyserNode`가 붙잡고 있다」는 구조는 코드로 확인할 수 있지만, 왜 iOS 쪽에서 그 음성 경로가 (§4-3의 일반적인 턴 간 게이트와 달리) 본 면접 세션의 모든 턴에 걸쳐 영구적으로 무음인 채가 되었는지는 애플리케이션 코드만으로는 설명할 수 없다(iOS Safari의 WebKit 내부 Audio Session 동작에 의존할 가능성이 높으며, 브라우저 쪽 추가 검증이 필요).

#### D. mic_level_meter와 진단 로그 — 확신도: **측정 대상은 코드로 단정할 수 있었다** / **0의 의미 구분은 코드로는 불가, 로그 상황으로는 track설이 우세**

- `useMicLevelMeter`는 공유 `AppAudioContext`(`AudioContextProvider` 유래, `use-mic-level-meter.hook.ts:61-63`)의 `createMediaStreamSource(audioOnlyStream)` → `AnalyserNode`(`fftSize=2048`)를 거쳐 RMS를 계측한다. `audioOnlyStream`은 C절과 같은, `useSpeechToText`가 만드는 `new MediaStream(audioTracks)`. `src/hooks/use-mic-level-meter.hook.ts:90-121`.
- 코드상, RMS=0.0000이 「트랙이 죽어 있는(무음 신호)」 것인지 「AudioContext가 suspended라서 `AnalyserNode`가 그래프를 진행시키지 않는」 것인지는 `getFloatTimeDomainData`의 반환값만으로는 **구별할 수 없다**(둘 다 같은 0 배열을 반환할 수 있다).
- 다만 C절에서 본 대로, `AudioContextProvider`의 `statechange` 리스너(state 전이를 빠짐없이 포착하는 설계, `audio-context-provider.tsx:70-84`)에서 나오는 `AUDIO_CTX_STATE_CHANGE` 이벤트가 이번 로그에 1건도 없다. 이 리스너가 기능하고 있다면 suspended화는 반드시 기록될 것이므로, 소거법적으로 「AudioContext 쪽이 아니라 track 쪽의 신호 자체가 무음」일 가능성이 로그 상황과 더 정합한다(다만 직접적인 확정 증거가 아니라 정황 증거).

#### 무음화의 가장 유력한 메커니즘(코드 + 로그 대조에 의한 요약)

1. `/interview/mobile/layout.tsx`(`MediaStreamProvider`)와 `/interview/layout.tsx`(`AudioContextProvider`)는 튜토리얼과 본 면접에서 공유되는 layout이며, Next.js App Router의 사양상 튜토리얼→본 면접 전이에서는 **언마운트되지 않는다**. 따라서 `getUserMedia`/공유 `AudioContext` 생성은 브라우저 세션 중 1회뿐이고, 본 면접 세션은 튜토리얼에서 취득한 **동일한 MediaStream / MediaStreamTrack / AudioContext**를 그대로 이어받는다(B절, 로그의 `gum_success`/`ctx_created`가 1회뿐인 사실과 정합).
2. 한편 `MobileInterviewScreen`(`useSpeechToText` 포함)은 페이지 레벨 컴포넌트로, tutorial 페이지→custom 페이지라는 다른 세그먼트로의 전이에 의해 완전히 재마운트되며, **새 `MediaRecorder`/WebSocket**을 1에서 이어받은 동일 트랙에 대해 매번 생성한다(A·C절, 로그의 `vtt_recorder_created`/`vtt_ws_open`이 2회씩 있는 사실과 정합).
3. 튜토리얼 종료 직후(VH의 「튜토리얼은 이상입니다」 TTS 재생 직후이자 사용자가 「시작하기」를 탭한 직후)라는, iOS의 마이크 게이트(§4-3, VH 발화 중에 RMS가 0이 되는 기지 동작)가 아직 완전히 해제되지 않았거나 재협상이 필요한 타이밍에, 새 `MediaRecorder`/`AnalyserNode`가 동일 트랙에 다시 연결된다. company3(단일 세션·페이지 재마운트 없음)에서는 이 「트랙 재연결」 자체가 발생하지 않으므로, 일반적인 턴 간 게이트 해제 사이클이 그대로 계속 기능해 무음화가 고정되지 않는다.
4. 본 면접 세션에서는 이 재연결 타이밍에 고정된 무음 상태가 이후 iOS 쪽에서 두 번 다시 해제되지 않았다(`track_mute`/`track_unmute`/`ctx_state_change` 어느 것도 기록되지 않았으므로 W3C 수준의 플래그 변화로는 보이지 않는, 더 저수준의 OS Audio Session 동작으로 생각된다). 이 「왜 고정되어 두 번 다시 해제되지 않는가」 부분은 이 저장소의 애플리케이션 코드로는 설명이 되지 않으며, iOS Safari 쪽 동작으로서 추가 검증이 필요.

#### 수정 방침 후보(열거만·최종 판단은 bug-analyst)

- **후보 1**: 튜토리얼→본 면접 전이 시에 `MediaStreamProvider.replaceStream`(`media-stream-provider.tsx:265-294`, 기존의 「면접 중 디바이스 전환」 메커니즘)을 명시적으로 호출해 `getUserMedia`를 강제로 다시 취득한다(= 튜토리얼 종료를 「디바이스 전환」에 상당하는 이벤트로 취급). 영향 범위: `MediaStreamProvider`를 이용하는 모든 화면(`/interview/*` 하위)에 영향을 줄 수 있지만, `replaceStream` 자체는 기존 API이고 호출 타이밍을 늘릴 뿐이므로, company3(튜토리얼 없음·페이지 전이 없음)는 「본 면접 시작 전에 replaceStream을 한 번도 호출하지 않으므로」 영향이 없도록 하는 설계가 가능.
- **후보 2**: 튜토리얼→본 면접 전이 자체를 「다른 라우트로의 client 전이」가 아니라, 같은 페이지 안에서 세션 ID만 교체하는 구성으로 변경해 `MobileInterviewScreen`/`useSpeechToText`를 재마운트시키지 않는다(= `MediaRecorder`를 매번 다시 만들지 않는다). 영향 범위가 크다(라우팅 구성·URL 설계·브라우저 히스토리 동작·`useInterviewSession` 등 세션 ID에 의존하는 곳 전반에 파급).
- **후보 3**: 새 `MediaRecorder`를 생성하기 전에, 해당 트랙이 실제로 음성을 흘리고 있는지(예: 짧은 시간의 RMS 체크 또는 `track.muted` 확인)를 검사하고, 무음/muted라면 `replaceStream` 등으로 다시 취득한 뒤 레코딩을 시작하는 방어 코드를 `useSpeechToText`(`initializeSpeechRecognition`, `use-speech-to-text.hook.ts:627-741`)에 추가한다. company3 등의 단일 세션 구성에서는 보통 이 체크를 그냥 통과할 뿐이므로 부작용은 작다고 생각되지만, 체크의 타이밍·임계값에 따라서는 오검지 위험이 있다.
- 어느 후보든, company3처럼 튜토리얼이 없고 단일 세션만으로 완결되는 구성(페이지 재마운트가 발생하지 않음)에 대한 부작용 유무를 구현 전에 확인할 필요가 있다.

## 원인 분석(Phase 3 결론 · bug-analyst)

code-researcher의 코드 조사 결과(§5-보충)와 확정 사실(§4)을 대조해 근본 원인을 아래와 같이 확정한다. load-bearing한 구조(layout의 provider 배치, 초기화 useEffect의 의존성, MediaRecorder가 재사용 트랙을 잡는 지점, replaceStream의 존재)는 bug-analyst 쪽에서도 실제 파일을 재확인했다.

### 근본 원인

**직접 원인**(확도: 높음 / 코드+로그로 뒷받침)
운영 세션을 시작할 때 프런트엔드는 `getUserMedia`를 다시 호출하지 않고, 튜토리얼에서 획득한 **동일한 `MediaStreamTrack`**을 새 `MediaRecorder`와 `AnalyserNode`(mic level meter)에 다시 연결한다(`src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:646,652,655,672`). iOS Safari에서 튜토리얼 종료 직후(VH의 「튜토리얼은 이상입니다」 TTS 재생 직후 + 「시작하기」 탭 직후 = iOS 마이크 게이트가 아직 풀리지 않은 타이밍)에 이 재연결이 일어나면서 해당 트랙의 음성 신호 경로가 무음 상태로 고정됐다. 그 결과 운영 세션의 모든 user_turn에서 mic RMS=0.0000이 되고, ai-backend에서는 Google Speech Audio Timeout(code 11)이 모든 턴에서 발생해 silence=True로 강제 진행됐다(§4-1과 정합).

**배경 원인**(확도: 높음 / 코드로 단정)
`MediaStream`을 보유하는 `MediaStreamProvider`는 `src/app/interview/mobile/layout.tsx`에, `AudioContext`를 보유하는 `AudioContextProvider`는 `src/app/interview/layout.tsx`라는 「튜토리얼과 운영 세션이 공유하는 layout」에 배치되어 있다. Next.js App Router 사양상 `tutorial/[sessionId]` → `custom/[company]/[sessionId]`의 다른 라우트 전환에서도 layout은 언마운트되지 않으며, `getUserMedia` / `AudioContext` 생성은 브라우저 세션 중 1회뿐이다(`src/app/providers/media-stream-provider.tsx:198-262`의 useEffect 의존성 `[status, session?.user?.email, getValue, acquireStream]`은 로그인 중에는 바뀌지 않는다). 반면 `MobileInterviewScreen` / `useSpeechToText`는 페이지 레벨에서 매번 다시 마운트되어 `MediaRecorder`를 새로 만든다. 이 「**provider는 유지 / recorder는 재생성**」의 비대칭이 iOS에서 문제가 되는 동일 트랙 재연결을 만든다. company3(튜토리얼 없음·단일 세션)에서는 이 재마운트/재연결이 일어나지 않고 통상의 턴 간 게이트 해제 사이클이 계속 동작하므로 발생하지 않는다(§4-2와 정합). 로그상 `gum_success`/`ctx_created`/`constraints_applied`가 초기화 단계에만 있고 운영 세션 시작 시에는 빠져 있다는 사실은 이 구조의 직접적인 귀결이다.

**미해명 사항**(확도: 낮음 / 애플리케이션 코드 밖·검증 필요)
- iOS Safari가 왜 이 재연결 타이밍에서 마이크 게이트를 **영구히 해제하지 않는가**. `track.muted/unmuted/ended`(`AUDIO_ROUTE_CHANGE`)도 `AudioContext.statechange`(`AUDIO_CTX_STATE_CHANGE`)도 세션 전체에서 0건이어서 W3C 레벨의 플래그 변화로는 관측되지 않았으며, WebKit 내부의 OS Audio Session 동작으로 추정된다. 애플리케이션 코드만으로는 설명할 수 없다.
- RMS=0.0000이 「트랙 쪽 신호 소실」인지 「`AnalyserNode`가 그래프를 진행시키지 않은 것」인지의 결정적 확정. 정황 증거(`AUDIO_CTX_STATE_CHANGE` 전무 = ctx는 running 유지)상 트랙 쪽이 우세하지만 직접 확정은 아니다.

### 재현 조건(확정 사실에서 정리)
튜토리얼이 있는 구성(`greeting_tutorial`~`closing_tutorial`의 별도 세션) → 운영 세션으로의 **다른 라우트 client 전환**, 그리고 **iOS Safari**. 같은 단말·같은 사용자라도 company3(튜토리얼 없는 단일 세션)에서는 재현되지 않는다(§4-2). 이 건은 1/1 관측이지만 위의 구조적 트리거가 갖춰지면 발생할 수 있다고 본다.

### 로그 부족 판정
애플리케이션 코드 레벨의 근본 원인(동일 트랙을 다시 획득하지 않고 돌려쓰는 비대칭 구조)은 **특정 완료**했고 이를 직접 바로잡는 수정 방침(§6 후보 A)도 서 있으므로, 현시점에서는 log-planter로 이행할 필요가 없다고 판단한다. 다만 직접 원인 중 「iOS가 게이트를 영구화하는 이유」는 코드 밖 요인이므로, 수정으로 실제 해소되는지는 QA 실기기 재테스트 확인이 필수다. **재테스트에서 후보 A로 해소되지 않는 경우에 한해** §6의 「추가 로그」를 심고 log-planter에 인계한다.

---

## 6. 대응 방침

구현·테스트는 이 에이전트의 담당 밖이다(task-manager 이후). 아래는 방침 제시만 한다.

### 후보 A(권장·1순위): 운영 세션 시작 시 getUserMedia를 강제로 다시 획득(기존 replaceStream 활용)

- **수정 대상**: `src/app/providers/media-stream-provider.tsx`의 기존 `replaceStream`(`:265-294`)과 그 호출 트리거(튜토리얼 완료 후 운영 세션 첫 마운트 시 = 운영 `MobileInterviewScreen` 마운트 시, 또는 `useSpeechToText.initializeSpeechRecognition`(`use-speech-to-text.hook.ts:627-741`) 실행 전).
- **수정 내용(방침만·코드는 작성하지 않음)**: 운영 세션 시작 시 기존 트랙을 그대로 돌려쓰지 않고, `replaceStream` 상당의 처리로 `getUserMedia`를 다시 호출해 새 트랙으로 `MediaRecorder` / `AnalyserNode`를 초기화한다. 확정 사실 「운영 세션에서 `gum_success` 누락」의 구조를 직접 바로잡아 iOS의 재연결 문제를 회피한다.
- **영향 범위**: `MediaStreamProvider` 아래의 모든 `/interview/*` 화면. 다만 트리거를 「튜토리얼 완료 → 운영 세션 전환」 경로로 한정하면 company3 등 튜토리얼 없는 구성은 재획득 트리거를 타지 않아 **영향 없음**으로 만들 수 있다.
- **회귀 리스크 / test-implementer 관점**: (1) 튜토리얼이 있는 운영 세션 시작 시 새 `getUserMedia`가 실행되고 새 트랙으로 `MediaRecorder`가 만들어질 것, (2) 튜토리얼 없는 구성(company3)에서 불필요한 재획득이 실행되지 않을 것, (3) 재획득 시 디바이스 선택(Redis의 `selectedMic`)이 이어질 것, (4) 재획득 중 로딩/권한 재요청이 UX를 해치지 않을 것.
- **남는 불확실성**: 직접 원인인 iOS의 영구 게이트화는 코드 밖 요인이므로, 이 수정으로 해소되는지는 QA 실기기 재테스트 확인이 필수다.

### 대체 후보

- **후보 B(근본 해결·영향 큼)**: tutorial → 운영 세션을 다른 라우트 전환이 아니라 같은 페이지 안에서 sessionId를 교체하는 방식으로 바꿔 `MobileInterviewScreen` / `useSpeechToText`가 다시 마운트되지 않게 한다(`MediaRecorder`를 매번 새로 만들지 않음). 라우팅·URL 설계·브라우저 이력·`useInterviewSession` 등 세션 ID 의존 지점 전반에 파급되므로, 최소 diff 원칙에 따라 1순위로 하지 않는다(별도 PR 수준).
- **후보 C(방어·후보 A의 폴백)**: `initializeSpeechRecognition`(`use-speech-to-text.hook.ts:627-741`)에서 `MediaRecorder`를 생성하기 전에 트랙의 생존/무음 체크(`readyState` / `muted` / 단시간 RMS)를 하고, 이상이 있을 때만 `replaceStream`으로 다시 획득한 뒤 시작한다. company3 등에서는 보통 그대로 통과하지만, 임계값·타이밍에 따라 오탐 리스크가 있으므로 단독보다는 후보 A와의 병용이 바람직하다.
- **완화책(독립 구현 가능·근본 해결은 아님)**: `mic_level_summary`가 일정 시간 전부 0인 것을 감지하면 지원자에게 「마이크가 인식되지 않을 가능성」을 경고하고 새로고침/재허용을 안내한다. 「운영 면접이 통째로 성립하지 않는」 최악의 경우에 대한 피해 경감이 된다.

### 원인 확정을 마무리할 추가 로그(후보 A가 QA에서 해소되지 않은 경우만)

- 운영 세션의 `initializeSpeechRecognition`에서 `MediaRecorder` 생성 직전(`use-speech-to-text.hook.ts:646` 부근)에 재사용 트랙의 `readyState` / `muted` / `getSettings()`를 진단 로그로 남긴다 → 「track은 live지만 무음(iOS 게이트)」인지 「track ended」인지 확정할 수 있다.
- 이것이 필요해진 시점에 **log-planter에 인계한다**(이 Phase 3에서는 미착수).

### 최소 diff 원칙

후보 A는 기존 `replaceStream`의 호출 타이밍을 추가하는 것이 중심이다. 부수 리팩터링(provider 구조 변경·라우팅 재설계 = 후보 B)은 별도 PR로 분리한다.

---

## 제2 논점: Android에서 무발화 시 강제 진행이 발화하지 않음(Phase 3 조사)

주 버그(마이크 무음화 = §5-보충·원인 분석)와는 별개로, Phase 2에서 확정한 제2 논점 「**Android Chrome에서는 마이크 무음 시 『무발화 재촉→강제 진행』이 발화하지 않아 면접이 인사(turn=0)에 멈춘 채로 남는다**」(§4-4 미확정 사항 1·3)를 코드 조사했다.

- 확정 사실(§4-4): iPhone(e81b37ee)은 무음이어도 무발화 재촉 타이머를 시작점으로 하는 `interview_response`(text「...。」)가 **매 턴 도착해 24턴 완주**했다. Android 2건(764f8610 / 508b7e1f)은 **turn=0(인사)의 interview_response는 왕복에 성공했지만 turn=1 이후의 interview_response가 백엔드에 1건도 도달하지 않았다**(「...。」를 포함해 0건). 두 건 모두 `vh_speaking_end`(인사 재생 완료)는 발화했고, 이후 user_turn이 50~69초 동안 RMS 0으로 이어졌으며, Audio Timeout Error(STT에 음성 바이트가 도착하지 않음)가 3~7초 간격으로 계속 발생했다.
- 조사 담당: code-researcher(메인 작업 트리 `src`를 판독. `docs/worktrees/`는 미사용) + bug-analyst가 load-bearing한 구조(FSM의 switch, `clearAllTimers` 경로, `onSpeechStartCallback`의 고정 volume, `turnRef` 증가, `execVirtualHumanResponse` 가드, `VH_STOPS_SPEAKING`의 타이머 설정)를 실제 파일에서 재확인했다. 모두 file:line 첨부. §4 계열의 확정 사실과 모순되는 가설은 채택하지 않는다.

### 제2-A. 무발화 재촉→강제 진행의 전체 코드 경로(코드로 단정·행 번호는 재확인 완료)

```
[VH_STOPS_SPEAKING transition callback]  interview-screen-mobile.tsx:504-519（단일 동기 함수·await/조건 분기 없음）
  :506 vhLogger.info(VH_EVENTS.VH_SPEAKING_END)   ← 이것만 Cloud Logging에 도달한다（=로그의 vh_speaking_end 출처）
  :507 clearAllTimers()                           ← 직전의 모든 타이머를 일단 해제
  :512 startVoiceToText()                         ← use-speech-to-text.hook.ts:786- 에 throw 경로 없음（code-researcher 확인）
  :516-518 silentTimerForUrgingRef = setTimeout(() => transition(VH_FORCE_START_PROCESSING), URGING_SILENT_THRESHOLD_MS)
           URGING_SILENT_THRESHOLD_MS = 7500 - 150 = 7350ms（:91）

  ↓ 7350ms 후
[FSM transition()]  use-enhanced-conversation-state-machine.hook.ts:55-140
  VH_FORCE_START_PROCESSING으로 newState가 붙는（=처리되는） 것은 3개 스테이트뿐:
    IDLE(:65) / USER_INTERRUPTS(:103-105) / VH_SPEAKING_BRIEF(:118) → VH_PRE_PROCESSING
  그 외에는 no-op:
    USER_SPEECH_CHECK는 명시적인 'do nothing'（:80, console.warn조차 나오지 않음）
    USER_SPEAKING(:74) / VH_PROCESSING(:95) / VH_PRE_PROCESSING(:88)은 catch-all의 console.warn "Unexpected state"
  newState가 null이면 :129의 if(newState) 블록에 들어가지 않아 :132-133의 transition callback은 절대 호출되지 않는다（=강제 진행 callback 미실행）

  ↓ newState가 붙은 경우에만
[VH_FORCE_START_PROCESSING callback]  interview-screen-mobile.tsx:475-485
  :477 sendMessage = sendMessageRef.current || '...。'（무음일 때는 「...。」）
  :482-484 createSendMessageRequest → addMessageToHistory → transition(VH_START_PROCESSING)（→ VH_PRE_PROCESSING/USER_SPEECH_CHECK에서 VH_PROCESSING）

  ↓ userSendMessageRequest 갱신으로 발화
[execVirtualHumanResponse]  engine1-viewer.tsx:219-276（useEffect, deps에 userSendMessageRequest :269）
  가드 :221 turnRef.current===0 return / :222 !userSendMessageRequest return / :223 getCurrentState()!=='VH_PROCESSING' return
  :227 await getDialogueRequest(...)（use-get-dialogue-request.hook.ts, MAX_RETRIES=3으로 api.indexApiInterviewResponsePost를 실행）
  :261-263 catch(error){ console.error(...) } ← 실패해도 화면에는 아무것도 나오지 않는다
```

`clearAllTimers`(:248-256, 타이머 4개 일괄 clearTimeout)의 전체 호출 경로:
- **:311**(inputUserMessage effect 내) = **도달 불가능한 데드 코드**. `setInputUserMessage`는 파일 안에서 호출되지 않아(bug-analyst 확인: :306에서 `''`를 세트하는 것뿐) `currentInputUserMessage`는 항상 비어 있고 :309에서 조기 return한다.
- **:357**(`onSpeechStartCallback`) = `volume > 10`이고 현재 state≠VH_SPEAKING일 때 성립(:352-357). **volume은 STT 쪽에서 고정값 50**(아래 B).
- **:493**(`VH_START_SPEAKING` callback) = 다음 VH 발화가 시작될 때. 강제 진행이 한 번도 성립하지 않은 단계에서는 전제가 갖춰지지 않는다.
- **:672**(언마운트 cleanup) = 페이지 재마운트 때만. 확정 사실의 50~69초 사이에 재마운트를 보여 주는 로그는 없다.

### 제2-B. turn=0은 왕복하고 turn=1+는 0건이 되는 구조(확정 사실과 정합)

- **turn=0(인사)의 interview_response는 FSM·turnRef에 의존하지 않는 별도 경로**: 신규 면접에서는 `engine1-viewer.tsx:331-342`의 else 분기에서 `getDialogueRequest(..., message:'오늘 잘 부탁드립니다. {univ}의 {username}입니다', 0, ...)`를 **fire-and-forget**으로 직접 POST한다(BE 로그 「interview_response request turn=0 text='오늘 잘 부탁드립니다…'」와 일치). 인사 음성은 같은 파일 :344 `GREETING_REQUEST`(사전 녹음 `GREETING_AUDIO_URLS`, :125-137). `ttsVersion` 기본값 v1에서는 TTS 합성을 하지 않으므로 `synthesize_speech`가 0건이다(§4-4의 0건 관측과 일치, :352-359의 v2/v2-streaming일 때만 합성). → **turn=0이 iPhone/Android 어느 쪽에서나 왕복하는 것은 당연하다**(가드를 거치지 않는 직접 전송이기 때문).
- **turn=1 이후의 interview_response는 반드시 `execVirtualHumanResponse`(가드 있음)를 경유한다**. 따라서 「turn=0 성공·turn=1+ 0건」은 「인사의 직접 전송은 살아 있지만, 그 후의 무발화 재촉→강제 진행→execVirtualHumanResponse 어딘가에서 turn=1 전송이 멈춰 있다」는 뜻이다.
- **`turnRef.current === 0` 가드(:221)는 turn=1에서는 해당하지 않는다**(= 가장 직관적인 이 용의자는 부정). `turnRef = useRef(getTurnCount())`(:213, 신규는 0)는 `handleTurnChange`(:414-423, :422에서 +1)로 증가한다. `handleTurnChange`는 `VH_START_SPEAKING` callback(:502)에서 호출된다. Android에서도 인사는 재생 완료 = FSM이 VH_SPEAKING을 통과했으므로(`VH_STOPS_SPEAKING`은 VH_SPEAKING에서만 IDLE로 전환 :109) → 그 앞 단계의 `VH_START_SPEAKING` callback이 실행되어 `turnRef`는 1이 되어 있다. 따라서 무발화 재촉 타이머가 발화하는 시점에는 `turnRef=1`·state=IDLE이어야 하며, 코드대로라면 iPhone과 마찬가지로 turn=1의 「...。」가 전송된다.

### 제2-C. 4가지 시나리오의 코드상 가능 여부 + 확정 사실과의 정합

| 시나리오 | 코드상 가능 여부 | 확정 사실과의 정합 |
| --- | --- | --- |
| **① 타이머 미설정** | **거의 부정** | `vh_speaking_end`(:506)와 타이머 설정(:516)은 같은 동기 함수 안에서 10행 차이. Android에서 `vh_speaking_end`가 나온 이상, 그 사이의 `clearAllTimers`(:507)/`startVoiceToText`(:512)가 동기 throw하지 않는 한 설정 완료 상태다(code-researcher가 :786-에 throw가 없음을 확인). 게다가 B에 의해 `turnRef=1`도 담보된다 |
| **② 설정 후 해제** | 가능하지만 **트리거 필요** | 해제 경로 중 현실적인 것은 :357(`onSpeechStartCallback`)뿐. 다만 후술하는 tension(zero-audio 상황에서 STT 이벤트가 나오는가)에 의존 |
| **③ 발화했으나 전송 실패** | 가능하지만 **확정 사실과 맞추기 어려움** | `getDialogueRequest`는 3회 재시도로 실제 POST(`use-get-dialogue-request.hook.ts`). 실패해도 BE 쪽에 수신 흔적이 남아야 한다. 확정 사실 「turn=1+가 BE에 1건도 도달하지 않음」과는, 네트워크로 보내기 전의 조기 return(`request===undefined` → :235 return 등, 모두 console.error뿐)이 아닌 한 정합하지 않는다 |
| **④ 현재 state에서 무시** | **코드상으로는 가장 일어나기 쉬움** | IDLE 이외(특히 USER_SPEAKING / USER_SPEECH_CHECK)에 있으면 VH_FORCE_START_PROCESSING은 no-op. USER_SPEECH_CHECK는 console.warn조차 나오지 않아 「로그 하나 없이 침묵」한다. 다만 IDLE에서 벗어나는 트리거가 필요(②와 연쇄) |

**②+④ 연쇄가 단독으로는 가장 정합적**(code-researcher 최유력):
```
IDLE --(onSpeechStartCallback: STT/VAD의 speech-start, volume=50 고정)--> USER_STARTS_SPEAKING
  → :357 clearAllTimers()로 urging 타이머 소멸（②）
  → 진짜 무음이라 onSpeechEndCallback（:366에서 state=USER_SPEAKING이 전제）이 발화하지 않아 USER_SPEAKING에 체류
  → 이후 VH_FORCE_START_PROCESSING이 와도 USER_SPEAKING/USER_SPEECH_CHECK에서 무시（④）
```
(다른 갈래: USER_SPEECH_CHECK 도달 후 `isSpeechContentSufficient`→`api.tokenizeApiTokenizeTextPost`(`use-speech-sufficiency-check.hook.ts:139-159`)가 ai-backend 혼잡으로 행이 걸려 USER_SPEECH_CHECK에 장시간 체류 → 같은 무시 상태에 빠진다. 보고 원문 「ai-backend 쪽에서 타임아웃이 상당히 많음」과 부합)

### 제2-D. iPhone은 동작 / Android는 미동작을 설명하는 가설(확도순·file:line)

1. **【최유력·확도 중~낮음】②+④ 연쇄(STT/VAD의 speech-start 오탐으로 IDLE 이탈 → 타이머 소멸 → 이후 무시)**
   - 트리거: `use-speech-to-text.hook.ts:328`(recognition_result 경로·`resultText`가 있으면 발화 :318) / `:460`(voice_activity `begin` 경로 :445)의 **`onSpeechStart?.(50)` 고정 volume**. 실제 마이크 RMS를 보지 않으므로 STT 서버 쪽이 result/VAD 이벤트를 한 번 내기만 해도 `onSpeechStartCallback`(:350)이 volume=50>10으로 성립해 `clearAllTimers`+`USER_STARTS_SPEAKING`이 된다.
   - platform 차이의 유래(코드 밖): `getSupportedMimeType`(`use-speech-to-text.hook.ts:601-`)은 Android/Chrome에서 `audio/webm;codecs=opus`, iOS Safari에서 `audio/mp4`를 선택하는 확정 분기다. 인코더 차이가 **ai-backend 쪽 Google STT의 result/voice_activity 발화**에 차이를 만들 가능성은 있지만, **이 동작은 이 저장소의 코드로는 확인할 수 없다(app1-ai-backend 쪽 조사 필요)**.
   - **⚠ bug-analyst가 발견한 확정 사실과의 tension(중요)**: 이 가설의 트리거(STT의 speech-start)는 **실제 음성을 필요로 한다**(`recognition_result`는 전사 = 음성이 필요 / `voice_activity begin`은 VAD = 음성 에너지가 필요). 그러나 확정 사실은 **RMS 완전 0이면서 Audio Timeout Error(BE에 음성 바이트가 도착하지 않음)가 지속**됐다는 것이다. 음성이 1바이트도 도착하지 않았다면 Google STT가 result / VAD begin을 낸다고 보기 어려워, **오탐 트리거가 zero-audio 상황에서 성립하는지는 의심스럽다**. 따라서 code-researcher의 「확도 중」을 bug-analyst는 **중~낮음으로 낮춘다**. 성립한다면 「STT WS가 잔류/오래된 result를 반환했다」 등의 한정 조건이며, 이는 api/web 로그로는 보이지 않는다.
2. **【확도 낮음~중】`isSpeechContentSufficient`의 ai-backend 호출 행으로 USER_SPEECH_CHECK에 체류(④의 다른 갈래)** — 1과 마찬가지로 우선 어떤 발화 시작/종료 쌍의 검출이 전제이므로 zero-audio의 tension을 똑같이 받는다.
3. **【부정】UA/플랫폼 분기가 코드에 있다** — `interview-screen-mobile.tsx` / `use-speech-to-text.hook.ts` / FSM에 `navigator.userAgent` 등의 분기는 grep 0건. `CHOME_TIME_DIFF`(:89)는 이름과 달리 **전 플랫폼 공통의 고정 상수**이며 iOS/Android에 같은 7350ms를 적용하므로 차이를 설명하지 못한다(code-researcher 확인·bug-analyst 추인).
4. **【확도 낮음】전송 실패 무시(③)** — `use-get-dialogue-request.hook.ts`의 조기 return(console.error뿐)이지만, turn=0의 직접 getDialogueRequest(B)가 성공했으므로 userId 등은 정상이며, Android에서만 지속적으로 성립할 근거가 약하다.

### 제2-E. bug-analyst의 총괄(확정 사실로부터의 귀결)

코드 구조는 완전히 파악했지만(제2-A/B, 행 번호 재확인 완료), **iPhone/Android에서 동일하고 플랫폼에 의존하지 않는 코드 경로**이므로 차이는 반드시 **코드 밖의 외부 이벤트/타이밍 차이**(브라우저의 MediaRecorder/STT 인코더 차이 → ai-backend STT의 이벤트 발화 차이)에서 비롯한다. 게다가 제2-D의 최유력 가설은 **확정 사실(zero-audio + Audio Timeout)과 tension**이 있어, 코드만으로는 최유력 가설을 하나로 좁힐 수 없다.

**결정적 제약**: 상태 전이·callback의 상세 로그(`## Change state:`, `【callback】VH_FORCE_START_PROCESSING` 등)는 `logWithTime`(`src/utils/log.ts`)이 **`console.log`로만 남기고 Cloud Logging에 보내지 않는다**. Cloud Logging에 도달하는 것은 `vhLogger.info`(`vh_speaking_start`/`vh_speaking_end` 등)뿐이다. 따라서 **①~④의 원인 구분은 현행 api/web 로그로는 원리적으로 불가능**하다(= 제2 논점은 「로그 부족으로 단독으로는 원인 확정 불가」에 해당).

**다만 제2 논점은 거의 확실히 주 버그(마이크 무음화)의 하류 증상**이다. 마이크가 무음이 아니면 STT가 실제 발화를 인식해 통상의 턴 진행(execVirtualHumanResponse 경유)이 성립하므로, 제2 논점의 증상(강제 진행 미발화) 자체가 발생하지 않을 것으로 보인다. 따라서,
- **권장**: 먼저 §6 후보 A(운영 세션 시작 시 getUserMedia 재획득)로 주 버그를 바로잡고 QA 실기기(Android Chrome)에서 재테스트한다. 마이크가 정상화되면 제2 논점도 자연히 소멸할 가능성이 높다.
- **제2 논점을 단독으로 확정할 필요가 생기는 것은** 후보 A 적용 후에도 「Android에서 진짜 무음일 때 강제 진행이 발화하지 않음」이 재현되는 경우뿐이다. 그때는 아래 제2-F의 추가 로그를 심고 **log-planter에 인계한다**(이 Phase 3에서는 미착수).

### 제2-F. 확정에 필요한 추가 검증(추가 로그 후보 / QA 재현 시 콘솔 확인)

추가 진단 로그(`vhLogger`로 서버에 전송 = Cloud Logging에서 보이게 하는 안·file:line):

| 추가 위치 | 내용 | 구분할 수 있는 것 |
| --- | --- | --- |
| `interview-screen-mobile.tsx:516`(타이머 설정 직후) | `vhLogger.info('urging_timer_armed', {state, turn:turnRef.current})` | ①을 완전히 부정할 수 있어 이후 시나리오로 넘어갈 수 있음 |
| `use-enhanced-conversation-state-machine.hook.ts:129`의 else 상당 | `vhLogger`로 `{event, currentState, handled:false}`를 전송 | **④(무시)를 직접 확정**(현재 이 분기는 아무것도 남기지 않으므로 가장 중요) |
| `interview-screen-mobile.tsx:248`(`clearAllTimers`에 caller 인수) | 어느 경로로 타이머가 사라졌는지 전송 | **②의 트리거 경로를 특정** |
| `use-speech-to-text.hook.ts:328,460`(`onSpeechStart?.(50)` 직전) | `vhLogger.info('stt_speech_start', {via:'text'\|'vad', sttVersion})` | 오탐(가설 1)의 직접 증거. zero-audio tension 검증 |
| `engine1-viewer.tsx:227`(getDialogueRequest 직전) | `vhLogger.info('dialogue_request_attempt', {turn})` | ③(호출됐지만 실패)인지, 호출조차 되지 않은 것(①②④)인지 구분 |

QA 재현 시 브라우저 콘솔에서 봐야 할 기존 로그(DevTools를 열어 두면 취득 가능):

| 키워드 | 출처 | 판정 |
| --- | --- | --- |
| `🐸 ## Change state: <A> --> <B>` | FSM `:59` | 모든 전이 시도. `IDLE --> VH_FORCE_START_PROCESSING`이 나오면 ① 부정 |
| `【callback】VH_STOPS_SPEAKING: VH의 발화를 정지` | `:505` | 나오면 타이머 설정 처리까지 도달(①을 거의 부정) |
| `[InterviewScreen] onSpeechStartCallback triggered, volume (>10): 50` | `:354` | **무음 기간 중에 나오면 가설 1(오탐으로 IDLE 이탈) 거의 확정** |
| `【callback】VH_FORCE_START_PROCESSING: VH의 강제 발화 처리를 시작` | `:476` | **나오지 않으면 ④(무시)가 유력**(Change state는 있는데 이 행이 없음) |
| `Unexpected state: <state> with event: VH_FORCE_START_PROCESSING` | FSM `:74/:88/:95` 등 | **나오면 ④의 직접 증거**(다만 USER_SPEECH_CHECK는 :80의 명시적 do-nothing이라 경고가 나오지 않는 점에 주의 = 경고가 없어도 ④는 부정할 수 없다) |
| `[VTT-VAD] begin` / `[VTT-CB] onSpeechStart` | STT `:446/:454` `:323` | STT 경로 오탐의 뒷받침. `[VTT-DEBUG] ... sttVersion:`(`:215`)으로 해당 세션의 sttVersion(v1/v2)도 확정할 수 있음 |
| `✋✋【callback】CHECK_USER_SPEECH: 발화 내용 확인/완료`의 간격 | `:448/:450` | 수십 초 벌어지면 가설 2(ai-backend 행) 거의 확정 |
| `Error in execVirtualHumanResponse:` / `API request failed (attempt n/3)` | `engine1-viewer.tsx:262` / `use-get-dialogue-request.hook.ts` | 나오면 ③(전송을 시도했으나 실패)의 증거 |

### 제2 논점의 최유력 가설(확도 첨부)

- **최유력(확도: 중~낮음)**: VH 인사 종료 직후 STT/VAD의 speech-start 오탐(`use-speech-to-text.hook.ts:328/:460`의 **고정 volume=50** 콜백)으로 FSM이 IDLE을 벗어나고, `onSpeechStartCallback`(:357)의 `clearAllTimers`로 무발화 재촉 타이머가 사라져, 이후의 `VH_FORCE_START_PROCESSING`이 USER_SPEAKING/USER_SPEECH_CHECK에서 계속 무시된다(②+④, `use-enhanced-conversation-state-machine.hook.ts:74/:80`). **다만 확정 사실의 zero-audio + Audio Timeout과 tension이 있어**(오탐 트리거가 음성 0에서 성립하는지 의문) 단독으로는 확정할 수 없다.
- **①(타이머 미설정)은 거의 부정**, **③(전송 실패)은 확정 사실과 맞추기 어려워 낮음**, **UA 분기는 부정**.
- **확정에 필요한 추가 검증**: (a) 상태 전이·callback 로그는 `console.log`로만 남아 Cloud Logging에 나오지 않으므로, **QA 재현 시 브라우저 콘솔 취득**(특히 `## Change state:`와 `【callback】VH_FORCE_START_PROCESSING` / `onSpeechStartCallback ... volume: 50` / `Unexpected state`의 유무 대조)이 가장 빠르다. (b) 항구적으로는 제2-F의 `vhLogger` 진단 로그 추가(log-planter 안건).
- **운영상 권장**: 제2 논점은 주 버그(마이크 무음화)의 하류 증상일 공산이 크다. **§6 후보 A로 주 버그를 바로잡고 → Android 실기기 재테스트**를 먼저 하고, 그래도 진짜 무음일 때 강제 진행이 발화하지 않는 경우에 한해 제2-F의 추가 로그로 log-planter에 인계한다.
