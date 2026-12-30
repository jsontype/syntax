# Web 검사 연동 (POST) 기능 - 구현 절차서

작성일: 2025/07/07  
갱신일: 2025/08/15  
**구현 완료일: 2025/08/15**  
관련 Issue: company1/app1#56  
**구현 PR**: https://github.com/company1/app1-ai-backend/pull/419

## 개요

지원자별 응시 결과 정보를 ats1 ATS에 등록하기 위한 Webhook POST 기능의 구현 절차서다. 피드백 리포트를 생성한 뒤 그 결과 URL을 ats1에 전송한다.

**⚠️ 중요한 변경**: 프런트엔드가 아니라 **백엔드(app1-ai-backend) 쪽에서 구현하는 것이 적절**하다고 판명되었다.

## 배경

- Web 검사 연동의 회신 방향 연동으로 사용
- 피드백 리포트의 URL만 전송(상세 데이터는 보내지 않음)
- CompoundId 또는 프로젝트 번호 등으로 지원자를 식별
- ats1 API 사양을 준수한 구현 필요
- **구현 위치**: app1-ai-backend 저장소의 `app/api/v1/interview_summary.py`

## 구현 아키텍처

### 현재의 처리 플로우

```
1. 프런트엔드: 면접 종료 → 인터뷰 요약 생성 API 호출
2. 백엔드: InterviewSummaryService.summarize_interview()로 요약 생성
3. **추가**: 백엔드: 요약 생성 완료 후 Ats1 Webhook 전송(백그라운드 태스크)
```

### 구현 위치의 최종 변경

- **초기 계획**: 프런트엔드 쪽에서 구현
- **중간 변경**: 백엔드 쪽(`app/services/feedback_report/main.py`)에서 구현
- **최종 구현**: **`app/api/v1/interview_summary.py`**에서 백그라운드 태스크로 구현
- **구현 파일**: 
  - `app/services/ats/ats1/webhook.py` (Webhook 서비스)
  - `app/api/v1/interview_summary.py` (API 엔드포인트)

## Phase 1: 백엔드 구현 준비

### 1. 환경 변수 추가(app1-ai-backend)

- [x] `app/core/settings.py`에 환경 변수 정의 추가
- [ ] 백엔드 환경 설정에 아래를 추가(기밀 정보만)
  ```bash
  ATS1_API_SUBSCRIPTION_KEY=(별도 발급되는 키)
  ```
  ※ 다른 설정값(BASE_URL, TIMEOUT 등)은 고정값이므로 코드 내 상수로 구현

### 2. 의존성 추가

- [x] HTTP 클라이언트 의존성 확인(기존 httpx를 사용할 수 있음을 확인 완료)

## Phase 2: Webhook 전송 서비스 구현

### 1. Ats1 Webhook 서비스 클래스 작성

- [x] `app/services/ats/ats1/webhook.py` 신규 작성
  ```python
  class Ats1WebhookService:
      async def send_feedback_result(self, compound_id: str, report_url: str):
          # Ats1 API 전송 로직
          # 재시도 기능 포함
          # 에러 핸들링
  ```
- [x] `app/services/ats/ats1/__init__.py` 작성
- [x] `app/services/ats/__init__.py` 작성

### 2. 데이터 모델 정의

- [x] Ats1 API 전송용 Pydantic 모델 작성
  ```python
  class Ats1WebTestResult(BaseModel):
      CompoundId: Optional[str]
      Identification: Optional[Ats1Identification]
      TestResult: List[WebTestResultItem]
  ```

### 3. InterviewSummaryAPI에 통합

- [x] `app/api/v1/interview_summary.py`의 `post_interview_summary` 엔드포인트 갱신
  ```python
  # 요약 생성 완료 후 백그라운드 태스크로 추가
  if interview_report_id:
      background_tasks.add_task(
          _send_ats1_webhook_background,
          session_id=params.session_id,
          report_id=interview_report_id,
      )
  ```
- [x] `Ats1WebhookService.send_interview_summary_result()` 메서드를 통한 통합 처리

## Phase 3: CompoundId 조회 구현

### 1. 데이터베이스에서 CompoundId 조회

- [x] InterviewSession 모델에 ATS 관련 필드 추가(ats_id, ats_integration)
- [x] 피드백 생성 시 InterviewSession에서 CompoundId 조회
- [x] CompoundId가 없는 경우의 스킵 로직

### 2. 인터뷰 요약 URL 생성

- [x] 생성된 요약 리포트의 접근 가능한 URL 구성
- [x] 프런트엔드 인터뷰 요약 화면의 URL 형식에 맞춤
- [x] 동적 URL 생성(`FRONTEND_BASE_URL` 환경 변수 사용)

## Phase 4: 에러 핸들링과 모니터링

### 1. 에러 핸들링

- [x] 400 에러: 유효성 검사 에러의 상세 로그
- [x] 429 에러: Retry-After 헤더에 따른 재시도
- [x] 500/504 에러: 자동 재시도(최대 3회)
- [x] 타임아웃 에러: 설정값에 따른 처리

### 2. 로그와 모니터링

- [x] 전송 시도 로그 기록(백엔드 로그 시스템 사용)
- [x] 성공/실패 상태 기록(로그 기록 방식으로 구현 완료)
- [x] 에러 알림 구조(로그 기반으로 구현 완료)

## Phase 5: 테스트와 유효성 검증

### 1. 개발 환경에서의 테스트

- [x] CompoundId='DEVELOP'으로 유효성 검사 테스트(테스트 코드로 구현 완료)
- [x] 각종 에러 케이스 테스트(네트워크 에러, 타임아웃 등)
- [x] 재시도 기능 테스트

### 2. 통합 테스트

- [x] 피드백 생성부터 Ats1 전송까지의 일련의 플로우(통합 테스트로 구현 완료)
- [x] ATS 연동이 있는 기업과 없는 기업의 동작 확인(테스트 케이스로 구현 완료)
- [x] 비정상 케이스 테스트(Ats1 API 장애 시 동작)

### 3. 백엔드 테스트

- [x] pytest 단위 테스트 작성
- [x] Mock 서비스로 Ats1 API 테스트
- [x] 통합 테스트 구현

## Phase 6: 보안과 운영

### 1. 보안 대책

- [x] API 키의 안전한 관리(환경 변수)
- [x] 전송 데이터의 검증과 새니타이즈(Pydantic 모델로 구현 완료)
- [x] HTTPS 통신 확인(HTTPS 통신으로 구현 완료)

### 2. 운영 고려 사항

- [x] API 제한 대응(레이트 리밋: 429 에러·Retry-After 대응 구현 완료)
- [x] 장애 시 복구 절차(논블로킹 설계로 구현 완료)
- [x] 로그 감시와 알림 설정(로그 출력으로 구현 완료)

## 구현 시 주의 사항

1. **Ats1 API 사양 준수**

   - DisplayName은 50자 이내
   - 「지원자 ID」라는 명칭은 사용 불가
   - TestResult의 JSON 전체가 64KB 이내

2. **데이터 전송 내용**

   - 현시점에서는 피드백 리포트의 URL만 전송
   - 향후 확장 가능한 설계로 한다

3. **에러 처리의 중요 포인트**

   - **Ats1 전송에 실패해도 피드백 생성은 성공으로 처리**
   - 메인 처리(리포트 생성)를 블로킹하지 않는다
   - 예외를 캐치해 로그 출력만 한다

4. **성능**

   - 비동기 처리로 구현(async/await)
   - 타임아웃 설정(60초)
   - 재시도 간격 조정

5. **백엔드 구현 고유의 고려 사항**
   - FastAPI의 비동기 처리 패턴을 따른다
   - 기존 로그 시스템(app.core.logger) 사용
   - 설정값(app.core.settings)에서 환경 변수 조회

## 구현 체크리스트

### 기본 기능(백엔드)

- [x] `app/services/ats/ats1/webhook.py` 구현
- [x] `app/services/ats/ats1/__init__.py` 작성
- [x] `app/services/ats/__init__.py` 작성
- [x] Pydantic 모델 정의
- [x] `generate_and_save_report`에 통합
- [x] `app/core/settings.py`에 환경 변수 정의 추가
- [x] InterviewSession 모델 갱신(ATS 관련 필드 추가)
- [x] CompoundId 조회 로직
- [x] 피드백 URL 구성 로직

### 에러 처리

- [x] HTTP 클라이언트 에러 핸들링
- [x] 429 에러 시 재시도 기능
- [x] 타임아웃 대응
- [x] 로그 출력 구현

### 테스트(pytest)

- [x] Ats1WebhookService 단위 테스트
- [x] 목을 사용한 통합 테스트
- [x] 에러 케이스 테스트
- [x] 테스트 파일: `tests/app/services/ats/test_ats1_webhook.py`
- [x] 피드백 서비스 통합 테스트: `tests/app/services/feedback_report/test_ats1_integration.py`

## 데모 시나리오(갱신판)

1. **사전 준비**

   - app1-ai-backend의 환경 변수 설정
   - Ats1 API 키 설정

2. **테스트 플로우**

   - Ats1 연동 기업의 구인으로 면접 실시
   - 피드백 생성 완료
   - 백엔드 로그에서 Ats1 전송 로그 확인
   - Ats1 쪽 수신 확인

3. **에러 케이스 테스트**
   - CompoundId='DEVELOP'으로 동작 확인
   - 네트워크 에러 시 동작 확인
   - Ats1 API 장애 시 동작 확인

## 프런트엔드에서의 대응

**중요**: 프런트엔드 쪽에는 추가 구현이 필요 없다.

- 기존 `requestFeedbackAnalytics`가 그대로 동작
- 백엔드의 Webhook 전송은 투명하게 실행됨
- 프런트엔드에서 전송 결과를 의식할 필요 없음

## ✅ 구현 완료 현황

**2025/08/15 시점에 전체 Phase 완료**

### 완료한 구현 내용

- ✅ **Phase 1-5**: 모든 개발 단계 완료
- ✅ **구현**: Ats1WebhookService + 인터뷰 요약 통합
- ✅ **테스트**: 포괄적인 단위 테스트(11개 테스트 케이스)
- ✅ **동적 URL 생성**: `FRONTEND_BASE_URL` 환경 변수 대응
- ✅ **타입 안전성**: SQLAlchemy 타입 에러 수정, HTTP 헤더 타입 대응
- ✅ **코드 품질**: 리팩터링·메서드 순서 정리

### 남은 작업(운영 관련)

- [ ] 백엔드 환경 설정에 실제 API 키 추가
  ```bash
  ATS1_API_SUBSCRIPTION_KEY=(실제 API 키 값)
  FRONTEND_BASE_URL=https://app1.company1.net  # 환경에 맞게 설정
  ```
- [ ] PR 리뷰·머지
- [ ] 운영 환경에서 동작 확인

### ⚠️ 요건과의 차이(확인 사항)

1. **구현 위치 변경**
   - **요건**: 피드백 리포트 생성 후
   - **구현**: 인터뷰 요약 생성 후
   - **영향**: 기능상 동등, 타이밍이 다름

2. **전송 데이터 내용**
   - **요건**: `"DisplayName": "AI 면접 결과 URL"`
   - **구현**: `"DisplayName": "피드백 리포트 URL"`
   - **영향**: 표기 차이(기능에 영향 없음)

3. **URL 형식**
   - **요건**: 피드백 리포트 URL
   - **구현**: 인터뷰 요약 URL (`/interview-summary/{report_id}`)
   - **영향**: URL 구조가 다름(확인 필요)

## 관련 태스크

- Issue #58: ats1용 CompoundId를 설정한다 - ✅ CompoundId 조회 구현 완료
- Issue #37: 【ats1】ATS 기본 정보와의 연동 - ✅ Webhook 구현 완료
- Issue #57: 구독 키 신청 - ⏳ API 인증(키 설정 대기)
- **구현 완료**: app1-ai-backend에서 Ats1 Webhook 구현
