# 코드베이스 조사 가이드

보안 체크시트의 질문에 답할 때 확인해야 할 코드의 위치와 검색 패턴.

## Frontend (app1-frontend)

### 인증 관련

| 기능 | 파일 경로 | 확인 내용 |
| ------------------ | ----------------------------------------- | -------------------------------- |
| NextAuth 설정 | `src/app/api/auth/[...nextauth]/route.ts` | 인증 프로바이더, 세션 관리 |
| 미들웨어 | `src/middleware.ts` | 인증 가드, 라우트 보호 |
| 인증 가드 | `src/middleware/auth-guard.ts` | 토큰 검증 |
| 회원 가입 | `src/app/api/auth/signup/route.ts` | 사용자 등록, 타이밍 공격 대책 |
| 비밀번호 변경 | `src/app/api/change-password/route.ts` | 비밀번호 변경 플로우 |
| 비밀번호 재설정 | `src/app/api/forgot-password/route.ts` | 재설정 플로우 |

### 암호화·보안

| 기능 | 파일 경로 | 확인 내용 |
| ------------------ | --------------------------- | ------------------ |
| 세션 토큰 | `src/libs/session-token.ts` | JWT 서명 (HS256) |
| Redis 접속 | `src/libs/redis.ts` | 캐시 접속 설정 |

### 로그 기능

| 기능 | 파일 경로 | 확인 내용 |
| ----------------- | ------------------------------------- | ---------------------- |
| 액션 로그 API | `src/app/api/action-logs/route.ts` | Cloud Logging으로 전송 |
| 로그 훅 | `src/hooks/use-action-logger.hook.ts` | 클라이언트 측 로그 수집 |

### 데이터베이스

| 기능 | 파일 경로 | 확인 내용 |
| --------------- | --------------------------------- | ------------------------ |
| Prisma 스키마 | `prisma/schema.prisma` | AlloyDB용 스키마 |

### 파일 업로드

| 기능 | 파일 경로 | 확인 내용 |
| ------------------ | ----------------------------------------- | ---------------------- |
| 이력서 업로드 | `src/app/api/upload-resume-file/route.ts` | GCS/S3 업로드 |

---

## Backend (app1-ai-backend)

### 인증·인가

| 기능 | 파일 경로 | 확인 내용 |
| ------------ | ---------------------------------------------- | ------------------------ |
| RBAC 설정 | `app/core/rbac/` | Firebase 인증, 역할 관리 |
| 권한 정의 | `app/core/rbac/permissions.yaml` | 5단계 역할 정의 |
| 인증 의존성 | `app/core/rbac/dependencies.py` | FastAPI 의존성 주입 |
| 인증 서비스 | `app/core/cognitive_services_authenticator.py` | Azure/AWS 인증 연동 |

### 로그 기능

| 기능 | 파일 경로 | 확인 내용 |
| -------- | --------------------------------- | ----------------- |
| 대화 로그 | `app/services/dialogue_logger.py` | GCS에 로그 저장 |
| 로그 설정 | `app/core/logger/logging.yaml` | Cloud Logging 통합 |

### CORS·보안

| 기능 | 파일 경로 | 확인 내용 |
| ------------ | ---------------------- | ---------------------------- |
| 메인 앱 | `app/main.py` | CORS 설정, 에러 핸들링 |
| 설정 | `app/core/settings.py` | 환경별 설정 |

---

## Infrastructure (app1-gcp-infra, app2-gcp-infra)

### TLS/SSL

| 기능 | 파일 경로 | 확인 내용 |
| ---------------- | --------------------------------- | -------------------- |
| 로드 밸런서 | `modules/load-balancer/main.tf` | HTTPS 설정 |
| SSL 인증서 | `modules/ssl_certificate/main.tf` | Google-managed 인증서 |

### 데이터베이스 암호화

| 기능 | 파일 경로 | 확인 내용 |
| ------- | ------------------------------- | -------------------------- |
| AlloyDB | `modules/alloy_db_init/main.tf` | 저장 시 암호화, 백업 |

### 네트워크 보안

| 기능 | 파일 경로 | 확인 내용 |
| ----------- | ----------------------------- | --------------------------------- |
| VPC | `modules/network/main.tf` | VPC, 서브넷, 방화벽 |
| Cloud Armor | `modules/cloud-armor/main.tf` | WAF, DDoS 보호 |

### 시크릿 관리

| 기능 | 파일 경로 | 확인 내용 |
| -------------- | ------------------------ | --------------------- |
| Secret Manager | `modules/secret/main.tf` | API 키, 인증 정보 관리 |

### 서비스 계정

| 기능 | 파일 경로 | 확인 내용 |
| ------------ | -------------------- | -------- |
| Cloud Run SA | `modules/sa/main.tf` | 권한 설정 |

---

## 검색 패턴

### 인증 관련 조사

```bash
grep -r "NextAuth\|Cognito\|Firebase" --include="*.ts" --include="*.py"
```

### 암호화 조사

```bash
grep -r "encrypt\|TLS\|SSL\|HS256" --include="*.ts" --include="*.tf"
```

### 로그 기능 조사

```bash
grep -r "action-log\|Cloud.*Logging\|dialogue_logger" --include="*.ts" --include="*.py"
```

### 비밀번호 정책 조사

```bash
grep -r "password\|PasswordPolicy" --include="*.ts" --include="*.py"
```
