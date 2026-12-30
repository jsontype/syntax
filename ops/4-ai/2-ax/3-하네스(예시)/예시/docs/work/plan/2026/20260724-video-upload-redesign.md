# 녹화 청크 업로드 재설계 — 공급 상한 + 서버 쪽 finalize

작성일: 2026-07-24
상태: 설계 승인 완료 / Stage 1 구현 PR #5018 생성 완료 / Stage 2·3 미착수
전제 설계서: `docs/work/20260703-video-chunk-upload-congestion-control-design.md`(#4712, 이 문서는 그 방식 판단을 개정한다)

## 1. 경위 — 왜 설계를 다시 하는가

#4712의 채택안(안 a: 직렬 FIFO 큐, 구현 = #4696/#4703)에 대해 크로스 리뷰(Claude + Codex, PR #4703 코멘트 참조)와 적대적 리뷰에서 아래가 확정됐다.

- **현행 큐는 혼잡 제어가 아니라 병렬 수 제한에 불과하다**. offered load ≈2.56Mbps(데스크톱 기본값)를 회선 용량 이하로 만드는 메커니즘이 없어, 1.4Mbps 회선에서는 적체가 분당 약 8.7MB씩 단조 증가한다. 30분 면접이면 약 261MB, 종료 후 완주에는 이론 하한으로도 약 25분 — 60초 flush로도 10분 구제 concat으로도 수학적으로 따라잡지 못한다
- **종료 시 완전성 보장이 4단의 순차 메커니즘**(마지막 청크 1tick 대기 → flush 60s → settle 5s → 전체 드레인 10분 → 구제 concat)이라, 각 단이 99% 성공해도 누적 96.1%. 비동기 이벤트의 도착 시각을 타이머로 추측하는 구조로, 명시적인 완료 계약이 없다
- **해악 B(데이터 소실)는 미해결**: Blob은 메모리에만 있고, 완주 조건이 「지원자가 종료 화면에 계속 머무는 것」이라는 가장 기대하기 어려운 행동에 의존
- 설계서 #4712의 「recorder는 10초마다 재생성되므로 비트레이트 변경에 추가 위험 없음」이라는 기술은 **사실 오인**(구현은 같은 인스턴스의 stop→start. `use-user-video-recording.hook.ts:156-157`)

## 2. 새 설계 원칙

1. **공급 레이트 < 회선 용량을 녹화의 발생원에서 성립시킨다**(유일한 근본 대책. 혼잡 제어는 화상 회의처럼 송신원에서 한다)
2. **동영상 완전성의 판정은 서버 한 곳에 둔다**. 클라이언트의 종료 시 오케스트레이션은 철폐하고, 「청크가 GCS에 도달하기만 하면 언제 도달해도 동영상은 최종적으로 갖춰진다」를 BE가 보장한다

## 3. 단계 계획

| 단계 | 내용 | 저장소 | 상태 |
|---|---|---|---|
| Stage 1 | 녹화 비트레이트 상한(전 기기 video 800kbps + audio 128kbps ≈ 0.93Mbps) | app1-frontend | **PR #5018** |
| Stage 2 | concat의 finalize화: `expected_chunk_count` + 부족 마크 + 지연 재concat 잡 | app1-ai-backend(+ FE의 POST 1행) | 미착수 |
| Stage 3 | PR #4703 슬림화 → flag ON 단계 도입 | app1-frontend | 미착수(S2 의존) |

각 단계는 독립적으로 가치를 가진다(S1 = 공급 절반화로 해악 A/B의 대부분 삭감, S2 = 탭 닫기 내성, S3 = 약한 회선 안전망 + NET-01 마무리).

### Stage 1: 비트레이트 상한(PR #5018)

- `DEFAULT_VIDEO_RECORDER_PRESET`을 video 800kbps로 변경하고, 모바일 한정이던 적용을 전 기기로 확대. raw `new MediaRecorder` 5곳(screen 녹화 hook 4개 복제본 + tutorial user-video)도 `createMediaRecorder` 경유로 통일
- **결정 로그**: env화는 하지 않는다(값 변경은 코드 변경으로·사용자 결정) / 초깃값은 1.2Mbps가 아니라 800kbps(codex 지적: 합계 1.33Mbps는 1.4Mbps 실측 회선에서 잔여 5%라 STT·대화의 여지가 없다. 사용자 결정) / 모바일도 800kbps로 통일(프리셋 일원화)
- **머지 조건**: 데스크톱 800kbps 녹화의 화질 육안 확인(종전 모바일 1.2Mbps보다 한 단계 낮은 첫 설정값이므로)
- 효과 측정: #4696의 `throughputKbps` 분포·`clientQueueDepth` received 로그를 릴리스 전후 비교

### Stage 2: 서버 쪽 finalize(ai-backend)

- `ConcatenateVideosRequest`에 `expected_chunk_count: int | None`을 추가(None = 현행 동작, 하위 호환 → BE 선행 배포 가능)
- concat 시 GCS 실수 ≥ expected면 종전대로. 부족해도 **먼저 「있는 만큼」으로 즉시 합성**(video_url 즉시 확정·UX 불변)하고, 세션에 부족 마크를 기록
- **지연 재concat은 정기 잡**(15분마다, 기존 auto-submission 배치 패턴 답습. 이벤트 구동은 미채택·사용자 승인 완료): 「부족 마크 있음 × 최근 24시간」을 다시 list → 청크가 늘었으면 재concat(GCS 덮어쓰기로 멱등) → 기대 수에 도달하면 해제, 24시간에 중단
- 기대 수는 클라이언트 신고값이므로 신뢰하지 않는다: 과대 신고는 24h에 중단, 과소 신고는 「실수≥기대」로 즉시 정상화. 어느 쪽도 무해
- 관측: 부족 마크 부여/재concat/해제/중단의 구조화 로그. 「incomplete 상태로 24h」를 log-based metric화 후보로

### Stage 3: PR #4703 슬림화

- **남긴다**: upload-queue.ts 전체(직렬 FIFO·재시도 분류·오프라인 게이트·flushed/failed·스루풋 계측), flag 분기, 관측 이벤트, pagehide 메타데이터 beacon, 「녹화 정지 → flush 60초 → concat POST」의 순서 제어
- **삭제**: 구제 concat 일체(`LATE_CHUNK_SETTLE_MS` / `DRAIN_FLUSH_TIMEOUT_MS` / `successAtFirstConcat` 비교, 3개 hook 복제본)
- **변경**: concat POST에 녹화 정지 후의 fileIndex를 `expected_chunk_count`로 부여. 마지막 청크의 enqueue race는 「놓쳐도 S2가 줍기」 때문에 실해가 없어지고, `setTimeout(0)`은 가벼운 최적화로 격하
- flag ON 절차: S1 릴리스 → 실측 확인 → S2 운영 반영 → S3 머지 → 발생 실적이 있는 기업부터 단계 도입

## 4. 미채택·보류 결정

| 안 | 판단 | 이유 |
|---|---|---|
| 적응 비트레이트(청크마다 recorder 재생성) | 보류 | 정적 800kbps로 대부분 해소될 전망. 같은 인스턴스의 stop/start 구현이라 재생성 수정 + 단말 QA가 필요(#4712의 「위험 없음」은 오류). S1 효과 측정 후 재검토 |
| IndexedDB write-through | 보류 | 탭 닫기 내성은 S2로 대부분 대체 가능. quota·Safari eviction 대응의 비용 대비 효과가 현시점에서 맞지 않는다 |
| GCS 직접 resumable upload | 보류 | 혼잡 제어가 되지 않는다(홉 감소뿐). 장래의 최적화 |
| 구제 concat(클라이언트 쪽 완전성) | S3에서 삭제 | S2가 같은 역할을 서버 1단으로 담당 |

## 5. unknowns·잔여 위험

- **화질의 비즈니스 수용**: 800kbps는 운영 실적이 없는 첫 값. S1 머지 전 육안 QA가 필수(불합격이면 1.0~1.2Mbps로 후퇴하고 S2/S3의 중요도가 올라간다)
- **STT 음성의 업로드 대역 실측이 없다**: 0.93Mbps 공급의 여유도는 추정. #4696 텔레메트리로 검증한다
- **<1Mbps의 극히 약한 회선**: 800kbps로도 포화한다. S2 finalize + #4703 안전망이 받아 낸다(영상은 최종적으로 갖춰지지만 면접 중 VH 지연은 남을 수 있음 → 면접 전 대역 체크 NET-03 구상이 장기 대책)
- **NEXT_PUBLIC flag의 롤백 실체**: 빌드 시 인라인이라 「즉시 kill switch」가 아니라 리비전 전환(수 분). S3 flag ON 판단 시 유의
- Stage 2의 BE 상세(부족 마크 보유 방식: 컬럼 vs 별도 테이블, 잡의 구현 형태)는 Stage 2 구현 계획에서 확정한다
