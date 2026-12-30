# Web Speech API 네트워크 에러 조사 리포트

**날짜**: 2026-03-26
**조사자**: Claude
**상태**: 조사 완료·개선 제안 있음
**환경**: production (`web-entry-interview-production`, app2-entry-interview-prod)
**대상 케이스**: company11 커스텀 면접(2026-03-23 JST 11:04경)

## 결론

**VTT 네트워크 에러는 인프라 탓이 아니라 브라우저의 Web Speech API → Google 음성 인식 서버 사이의 일시적인 통신 실패가 원인이다.** Cloud Run의 요청 처리는 모두 정상(전 요청 200 응답, latency 18~125ms). JST 11시경에 발생하기 쉬운 것은 Google 무료 Speech API 서버의 부하와 관련됐을 가능성이 높다.

---

## 증상

- 면접 중 음성 인식 「네트워크 에러」 팝업이 표시된다
- 팝업을 닫으면 면접을 재개할 수 있다(일시적 에러)
- JST 11시경에 비교적 발생하기 쉽다
- VAD 방식(Web Speech API 사용) 면접에서 발생

## 에러 메커니즘

프론트엔드의 VAD 방식은 Chrome의 Web Speech API(`webkitSpeechRecognition`)를 사용한다. 이 API는 **브라우저에서 Google 음성 인식 서버로 직접 통신**한다(Cloud Run을 거치지 않는다).

```
사용자의 브라우저  →→→  Google Speech API 서버  (VTT 통신)
        ↓
  Cloud Run (Next.js)  →→→  Redis, API, Sentry 등     (앱 통신)
```

「network」 에러 = 브라우저 → Google 음성 인식 서버 사이의 통신 실패. Cloud Run 인프라가 직접 원인은 아니다.

## 로그 분석 타임라인(UTC 02:03~02:04 / JST 11:03~11:04)

| 시각 (UTC) | 이벤트 | 비고 |
|---|---|---|
| 02:03:01~02:04:01 | upload-video-chunk 정상 (200) | 10초 간격, 100-125ms latency |
| 02:03:12 | /monitoring에 429 | 다른 사용자 (203.0.113.10) |
| 02:03:23-24 | **EHOSTUNREACH 203.0.113.11:443** | Sentry 프록시 실패(후술) |
| **02:04:12** | **1회째 vtt-error + vtt-network-error** | company11 사용자 |
| 02:04:15 | /monitoring에 429 | 다른 사용자 |
| 02:04:21~31 | upload-video-chunk, redis 정상 (200) | 면접 속행 중 |
| **02:04:33** | **2회째 vtt-error + vtt-network-error** | company11 사용자 |
| 02:04:43~51 | upload-video-chunk, redis 정상 (200) | 면접 속행(복구 완료) |

### 사용자 환경(company11 사용자)

- Chrome 146, Windows 10/11, 데스크톱
- 연결: 4G, downlink 9.3Mbps, 온라인 상태
- HTTPS 연결, Speech Recognition 지원

### 중요한 발견

1. **Cloud Run → 앱 서버 통신은 완전히 정상**
   - company11 사용자의 HTTP 요청(upload-video-chunk, redis, action-logs)은 모두 200 응답
   - 지연 시간은 18~125ms로 안정적
   - Cloud Run timeout (300s)이나 LB timeout (30s)에는 도달하지 않았다

2. **VTT 에러는 약 20초 간격으로 2회 발생**
   - 1회째 (02:04:12): alert 닫기 → 500ms 후 재초기화 → 재개
   - 2회째 (02:04:33): 같은 흐름 → 이후 면접이 정상적으로 속행
   - 현재의 에러 핸들링(`use-voice-to-text.hook.ts` 354-366번째 줄)이 올바르게 동작

3. **별개 문제: EHOSTUNREACH to Sentry (`203.0.113.11:443`)**
   - Cloud Run 인스턴스에서 Sentry US ingest(`o000000.ingest.us.sentry.io`)로의 통신 실패
   - `/monitoring` 프록시 엔드포인트에서 500 에러
   - VPC에서의 외부 통신 문제지만 VTT 에러의 직접 원인은 아니다

## 추정 원인

### 주원인: Google Web Speech API의 일시적인 연결 실패(브라우저 쪽)

- Chrome의 Web Speech API는 Google의 무료 서비스로 SLA가 없다
- 일본의 업무 시간(11시경)에는 Google Speech 서버의 부하가 높을 가능성
- 여러 사용자가 동시에 Speech API를 사용하면 Google의 레이트 리밋에 걸릴 가능성

### 부원인: 브라우저 리소스 경합 가능성

면접 중에는 다음이 동시에 동작한다:
- 동영상 청크 전송(10초 간격, 500KB~1.6MB)
- Redis 세션 갱신
- Web Speech API 스트리밍

큰 동영상 청크를 업로드하는 중에 Speech API 연결이 영향을 받을 가능성이 있다.

## 인프라 설정 확인 결과(문제없음)

| 설정 항목 | 값 | 영향 |
|---|---|---|
| Cloud Run CPU/Memory | 2000m / 2Gi | 충분 |
| Cloud Run timeout | 300s | 전 요청이 130ms 이내에 완료, 문제없음 |
| LB timeout_sec | 30 | 위와 같음 |
| min_instance | 1 | 가동 중 |
| concurrency | 10 | 문제없음 |
| VPC egress | ALL_TRAFFIC | 외부 통신 가능 |

**관련 파일:**
- `app2-gcp-infra/modules/run-frontend/main.tf`
- `app2-gcp-infra/modules/cloud-armor/main.tf` (backend timeout_sec = 30)
- `app2-gcp-infra/modules/load-balancer/main.tf`
- `app2-gcp-infra/modules/network/main.tf`

## 개선 제안

### 1. VTT 에러 핸들링 개선(권장·가장 효과적)

**파일**: `src/components/contents/interview-screen/v3/vad/hooks/use-voice-to-text.hook.ts` (354-366번째 줄)

현재 동작:
```typescript
// network 에러 시 즉시 alert()를 표시
if (!['aborted', 'no-speech'].includes(event.error)) {
  alert('음성 인식에서 에러가 발생했습니다.\n네트워크 연결을 확인하신 후 OK 버튼을 눌러 주세요.');
}
```

개선안:
- 네트워크 에러 시 먼저 **자동 재시도**(최대 3회, 지수 백오프: 500ms, 1s, 2s)
- 자동 재시도로 복구되면 사용자에게 알리지 않는다(UX 대폭 개선)
- 3회 실패한 경우에만 팝업 표시

### 2. Sentry 프록시 개선(별개 문제·별도 Issue 권장)

- `/monitoring`의 Sentry 프록시가 EHOSTUNREACH(`203.0.113.11:443`)로 500을 반환
- Sentry DSN의 리전을 US → Asia로 변경 검토
- 또는 클라이언트 직접 전송으로 변경(Cloud Run 프록시를 거치지 않음)

### 3. 모니터링 강화

- vtt-error 발생 빈도를 Cloud Monitoring에서 대시보드화
- 시간대별 발생 패턴을 시각화해 경향 파악

## 참고 로그

- Cloud Logging: `downloaded-logs-20260326-085103.csv`
- 프로젝트: `app2-entry-interview-prod`
- 서비스: `web-entry-interview-production`
- 리비전: `web-entry-interview-production-00263-77b`
