---
name: interview-bug-investigation
description: 면접 중에 발생하는 지연이나 버그를 조사하는 스킬. 「지연」「버그」「응답하지 않는다」「VH가 멈춘다」 등의 키워드로 발동. Backend/Frontend 원인 구분, 로그 취득·분석, 타임라인 시각화, 리포트 작성까지 지원.
---

# 면접 버그 조사

## 조사 워크플로

```
1. 원인 구분
   Backend 기인? → API 지연, 턴 제어
   Frontend 기인? → 상태 전이, Web Speech API

2. 로그 수집
   Backend → gcloud 로 Cloud Run 로그 취득
   Frontend → 브라우저 console 로그(사용자 제공)

3. 로그 분석·시각화
   표 형식 타임라인, Gantt 차트, 시퀀스 다이어그램

4. 리포트 작성
   docs/work/bug/YYYY/YYYYMMDD-slug.md(_template/bug.md 를 복사)
```

## Backend 로그 취득

### 준비
```bash
# 프로젝트 설정(최초 1회만)
gcloud config set project app2-production  # or app2-development
```

### 로그 취득 스크립트
```bash
# 기본: interview_response API만
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00"

# 모든 API 종류를 취득(interview_response, synthesize_speech, tokenize_text)
.claude/skills/interview-bug-investigation/scripts/fetch_backend_logs.sh \
  "2025-01-08T10:00:00+09:00" \
  "2025-01-08T11:00:00+09:00" \
  all \
  production
```

출력 위치: `.claude/logs/`(.gitignore 로 제외됨)

### 정상값의 기준
| API | 정상 범위 | 이상 임계값 |
|-----|----------|----------|
| interview_response | 1-3초 | > 5초 |
| synthesize_speech | 0.2-0.8초 | > 1초 |
| tokenize_text | 5-30ms | > 100ms |

## Frontend 로그 분석

### 상태 전이 키워드
```
## Change state:      # 상태 전이
CHECK_USER_SPEECH:   # 발화 내용 확인
VH_START_PROCESSING: # VH 처리 시작
VH_READY_TO_SPEAK:   # VH 응답 준비 완료
stopVoiceToText:     # 음성 인식 정지
```

### 자주 있는 이상 패턴
1. **CHECK_USER_SPEECH 콜백 미발화** → 상태 전이 로그는 있으나 콜백 로그가 없음
2. **Web Speech API 14초 타임아웃** → `recognition.stop()` 미호출
3. **VH_FORCE_START_PROCESSING 'do nothing'** → USER_SPEECH_CHECK 상태에서 무시됨

상세: [references/investigation-guide.md](references/investigation-guide.md)

## 리포트 작성

### 출력 위치
`docs/work/bug/YYYY/YYYYMMDD-slug.md`. `docs/work/_template/bug.md` 를 복사해 채운다(규칙은 `docs/work/README.md`).

### 작성할 절(템플릿의 제목을 따른다)
- `## 사실` › `### 타임라인`: 아래의 표 형식. 로그 쿼리와 원본 로그 경로도 덧붙인다
- `## 사실` › `### 확정 사실` / `### 미확정 사항`: 뒷받침 유무로 나눈다
- `## 원인`: 확정 사실에서 도출한다. 기각한 가설도 남긴다
- `## 수정 필요 여부`: 불필요 / 운영으로 해소 / 중복 / 필요 중 하나. 필요하면 논점 후보를 열거하고, 수정 설계는 discussion → plan 에 쓴다

### 시각화 템플릿

#### 타임라인 표

| 시각 | 상태 전이 | 이벤트 | 비고 |
|------|----------|----------|------|
| 17:01:53.761 | - | onSpeechEndCallback | 발화 종료 검지 |

#### Gantt 차트

```mermaid
gantt
    title 지연의 내역
    dateFormat YYYY-MM-DD HH:mm:ss
    axisFormat %H:%M:%S
    section Phases
    API 처리 :a1, 2025-01-01 17:00:00, 3s
    TTS 합성 :a2, after a1, 1s
```

## Resources

- `scripts/fetch_backend_logs.sh`: Backend 로그 취득 스크립트
- `references/investigation-guide.md`: 상세 조사 가이드·체크리스트
- [lessons-learned.md](lessons-learned.md) - 과거의 실패와 재발 방지책(조사 시 반드시 확인)
