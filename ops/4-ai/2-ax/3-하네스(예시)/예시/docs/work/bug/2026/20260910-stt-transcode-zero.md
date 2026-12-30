# 음성은 서버에 도달했는데 변환되지 않아, 무언으로 처리되며 면접이 진행된다

작성일: 2026-09-10
최종 갱신: 2026-09-28
상태: 진행 중
시작점: 문의(운영) + QA

## 이 파일의 역할

운영·QA에서 발생한 "지원자가 말하고 있는데 인식되지 않고 무언으로 기록되는" 증상의 기록.
발현 형태가 2가지이며, 가벼운 쪽(유형 B)은 원인을 특정했다. 무거운 쪽(유형 A)은 같은 원인일 가능성이 높지만 미확정이다.

- 하류: `discussion/2026/20260910-stt-transcode-zero.md`(수정 방침의 논점), `plan/2026/20260910-stt-transcode-zero.md`(설계와 구현 TODO)
- 관련: app1-ai-backend PR #2130(진단 로그 1탄), PR #2147(2탄). 둘 다 운영 반영 완료

## 환경·증상

| 항목 | 내용 |
|---|---|
| 발견일 | 2026-09-07(운영·QA 모두) |
| 환경 | production(`api-entry-interview-production`), development(`api-app2-development`) |
| 대상 | 운영: company3, QA: company52 외 |
| 표시된 오류 | 지원자 측 화면에는 오류가 나오지 않는다. 면접만 진행된다 |

지원자가 말하고 있는데 인식되지 않고, 무언 재촉 타이머가 만료되어 `interview_response`에 `...。`가 기록된다.

발현 형태는 2가지다.

| | 유형 A(무거움) | 유형 B(가벼움) |
|---|---|---|
| ffmpeg | 아무 출력 없이 굳는다(stderr 출력 없음) | `Invalid data found`로 즉사 |
| close | `done=0 pending=3` → `gather`가 50초 | `pending=0`, 0.12초에 완료 |
| 입력 큐의 적체 | 200건에서 넘쳐 변환 정지 | 일어나지 않음 |
| 복귀 | 하지 않음(지원자가 수동으로 다시 시작) | 다음 녹음에서 복귀(1턴 유실) |
| 관측 | 2026-09-14 QA(3 접속) | 2026-09-21 운영(2 접속·7건) |

문의에 있었던 "발화가 인식되지 않게 된다"는 유형 A다.

### 재현 절차·재현성

의도적으로 재현하는 절차는 불명. 통상의 면접 중에 발생한다.

| 환경 | 기간 | 분모 | 유형 A | 유형 B |
|---|---|---|---|---|
| 운영 | 2026-08-25~09-07 | 불명(8월분의 분모는 미취득) | 49 접속 | 불명(당시에는 식별 불가) |
| 운영 | 2026-09-08~09-14 | 발화가 있는 접속 2,911 | 0 | 불명 |
| 운영 | 2026-09-15~09-24 | 접속 2,558 | 0 | 2 접속 |
| QA | 2026-09-14 17:53~17:58 JST | 같은 인스턴스 위의 접속 9 | 3 접속 | 0 |

2026-09-08 릴리스(ai-backend / frontend 모두 `release/20260908`)의 차이에는
transcoder·speech·audio 계열 파일이 포함되어 있지 않으므로, 수정에 의해 유형 A가 멈춘 것은 아니다.

### 기대값과 실제 동작

| | 기대값 | 실제 동작 |
|---|---|---|
| 발화 | 인식되어 다음 질문으로 | 인식되지 않고 무언 처리 |
| 서버 | 이상을 감지해 `fatal`을 보낸다 | 유형 A에서는 적체 감지가 발화하지만, 프런트의 재접속까지 이어지는지 미확인 |
| 면접 | 중단 또는 복귀 | 무언인 채로 진행된다 |

### 원문

QA 보고(2026-09-07, company52 / PC Chrome):

> 현상: 통신 오류 발생 후에 발화가 인식되지 않게 되는 현상
> (오류 내용: 통신 오류가 발생했습니다 AxiosError: timeout of 20000ms exceeded)
> (발화가 인식되지 않게 되어 면접은 중단했습니다)

## 사실

### 타임라인

#### 유형 B(2026-09-21 운영 / `conn_id=14c350ec` gen=466 / UTC)

WebSocket의 수신 순서대로 청크를 늘어놓으면, EBML 헤더 중간에 Cluster가 끼어들어 있다.

```
seq=1 size=1     head=1a         ← EBML 헤더(1a45dfa3)의 1바이트째만
seq=2 size=17532 head=43b67501   ← Cluster(1f43b675)의 중간
seq=3 size=25600 head=45dfa39f   ← EBML 헤더의 2바이트째 이후
```

| 시각 | 이벤트 |
|---|---|
| 06:05:53 | `ffmpeg: 0x00 at pos 241699 invalid as first byte of an EBML number`(이전 세대 gen=465) |
| 06:06:01 | `ffmpeg: Invalid track number 13569` |
| 06:06:07 | `ffmpeg: non monotonically increasing dts to muxer: 428160 >= 364800` |
| 06:06:38 | `선두 청크 gen=466 size=1 head64=1a` |
| 06:06:47 | `[STT-AUDIO] 5청크 78340바이트 → 변환 후 0.0초` |
| 06:06:55 | `close 시작 gen=466 쓰기=134556B 읽기=0B` → `Invalid data found` → `pending=0 (0.12초)` |

#### 유형 A(2026-09-14 QA / `conn_id=15128aa6` gen=156 / UTC)

| 시각 | 이벤트 |
|---|---|
| 08:53:16 | `선두 청크 gen=156 size=1128 head64=1a45dfa39f42...`(정상적인 EBML) |
| 08:53:27 | `close 시작 gen=156 쓰기=126764B 읽기=0B tasks=3` |
| 08:53:32 | `close wait 완료 gen=156 done=0 pending=3 (5.09초)` |
| 08:53:32 | `close gather 시작 n=3 ['_write_loop', '_read_loop', '_log_stderr']` |
| 08:54:08 | `변환이 정지했습니다 error=음성 변환이 적체되어 있습니다(미처리 200건)` |
| 08:54:22 | `close gather 완료 gen=156 (50.39초)` |

유형 A로 파탄한 5개 프로세스에는 ffmpeg의 stderr 출력이 1행도 없다.
수신 청크의 로그는 seq=3까지만 남으므로, seq=4 이후의 배열은 알 수 없다.

### 로그 조회 방법

```
resource.type="cloud_run_revision"
resource.labels.service_name="<api-entry-interview-production | api-app2-development>"
("close wait完了"(close wait 완료) OR "変換が停止しました"(변환이 정지했습니다) OR "[STT-AUDIO]")
```

판정은 다음 3가지다. `close 시작` 시점의 `읽기=0B`는 거짓 양성을 포함하고,
`변환을 종료했습니다` 시점의 `읽기=0B`는 유형 A를 1건도 잡지 못한다(`gather` 완료까지 읽어 낼 수 있기 때문).

| 지표 | 2026-09-14 유형 A에서의 건수 |
|---|---|
| `close wait 완료`에서 `pending>0` | 6 |
| `변환이 정지했습니다`(적체) | 1 |
| `[STT-AUDIO] 변환 후 0.0초`이면서 20KB 이상 | 12 |

### 코드 조사

송신 측(app1-frontend) — **같은 구현이 7개 파일에 있다**:

```
src/components/contents/interview-screen/v1/stt/hooks/use-speech-to-text.hook.ts:865
src/components/contents/interview-screen/v2/stt/hooks/use-speech-to-text.hook.ts:865
src/components/contents/interview-screen/v2/ap/hooks/use-speech-to-text.hook.ts:864
src/components/contents/interview-screen/v2/mobile/hooks/use-speech-to-text.hook.ts:915
src/components/contents/interview-screen/v2/mobile-ap/hooks/use-speech-to-text.hook.ts:882
src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts:900
src/components/contents/tutorial-screen/hooks/use-speech-to-text.hook.ts:863
```

```js
recorder.ondataavailable = async (event) => {          // async
  if (recordingGenerationRef.current !== wsGenerationRef.current) return;
  const target = websocketRef.current;
  if (event.data.size > 0 && target?.readyState === WebSocket.OPEN && recognizerReadyRef.current) {
    const base64Chunks = await splitBlobIntoBase64Chunks(event.data);   // ← 여기서 추월이 일어난다
    for (const data of base64Chunks) {
      if (recordingGenerationRef.current !== wsGenerationRef.current) break;
      if (websocketRef.current !== target || target.readyState !== WebSocket.OPEN) break;
      target.send(JSON.stringify({ type: 'audio', data }));
    }
  }
};
```

`src/utils/stt-audio-chunk.ts` — `FileReader.readAsDataURL`로 blob을 base64화한다.
여러 요청 사이의 완료 순서는 보장되지 않는다.

수신 측(app1-ai-backend):

- `app/services/audio_transcoder.py` — `close()` / `_reap()` / `_write_loop` / `_read_loop` / `_log_stderr`
  - `close()`는 `asyncio.wait(tasks, timeout=5)` → `cancel()` → `await asyncio.gather(*pending)`(**타임아웃 없음**)
  - `_write_loop`의 finally는 `process.stdin.close()` → `await process.stdin.wait_closed()`(cancel되어도 finally 안의 새 await는 중단되지 않는다)
  - `_write_loop`에 "선두가 EBML 헤더가 아닌 입력을 넘기면, ffmpeg는 출력도 stderr도 내지 않고 계속 기다린다"는 주석이 이미 있다
- `app/services/transcription_session.py` — `restart()`는 매번 새 `AudioTranscoder`를 만들므로, `_input_queue`는 세대 간에 인계되지 않는다

### 확정 사실

- **송신 순서가 어긋나 있다(유형 B로 실증)**. EBML 헤더의 1바이트째와 2바이트째 이후 사이에 Cluster가 끼어든 수신 로그가 있다
- **원인은 `ondataavailable`이 async라는 것**. `send()` 앞에 `await splitBlobIntoBase64Chunks()`가 있고,
  `FileReader`의 완료 순서가 발화 순서와 일치하지 않으므로, 작은 blob이 큰 blob을 추월한다.
  WebSocket 자체는 순서를 깨뜨리지 않으므로(TCP 기반 / RFC 6455), 역전은 `send()` 호출 순서에서 일어난다
- **같은 구현이 7개 파일에 있다**. v1 / v2 / mobile / ap / tutorial 전부
- **유형 A에서는 seq=1~3 범위에 흐트러짐이 없다**. seq=4 이후는 기록이 없으므로, 유형 A에 순서 역전이 있었는지는 불명
- **리소스는 무죄**(2회 검증). 2026-09-14의 최초 파탄 시(08:53)는 인스턴스 1대뿐이었고 CPU 0.382.
  08:56은 3대 모두 90% 미만·평균 0.470인 상태에서 파탄했다. 메모리는 평상시 0.95~0.98에 대해 파탄 시 0.97~1.00으로 차이가 없다
- **프로세스 누수 없음**. ffmpeg의 기동 수와 종료 수는 일 단위로 일치
- **`returncode=183`은 이상이 아니다**. 운영 접속의 73~80%에서 나오지만, gen이 붙은 로그로 보면 `쓰기=0B 읽기=0B`인 빈 프로세스
- **`size=1 head=1a`인 선두 청크 자체는 무해**. 운영에서 160건 있으며 대부분 정상 변환된다(파이프는 스트림이므로 청크 경계는 본래 문제가 되지 않는다)
- **관측 가능 기간은 2026-08-25 이후**. `[STT-AUDIO]`에 `변환 후 N초`가 들어간 것이 8/25 배포. 그 이전은 판정 불능

### 미확정 사항

| 미확정 | 확인 방법 | 상태 |
|---|---|---|
| 유형 A도 송신 순서 역전이 원인인가 | seq=4 이후를 포함한 전체 청크의 배열을 기록한다. 장애 세대의 원시 바이트를 저장해, 원래 순서와 수신 순서 양쪽으로 ffmpeg에 넣어 비교한다 | 미착수. 현행 로그로는 도달할 수 없다 |
| 유형 A의 적체 감지가 `fatal` 송출까지 이어지는가 | 서버의 `_notify_error`에서 프런트의 재접속까지를 추적한다 | 미착수. QA에서는 지원자가 수동으로 다시 시작했으므로, 이어지지 않는 것으로 의심 |
| `gen=160`에서 `선두 청크`가 seq=3의 311ms 뒤에 나온 이유 | 이벤트 루프의 건전성을 별도로 측정한다 | 미착수. 유형 A의 원인인지는 미확정이지만, 통상은 seq=1 직후(1ms 이내)에 나온다 |

## 원인

**유형 B는 특정. 유형 A는 미확정(같은 원인일 가능성이 높음).**

### 유형 B

```
ondataavailable이 async이고, send 앞에 await가 있다
  → FileReader의 완료 순서가 MediaRecorder의 발화 순서와 일치하지 않는다
  → 작은 blob이 큰 blob을 추월해 send된다
  → WebM 스트림의 바이트 열이 뒤바뀐다
  → ffmpeg가 Invalid data found로 즉사하고, 그 세대의 발화가 사라진다
```

### 유형 A

```
ffmpeg가 깨진/불완전한 WebM의 뒷부분을 stdin에서 계속 기다린다
  → stdin을 소비하지 않는다
  → drain()이 high watermark에서 멈춘다
  → _write_loop가 정지(_read_loop와 _log_stderr는 원래부터 아무것도 오지 않으므로 대기 상태 그대로)
  → close의 asyncio.wait가 done=0 pending=3
  → cancel 후의 gather(타임아웃 없음)가 50초 행
  → 입력 큐가 200건에서 넘쳐 변환 정지 = 발화가 인식되지 않게 된다
```

외부 리뷰(codex)의 평가: 깨진 EBML/WebM은 항상 즉시 오류가 되는 것은 아니며,
요소 길이나 블록의 선두가 깨지면 demuxer는 "필요한 나머지 바이트를 기다리는" 상태가 될 수 있다.
stdin이 열린 채로는 EOF가 오지 않으므로, 오류도 PCM도 내지 않고 계속 기다릴 수 있다.
**유형 B=검출 가능한 부정, 유형 A=구문상으로는 대기 가능한 부정**이라는, 같은 상류 손상의 다른 발현 방식으로 정합한다.
다만 유형 A의 seq=4 이후 기록이 없어 확정은 할 수 없다.

### 기각한 가설

| 가설 | 기각 근거 |
|---|---|
| Windows Chrome이 EBML 헤더 없는 blob을 보낸다 | 수신 시점·ffmpeg stdin 직전 모두 `head64`는 정상적인 EBML |
| 서버가 `is_running=False`라서 선두를 버렸다 | `정지 중이므로 음성을 파기`가 0건 |
| CPU 포화 | 최초 파탄 시에는 1대뿐이었고 CPU 0.382. 08:56은 3대 모두 90% 미만·평균 0.470에서 파탄. **2회 제기해 2회 모두 기각**(`cpu/utilizations`의 p99는 서비스 전체의 분포이며, 인스턴스의 값이 아니다) |
| 메모리 부족 | 평상시 0.95~0.98에 대해 파탄 시 0.97~1.00으로 차이가 없다 |
| ffmpeg 프로세스 누수 | 기동 수와 종료 수가 일 단위로 일치 |
| 스케일 아웃에 따른 콜드 스타트 | 스케일 아웃은 CPU 상승의 결과. 파탄은 기존 인스턴스에서 일어났고, 나중에 기동한 2대에서는 0건 |
| 선두 청크의 크기 차이(176B / 828B / 1128B) | 같은 크기로 정상 종료하는 예가 다수 있어 상관 없음 |
| TTS가 Cloud Armor에 차단되는 문제와의 관련 | STT의 WebSocket은 30일간 DENY 0건. TTS의 DENY 30건과 발생 시각이 한 번도 겹치지 않는다 |
| `_input_queue`가 세대 간에 인계된다 | `restart()`가 매번 새 `AudioTranscoder`를 만든다. 큐는 인스턴스 변수 |

### 철회한 기각

| 가설 | 당초의 기각 근거 | 철회 이유 |
|---|---|---|
| 프런트의 송신 순서가 역전되어 있다 | seq=1이 반드시 헤더, seq=2,3이 후속 청크. Cluster가 선두에 온 예는 0건 | 2026-09-21에 `seq=1이 1바이트 / seq=2가 Cluster / seq=3이 헤더의 나머지`라는 반례가 나왔다 |

### 거둬들인 설명

| 설명 | 거둬들인 이유 |
|---|---|
| 유형 A는 stdout 파이프 64KB + stdin 파이프 64KB의 포화로 멈춘다(쓰기 119~129KB와 일치) | 읽기가 0B라면 ffmpeg는 PCM을 한 번도 쓰지 않았으므로 stdout 파이프는 막힐 수가 없다. 119~129KB는 누적 쓰기량이라 파이프나 버퍼의 "미소비량"과는 비교할 수 없다(codex 지적) |

## 수정 필요 여부

**필요.**

영향 범위:
- 유형 A: 운영에서 2026-08-25~09-07에 49 접속. 이후로는 발생하지 않았지만, 원인 미특정이라 재발할 수 있다. QA에서 2026-09-14에 3 접속
- 유형 B: 운영에서 2026-09-21에 2 접속·7건. 1턴의 유실로 복귀한다
- 지원자는 무언 기록인 채로 면접을 진행당하거나, 중단하고 다시 해야 한다

유형 B는 송신의 직렬화로 고쳐진다. 유형 A도 같은 원인이면 동시에 고쳐지고, 다르더라도 원인 구분이 진전된다.
아울러 원인이 미확정이어도 무기한 await의 유한화(`gather`의 타임아웃, `wait_closed()`의 대기 상한)는
넣어서 손해가 없다.

결정해야 할 논점은 `discussion/2026/20260910-stt-transcode-zero.md`, 설계는 `plan/2026/20260910-stt-transcode-zero.md`.
