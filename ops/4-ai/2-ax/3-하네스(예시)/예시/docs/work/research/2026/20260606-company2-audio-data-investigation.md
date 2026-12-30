# company2 음성 불량: 데이터 기반 재조사

코드베이스의 가설([`docs/work/bug/2026/20260605-company2-ipad-audio-quality.md`](docs/work/bug/2026/20260605-company2-ipad-audio-quality.md) §9)만으로는 「알아듣기 어렵다(작다·끊긴다·음 깨짐)」의 주원인을 특정하지 못했다. 실데이터(세션·단말·녹화 음성)를 모아 사실로부터 다시 특정한다.

- **대상**: company2 `company2-ap` / `company2-ap-9bb4685d-8390-42f1-a4a4-e02c8541ef7d`
- **기간**: 2026-05-28 ~ / **환경**: production(`app2-entry-interview-prod`)
- **개인정보**: 지원자 녹화·성명·메일은 개인정보. 사내 조사 한정. 본 파일에는 실제 메일/성명을 적지 않는다(익명 ID로 표기).

---

## 0. 계측의 전제(해석을 그르치지 않기 위해)

- 녹화의 음성 트랙 = `recordDest`(`use-user-video-recording.hook.ts:64-65,109`) = **지원자 마이크 + AI 음성(TTS)의 mix**.
- `recordDest`는 **#4241의 게인 대상 외 = 원음 레벨**(#4241은 `destination` = 스피커 쪽만 감쇠).
- → 녹화는 「**생성된 소리(원음)**」를 담는다. 「**단말 스피커가 실제로 낸 소리**」가 아니다(후자 = 원음 × #4241 게인 × 단말 특성).
- **원인 구분 로직**: 녹화의 AI 음성이 깨끗하고 정상 레벨 → 소스는 정상 → 「작다/음 깨짐」은 단말 쪽(스피커/OS 음량/회선). 녹화 자체가 깨짐 → 소스/합성/인코딩 쪽.
- **3가지 증상은 분리**: 「작다」(레벨) / 「음 깨짐」(클리핑 or 단말 왜곡) / 「끊긴다」(출력이 아니라 STT/VAD/회선).

---

## Phase 1: 세션 목록 ✅

- 전체 CSV: `.claude/logs/studio_results_20260606_1340.csv`(94건)
- 좁히기 = **고객 공용 계정 1개**(전 매장 지원자가 함께 사용 = 동일 `user_id`). 자사 QA(`en-*@company1.jp`)는 제외. 실제 메일은 커밋하지 않음.
- 좁힌 결과: `.claude/logs/studio_results_20260606_1349.csv` → **18세션**(user_id 1개·5/28~6/5·완료 17/미완료 1·`video_url` 15/18)

```sql
-- 좁히기 SQL(실제 메일은 로컬에서 관리)
SELECT s.id AS session_id, s.user_id, j.code AS job_code, s.session_date,
       to_char(s.created_at AT TIME ZONE 'UTC','YYYY-MM-DD') AS upload_date_utc,
       s.is_finished, s.finish_type, s.video_url, s.deleted
FROM interview_sessions s
JOIN jobs j  ON j.id = s.job_id
JOIN users u ON u.id = s.user_id
WHERE u.email = '<고객 공용 계정>'
  AND j.company_code = 'company2-ap'
  AND s.session_date >= '2026-05-28 00:00:00+09'
ORDER BY s.session_date;
```
스키마: `interview_sessions(id,user_id,job_id,session_date,is_finished,finish_type,video_url,deleted)` / `jobs(id,code,company_code)` / `users(id,email)`. session↔녹화의 키는 `session_id`.

## Phase 2: 단말 특정 ✅

- HTTP LB 로그(`log-collection` network / app2-entry-prod / 5/28~6/6 / session_id 18건으로 좁히기) → `.claude/logs/20260606135851_app2-entry-prod_network.json`(462건)
- **session_date±60분의 요청 UA = 면접 단말**로 추출(이후의 녹화 리뷰 단말은 제외)

### 결과: 면접 단말의 내역(18세션)

| 단말(면접 시 UA) | 건수 | OS/버전 | 세션(앞 8자리) |
|---|---|---|---|
| **Windows / Edge** | 7 | Windows PC | 364fc7a6, 82de9917, d4e14079, eb5bd860, 4b670893, 3d44c104, 3717916b |
| iPad(UA 명시) | 3 | iPadOS 18.5 / 17.6 | f6aaaa12(18.5), e534fb7f(17.6), 355e4e19(18.5※Mac-Chrome도 혼재) |
| Mac-UA Safari | 7 | Safari 17.5/17.6/18.3/26.3 | fa4043c7(18.3), e609ddac(18.3), f4005147(17.5), c031fb5a(17.5), 651635fc(26.3), f007cb3c(17.6), 57636362(17.6) |
| Mac-UA Chrome | 1 | (실제 Mac일 가능성 농후) | 16337cbb |

### 소견(당초 전제와의 차이)

1. **「매장 iPad(구 OS)뿐」이 아니다**: 18건 중 Windows PC가 7건. 여러 단말이 혼재.
2. **OS는 오히려 비교적 최신**: iPadOS 17~18이 중심이고 최신 26.3도 1건. 고객의 「꽤 이전 버전」과 맞지 않는다.
3. **Mac-UA Safari 7건은 iPad의 데스크톱 표시일 가능성**(iPadOS 13+는 UA가 `Macintosh; Intel Mac OS X 10_15_7`로 위장되며 Safari 버전=iPadOS 버전). UA만으로는 iPad/Mac을 확정할 수 없다.
4. → 「매장의 오래된 iPad가 주원인」은 데이터상 지지되지 않는다. FB 파일의 실기기 사양과 대조 필요.

> 주: session_id를 포함한 요청에는 「면접 단말」과 「이후의 녹화 리뷰 단말」이 혼재. 위 표는 session_date±60분으로 면접 단말을 추출한 것.

## Phase 3: 녹화 음성의 계측 ✅

- 최종 동영상 = **mp4**(webm 청크 결합). 버킷 GCS `gs://app2-entry-interview-prod-datalake`(`CLOUD_PROVIDER=gcp`).
- `video_url`이 있는 15개를 `.claude/logs/videos/{session8}.mp4`에 다운로드(음성은 recordDest의 mic+AI mix·원음·stereo).
- 나머지 3개(c031fb5a, f007cb3c, 57636362 = 모두 6/05 Mac-UA, 그중 미완료 1)는 `video_url`이 없어 미계측(필요하면 chunk webm에서).
- 계측: `ffmpeg -af volumedetect`(mean/max dBFS·`histogram_0db`=클리핑), `silencedetect=noise=-40dB:d=1.0`(무음 구간).

### 단말 그룹별 mean dBFS(녹화 mix)

| 단말 | n | mean(평균) | 범위 |
|---|---|---|---|
| Windows/Edge | 7 | **-19.1** | -21.9〜-17.0 |
| iPad(명시) | 3 | **-22.6** | -23.8~-21.1 |
| Mac-UA Safari | 4 | -20.1 | -22.3〜-18.5 |
| Mac-UA Chrome | 1 | -22.2 | — |

### 소견

1. **녹화 음성은 전반적으로 건전**: mean은 -17~-24 dBFS(보통의 발화 레벨). 클리핑(0dB)은 나오지만 **전체 샘플의 극히 일부**(예: 725/약 1000만=0.007%) = 가끔 피크가 천장에 닿는 정도. **전 단말에서 같은 경향 = iPad 고유의 왜곡이 아니다**.
2. iPad 녹화는 다소 작은 편(-22.6)이지만, 이는 mic를 포함한 mix 레벨이며 「AI 재생음」이 아니다(약한 신호).
3. → §0의 원인 구분에 따라 「**녹화=소스는 대체로 정상**」. 보고된 「작다/음 깨짐」은 **소스 쪽이 아니라 재생/단말 쪽(스피커·OS 음량·iPad 본체)**일 가능성이 높다(§9와 정합). **녹화에서는 iPad 고유의 음성 파탄을 확인할 수 없다**.
4. 무음 구간이 긴 세션이 단말과 관계없이 간간이 보임(예: d4e14079=153s/6:08, 82de9917=113s/5:02). 「끊긴다/대화가 이어지지 않는다」의 후보이지만, 자연스러운 공백과의 구별은 dialogue 로그 확인 필요.

**한계**: 녹화는 recordDest의 mix(mic+AI·원음) = **스피커 출력 그 자체가 아니다**. AI 음성과 mic를 분리할 수 없으므로 클리핑의 주원인(AI 유래 / 지원자 mic 유래)은 분리하지 못함.

### 추가 기재: 청크 webm vs 결합 mp4의 레벨 차이(계측의 타당성 확인)

- **브라우저에 따라 녹화 포맷이 다르다**(실체를 ffprobe로 확인):
  - **Safari(iPad)**: 청크 = **mp4/AAC/44.1k**(이름은 `.webm`이어도 내용은 mp4). 최종 mp4도 AAC → 결합은 거의 remux. **차이 없음**.
  - **Chrome/Edge(Windows)**: 청크 = **webm/Opus/48k**. 최종 mp4는 AAC/44.1k로 **재인코딩+리샘플**.
- 실측 비교(eb5bd860=Windows): 원음 webm **mean -15.3** vs 결합 mp4 **mean -18.2** → **mp4는 원음보다 약 3dB 낮다**.
- → **Chrome 계열의 mp4 계측은 원음보다 약 3dB 낮게 나온다**(충실한 원음은 webm으로 측정). Safari 계열은 차이 없음. 다만 Phase 3의 결론(녹음 건전·iPad 고유 파탄 없음)은 변하지 않음(모두 건전 범위).
- 부산물: **Safari=mp4/AAC, Chrome=webm/Opus**라는 브라우저 차이는 `iphone-audio-mimetype` 계열의 논점·Phase 4 「Safari에서 STT가 짧게 끊김」과도 부합(Safari의 음성 파이프라인이 별도 계통).

## Phase 4: dialogue 로그 분석(대화 성립/끊김) ✅

- 18세션의 대화 로그(`logs/.../{date}-{sessionId}-dialogue_text_all_log.json`)를 `.claude/logs/dialogues/`에 취득·해석(본문=PII는 출력하지 않고 지표만).
- `user` role = `interviewer`(AI) / `applicant`(지원자) 2종류. 전 세션에서 지원자 발화는 **기록이 있음**(STT 완전 실패는 아님).

### 단말 그룹별: 지원자 발화 1회당 평균 인식 글자 수

| 단말 그룹 | 평균 글자 수(지원자 응답) |
|---|---|
| Windows / Edge | **약 31자** |
| iPad(Safari) | **약 10자** |
| Mac-UA Safari | **약 10자** |
| Mac-UA Chrome | 7자 |

### 중요한 발견

1. **Safari 계열(iPad + Mac)에서 지원자의 인식 글자 수가 Chromium(Edge)의 약 1/3**. 완료된 면접에서도 같은 경향(예: 355e4e19 iPad는 16턴을 완료했는데도 지원자 응답이 평균 6자). → **지원자의 발화가 매번 도중에 끊겨 인식되고 있다.**
2. → **「끊긴다 / 대화가 성립하는가??」의 정체는 출력 음량이 아니라 "입력(STT) 쪽"이며 게다가 Safari 고유**(Windows Edge에서는 정상). AI는 정상적으로 말하지만 지원자의 대답이 단편만 인식되어 대화가 맞물리지 않는다.
3. **「오래된 iPad」는 무관**(iPad 17~18, Mac도 비교적 최신). 문제의 축은 OS의 신구가 아니라 **브라우저 = Safari의 음성 입력/STT**.

> 주: 「평균 글자 수가 짧다」에는 일부 단답("네" 등)도 포함되지만, 완료된 면접에서 전 지원자 응답이 한 자릿수 글자 수라는 규모와 Safari에서의 일관성으로 볼 때 STT truncation(인식의 중도 끊김)일 가능성이 높다. 확증하려면 Safari의 STT WebSocket / MediaRecorder 로그(`api` 카테고리)나 녹화 음성상 지원자 발화의 실제 길이와 대조해야 한다.

## Phase 5: 근본 원인 ✅(4개 소스로 확정)

### 「끊긴다 / 대화가 성립하지 않는다」의 근본 원인 = Safari의 음성 포맷 × v1 STT의 불일치

**연쇄(모두 실증 완료):**
1. **Safari(iPad+Mac)의 MediaRecorder는 `audio/mp4`(AAC)를 출력**, Chrome/Edge는 `audio/webm;codecs=opus`. 프런트는 `isTypeSupported` 순서로 고를 뿐이며 브라우저 분기는 없다. (실체: Phase3에서 ffprobe 확인 / 코드: `use-speech-to-text.hook.ts:481-502`)
2. **프런트는 STT `start`에 `format`을 보내지 않는다**(`language_code`+`sample_rate:48000`뿐). (`...:244-248,697-701`)
3. **backend는 `format` 기본값 = `audio/webm;codecs=opus` → WEBM_OPUS로 모든 브라우저를 고정 디코딩**. (api v1 `speech_recognition_streaming.py:30-32,108-122`)
   - **api 로그로 실증**: Safari 구간·Windows 구간 모두 `[STT-DEBUG] Client format: 'audio/webm;codecs=opus', encoding=WEBM_OPUS`(`.claude/logs/20260606173056_*` / `..173101_*`). Safari의 AAC도 WEBM_OPUS로 취급.
4. **v1 STT는 AAC를 처리할 수 없다**(WEBM_OPUS / LINEAR16만, mp4/aac 분기 없음). → Safari의 AAC를 WEBM_OPUS로 디코딩 → 실패. 빈 transcript는 조용히 묵살되어(UI에 나오지 않음) → **지원자의 발화가 인식되지 않거나 첫머리만 인식 = 「끊긴다」**.
   - api 로그 방증: transcript 로그 건수 Safari 구간 **112** vs Windows 구간 **346**(같은 구간 1000건 중. Safari는 인식이 잘 안 나옴).
   - 체감 데이터: Phase4에서 Safari의 지원자 인식이 평균 ≈10자(Edge ≈31자).
5. **수정 PR이 한 번 들어갔다가 revert 완료**: #4127 「STT v2의 음성 포맷 전송 수정」(`5dd1ce195`) → #4207에서 revert(`bb44b491d`). **현재 main에는 버그가 잔존**.

### 중요한 주의(수정 방침에 직결)
- **company2는 v1 STT**. v1은 구조적으로 AAC 미지원이므로 **`format`을 보내기만 해서는 v1에서 고쳐지지 않는다**(v1에는 MP4_AAC encoding이 없다).
- **v2(Chirp3)는 MP4_AAC/M4A_AAC + auto-decoding 지원**(api v2 `:93-100` / service v2 `:101-123`). 다만 **지금은 `format`을 보내지 않으므로 v2에서도 WEBM_OPUS 고정**이라 발화하지 않는다.
- → 대처는 「**Safari는 v2 STT를 사용 + 프런트에서 실제 MIME을 `format`으로 전송**」이 타당하다. reverted #4127은 v2의 format 전송뿐이어서 v1인 company2는 대상 외였다는 점에 주의.

### 증상의 최종 매핑
| 고객의 증상 | 주원인(데이터 확정) |
|---|---|
| **끊긴다/대화가 성립하지 않는다** | **Safari mp4/AAC × v1 STT의 불일치로 지원자 발화가 인식되지 않음**(본 Phase에서 RC 확정) |
| 작다/음 깨짐 | 출력(녹화)은 건전 → 재생/단말 쪽(스피커·OS 음량). 결정적 근거 없음, 영향 제한적(§3, §9) |
| 「오래된 iPad」 | 무관(단말은 다양·OS는 17~18로 비교적 최신. 축은 브라우저=Safari)(§2) |

### 다음(선택)
- 결론을 [bug §9](docs/work/bug/2026/20260605-company2-ipad-audio-quality.md)에 반영.
- 대처 검토: Safari→v2 STT 전환 + `start`에 실제 `format` 전송(#4127의 revert 이유 확인 포함).

---

## 결합 데이터 표

| session | 일시 | 단말/OS | mean dBFS | peak | clip(0db) | 무음 n/s | finish | 소견 |
|---|---|---|---|---|---|---|---|---|
| 364fc7a6 | 5/28 | Windows | -18.6 | 0.0 | 725 | 9/14.9 | manual | 건전 |
| 82de9917 | 5/28 | Windows | -20.1 | 0.0 | 2500 | 52/112.8 | manual | 무음 많음 |
| d4e14079 | 5/28 | Windows | -19.3 | 0.0 | 656 | 32/153.1 | completed | 무음 많음(42%) |
| eb5bd860 | 5/28 | Windows | -18.2 | 0.0 | 2586 | 18/81.3 | completed | 건전 |
| 4b670893 | 5/28 | Windows | -17.0 | -2.5 | 0 | 0/0 | manual | 18초·초단 |
| 3d44c104 | 5/28 | Windows | -18.9 | 0.0 | 1179 | 20/47.4 | completed | 건전 |
| 3717916b | 5/29 | Windows | -21.9 | 0.0 | 93 | 5/8.2 | manual | 건전 |
| fa4043c7 | 5/29 | Mac-UA S18.3 | -19.5 | -1.0 | 4 | 47/127.5 | completed | 무음 많음 |
| e609ddac | 5/29 | Mac-UA S18.3 | -22.3 | -2.2 | 0 | 14/45.1 | manual | 건전 |
| 355e4e19 | 5/29 | iPad 18.5 | -22.9 | -0.0 | 229 | 11/29 | completed | 다소 작음 |
| f6aaaa12 | 5/29 | iPad 18.5 | -23.8 | -0.0 | 88 | 26/108.6 | manual | 최소·무음 많음 |
| 16337cbb | 6/02 | Mac-UA Chrome | -22.2 | -0.0 | 278 | 5/23.5 | manual | 건전 |
| e534fb7f | 6/02 | iPad 17.6 | -21.1 | 0.0 | 410 | 11/22.5 | completed | 건전 |
| f4005147 | 6/03 | Mac-UA S17.5 | -20.0 | 0.0 | 4530 | 29/57.0 | completed | 클리핑 많음 |
| 651635fc | 6/05 | Mac-UA S26.3 | -18.5 | 0.0 | 3226 | 4/12.9 | completed | 클리핑 많음 |
| c031fb5a | 6/05 | Mac-UA S17.5 | — | — | — | — | manual | video_url 없음·미계측 |
| f007cb3c | 6/05 | Mac-UA S17.6 | — | — | — | — | manual | video_url 없음·미계측 |
| 57636362 | 6/05 | Mac-UA S17.6 | — | — | — | — | **미완료** | video_url 없음·끊김 후보 |

## 진행 로그

- 2026-06-06: 방침 합의(코드 가설→실데이터). Phase 0 코드 조사로 녹화 경로·대조 키(`sessionId`)·음성 트랙(recordDest=mic+AI mix·원음)을 확정.
- 2026-06-06: Phase 1 좁히기 완료(18세션·공유 계정 1개).
- 2026-06-06: Phase 2 완료(면접 단말 = Windows 7 / iPad 3 / Mac-UA 8). 당초의 「오래된 iPad가 주원인」 전제는 지지되지 않음.
- 2026-06-06: 버킷 확정(GCS `app2-entry-interview-prod-datalake`).
- 2026-06-06: Phase 3 완료. 15개의 mp4를 다운로드·계측. **녹화 음성은 전 단말에서 대체로 건전(mean -17~-24, 클리핑은 미미한 %·iPad 고유 아님)**. → 「작다/음 깨짐」은 소스 쪽이 아니라 재생/단말 쪽일 가능성이 높음(§9와 정합). 녹화에서는 iPad 고유 파탄을 확인하지 못함.
- 2026-06-06: Phase 4 완료. 18개의 dialogue 로그 해석. **지원자의 인식 글자 수가 Safari 계열(iPad+Mac)에서 Edge의 약 1/3(≈10자 vs ≈31자) = 발화가 도중에 끊겨 인식**. → 「끊긴다/대화 불성립」의 주원인 후보는 **출력이 아니라 Safari의 음성 입력/STT**. OS의 신구가 아니라 브라우저(Safari)가 축.
- 2026-06-06: Phase 5 완료. **근본 원인 확정(4개 소스: 프런트 코드/백 코드/api 로그/dialogue)**: Safari는 `audio/mp4`(AAC)로 녹음하지만 프런트가 STT `start`에 `format`을 보내지 않고 backend가 WEBM_OPUS 고정 디코딩 → **v1 STT는 AAC 미지원이라 지원자 발화가 인식되지 않음 = 「끊긴다」**. 수정 PR #4127은 #4207에서 revert 완료(현재 main에 버그 잔존). company2는 v1이므로 format 전송 + v2(Chirp3) 전환이 필요.
