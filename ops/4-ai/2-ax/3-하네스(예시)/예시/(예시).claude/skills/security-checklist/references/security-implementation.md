# 현재 구현 상황 요약

AI 면접 프로젝트의 보안 구현 상황을 정리한 문서.

## 구현 상황 목록

| 카테고리       | 기능                 | 상태       | 비고                               |
| -------------- | -------------------- | ---------- | ---------------------------------- |
| 통신 암호화     | TLS 1.2/1.3          | 대응 완료     | Google-managed SSL 인증서           |
| 저장 시 암호화   | AlloyDB              | 대응 완료     | Google 관리 키로 암호화             |
| 저장 시 암호화   | GCS(영상·음성 등)  | 대응 완료     | Google 관리 키로 기본 암호화   |
| 저장 시 암호화   | Redis 전송 중          | 미대응     | transit_encryption_mode = DISABLED |
| 인증           | 로그인 인증         | 대응 완료     | NextAuth + Cognito(앱 계층)/company1-idp-platform(관리 화면) |
| 인증           | MFA                  | 대응 완료     | SMS MFA(company1-idp-platform)   |
| 접근 제한   | IP 주소 제한       | 대응 완료     | 제공 개시 완료                         |
| 접근 제한   | 단말 제한             | 미대응     | -                                  |
| 계정 관리 | 개별 ID 관리           | 대응 완료     | 메일 주소 기반               |
| 계정 관리 | 비밀번호 정책   | 대응 완료     | 8자 이상, 대소문자·숫자·기호 필수 |
| 계정 관리 | 계정 잠금     | 대응 완료     | **관리 화면: 10회 실패 시 10분 잠금(company1-idp-platform / Firebase Auth)** |
| 권한 관리       | RBAC                 | 대응 완료     | 5단계 롤(SUPER_ADMIN/HR_MANAGER/HR_STAFF/EVALUATOR/GUEST) |
| 로그 기능       | 액션 로그 취득   | 대응 완료     | Cloud Logging / BigQuery / GCS, 보관 2년 이상 |
| 로그 기능       | 로그 다운로드 UI   | 미제공     | 고객용 UI 미제공(요청 기반으로 개별 제공) |
| 데이터 저장     | 파일 업로드 | 대응 완료     | GCS(면접 영상 chunk·사전 폼 첨부) |
| 메일         | 임의 메일 발송       | 기능 없음   | 시스템 알림(Cognito)만        |
| 데이터 저장     | Amazon S3            | 미사용     | 면접 영상·지원 서류는 GCS에 보관    |
| 데이터 삭제     | 관리 화면에서의 개인정보 삭제 | 기능 없음 | 요청 기반으로 대응                 |
| 위탁처         | 클라우드 사업자       | -          | Google Cloud + AWS(인증 기반만). Sora·SendGrid는 미사용 |

---

## 상세 설명

### 1. 통신 경로의 암호화

**구현 상황**: 대응 완료

- **TLS 버전**: TLS 1.2 / 1.3
- **인증서**: Google-managed SSL 인증서(자동 갱신)
- **로드 밸런서**: Google Cloud Load Balancer
- **HTTPS 강제**: HTTP→HTTPS 리다이렉트 설정 완료

**관련 코드**:

- `modules/load-balancer/main.tf`
- `modules/ssl_certificate/main.tf`

---

### 2. 저장 데이터의 암호화

**구현 상황**: 대응 완료(일부 주의점 있음)

#### AlloyDB (PostgreSQL 15)

- **저장 시 암호화**: Google 관리 키로 암호화
- **백업 암호화**: 대응 완료
- **지속적 백업**: 14일간의 복구 윈도우

#### Redis (Memorystore)

- **전송 중 암호화**: **미대응** (`transit_encryption_mode = DISABLED`)
- **네트워크**: Private Service Access로 보호

**관련 코드**:

- `modules/alloy_db_init/main.tf`
- `modules/memorystore/main.tf`

---

### 3. 인증 기능

**구현 상황**: 대응 완료

#### 프런트엔드

- **NextAuth.js** + **AWS Cognito**
- **인증 프로바이더**:
  - Credentials Provider(메일/비밀번호)
  - Loginless Provider(세션 토큰)
  - OAuth Provider（Google Sign-in）
- **JWT 서명**: HS256(NEXTAUTH_SECRET 사용)
- **타이밍 공격 대책**: 가입에서 200ms 최소 응답 시간

#### 백엔드

- **Firebase 인증**: RBAC 구현
- **5단계 롤**:
  - SUPER_ADMIN (Level 100)
  - HR_MANAGER (Level 80)
  - HR_STAFF (Level 60)
  - EVALUATOR (Level 40)
  - GUEST (Level 20)

**관련 코드**:

- `src/app/api/auth/[...nextauth]/route.ts`
- `app/core/rbac/permissions.yaml`

---

### 4. 비밀번호 정책

**구현 상황**: 대응 완료

- **글자 수**: 8자 이상(상한 없음)
- **문자 종류**: 대문자·소문자·숫자·기호 각 1자 이상 필수, 공백 금지
- **계정 잠금(관리 화면 로그인)**: company1-idp-platform(Firebase Auth)에서 **10회 연속 실패 시 10분 잠금**
- **계정 잠금(앱 계층 NextAuth 경유 Cognito 로그인)**: Cognito 표준(5회 실패 시 최대 15분·지수 백오프)
- **구현 근거**: `src/utils/format.ts`의 `checkPasswordFormat`

---

### 5. 로그 기능

**구현 상황**: 부분 대응

#### 내부 로그(대응 완료)

- **액션 로그**: Cloud Logging으로 송신
  - 페이지 이동
  - 사용자 액션
  - JavaScript 에러
  - 브라우저 정보
- **대화 로그**: GCS에 저장

#### 고객용 기능(2026/3 예정)

- **조작 로그 UI**: 미제공
- **로그 다운로드**: 미제공

**관련 코드**:

- `src/app/api/action-logs/route.ts`
- `app/services/dialogue_logger.py`

---

### 6. 제공 예정 기능(2026년 3월)

| 기능              | 상세                                   |
| ----------------- | -------------------------------------- |
| 조작 로그 표시      | 고객용 로그 표시 UI                     |
| 로그 다운로드  | CSV/JSON으로 로그 내보내기           |

---

### 7. 시크릿 관리

**구현 상황**: 대응 완료

- **Google Cloud Secret Manager**: API 키, 인증 정보를 일원 관리
- **관리 대상**:
  - 데이터베이스 비밀번호
  - OpenAI API 키
  - Azure 인증 정보
  - NextAuth 시크릿
  - Cognito 인증 정보

**관련 코드**:

- `modules/secret/main.tf`

---

### 8. 네트워크 보안

**구현 상황**: 대응 완료

- **VPC**: 커스텀 VPC, 서브넷 분리
- **Private Service Connect**: AlloyDB, Redis는 PSC 경유
- **Cloud NAT**: 외부 통신용 NAT Gateway
- **Cloud Armor**: WAF, DDoS 보호(기본 규칙)
- **방화벽**: HTTP/HTTPS만 허용

**관련 코드**:

- `modules/network/main.tf`
- `modules/cloud-armor/main.tf`

---

## 최종 갱신

- **갱신일**: 2026년 5월
- **확인 버전**: app1-gcp-infra, app2-gcp-infra의 최신 커밋
- **직근 변경**: 계정 잠금 사양(10회/10분·Firebase Auth) 확정, GCS 암호화 명기, 비밀번호 정책을 구현에 맞추어 수정
