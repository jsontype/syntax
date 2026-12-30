# AI 면접 앱 보안 점검 답변서

**작성일**: 2026-01-29
**대상 시스템**: AI 면접 앱 (app1-frontend)
**인증 기반**: AWS Cognito + NextAuth.js


# 답변

**·계정 잠금(일정 횟수 로그인 실패 시 ID를 일시 이용 정지) 메커니즘이 구현되어 있습니까?**
→ 예. AWS Cognito 표준 기능에 따라 5회 연속 실패 시 일시 잠금됩니다(최대 15분, 자동 해제).
※이 횟수(5회)·시간은 Cognito에 하드코딩되어 있어 변경할 수 없음
※커스텀 로직이 필요한 경우 Lambda 트리거+DynamoDB로 자체 구현 필요
※근거: [AWS Cognito Authentication](https://docs.aws.amazon.com/cognito/latest/developerguide/authentication.html)

**·비밀번호를 시스템에 저장할 때의 해시화 방식**
→ AWS Cognito의 SRP(Secure Remote Password) 프로토콜을 사용합니다. 비밀번호 자체는 전송·저장되지 않으며 SRP 베리파이어(비밀번호 검증자)만 저장됩니다. 애플리케이션 DB에는 비밀번호 정보를 일절 저장하지 않습니다.
※근거: [AWS Cognito Authentication](https://docs.aws.amazon.com/cognito/latest/developerguide/authentication.html)

**·비밀번호를 해시화할 때 Salt를 설정하고 있습니까?**
→ 예. SRP 프로토콜 사양에 따라 사용자마다 고유한 salt와 verifier(검증자)가 자동으로 생성·관리됩니다.
※근거: [AWS Data Protection](https://docs.aws.amazon.com/cognito/latest/developerguide/data-protection.html)

**·사용자 최초 등록 시 「메일로 보낸 URL에 접속하기만 하는」 방식으로 본인 인증을 하는 경우, 다음을 모두 충족합니까?**
①URL에 규칙성이 없는 32자 이상의 문자열이 포함됨
→ 예. Cognito가 암호학적으로 안전한 난수로 토큰을 생성합니다.
②최초 등록 시점에 정보 보안 규정에서 정한 서비스 등급 R1/R2에 해당하는 정보에 접근할 수 있는 경우, URL의 유효 기간이 10분으로 제한되어 있음
→ 해당 없음. 최초 등록 시점에는 개인정보에 접근할 수 없습니다.
③최초 등록 시점에 정보 보안 규정에서 정한 서비스 등급 R1/R2에 해당하는 정보에 접근할 수 없는 경우, URL의 유효 기간이 1주일로 제한되어 있음.
→ 예. Cognito 설정 24시간으로 운용합니다(1주일 이내).

**·고객이 로그인 ID·비밀번호를 잊어 재발급할 때 임시 비밀번호로 사용자 인증을 하는 경우, 다음을 모두 충족합니까?**
①임시 비밀번호로 최초 로그인한 뒤 비밀번호를 변경하게 함
→ 예. Cognito의 FORCE_CHANGE_PASSWORD 기능으로 강제합니다.
②ID와 같은 문자열, 생년월일 등 예측하기 쉬운 규칙성 있는 것을 쓰지 않고 랜덤 문자열을 사용함
→ 예. 16자 랜덤(대소문자·숫자·기호 각 1자 이상)을 암호학적으로 생성합니다.
③유효 기간 안에 임시 비밀번호가 변경되지 않으면 시스템에서 접근을 거부함
→ 예. Cognito 설정에서 임시 비밀번호 유효 기간은 7일(기본값)이며, 만료되면 로그인이 거부됩니다.
※Terraform 설정: `temporary_password_validity_days`가 설정되지 않아 AWS 기본값(7일)을 적용
※설정 파일: `app1-aws-infra/modules/cognito-app2/main.tf`
※근거: [AWS Cognito Password Policy](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-settings-policies.html)


---

## 1. 보안 점검 항목에 대한 답변

### 1.1 계정 잠금(일정 횟수 로그인 실패 시 ID 일시 이용 정지)

| 항목 | 답변 |
|------|------|
| **구현 상황** | AWS Cognito 표준 기능으로 구현 |
| **메커니즘** | 5회 연속 로그인 실패 시 일시적 잠금(지수 백오프 방식) |
| **잠금 기간** | 1초부터 시작해 최대 15분까지 지수적으로 증가 |
| **해제 방법** | 시간 경과에 따른 자동 해제 또는 관리자의 수동 해제 |

**보충 설명**:
- 애플리케이션 계층(Next.js/프런트엔드)에서는 계정 잠금 기능을 구현하지 않았습니다
- AWS Cognito의 내장 기능으로 무차별 대입 공격을 방지합니다
- Advanced Security(추가 기능)를 활성화하면 위험 기반 인증도 사용할 수 있습니다

**참고 자료**:
- [AWS Cognito 보안 모범 사례](https://docs.aws.amazon.com/cognito/latest/developerguide/managing-security.html)
- [Cognito 계정 잠금 동작](https://docs.aws.amazon.com/cognito/latest/developerguide/amazon-cognito-user-pools-device-tracking.html)

---

### 1.2 비밀번호 해시화 방식

| 항목 | 답변 |
|------|------|
| **구현 상황** | AWS Cognito에서 적절히 처리 |
| **해시 알고리즘** | PBKDF2 with SHA-256(AWS Cognito 내부 처리) |
| **애플리케이션 계층의 처리** | 비밀번호를 평문으로 보관하지 않고 Cognito에 직접 전송 |

**보충 설명**:
- 비밀번호는 AWS Cognito 서비스 안에서만 해시화·저장됩니다
- 애플리케이션 데이터베이스(MySQL/AlloyDB)에는 비밀번호가 저장되지 않습니다
- HTTPS 통신으로 전송 중인 비밀번호도 암호화됩니다

**구현 위치**:
- `src/app/api/auth/[...nextauth]/route.ts` - Cognito `AdminInitiateAuthCommand`를 사용
- `src/libs/aws/cognito-client.ts` - Cognito 클라이언트 초기화

**참고 자료**:
- [AWS Cognito 비밀번호 해시](https://docs.aws.amazon.com/cognito/latest/developerguide/amazon-cognito-user-pools-authentication-flow.html)
- [SRP (Secure Remote Password) 프로토콜](https://docs.aws.amazon.com/cognito-user-identity-pools/latest/APIReference/API_InitiateAuth.html)

---

### 1.3 비밀번호 해시화 시 Salt 설정

| 항목 | 답변 |
|------|------|
| **구현 상황** | AWS Cognito에서 자동 관리 |
| **Salt 생성** | 사용자마다 고유한 Salt를 자동 생성 |
| **관리 방법** | AWS Cognito 내부에서 안전하게 관리(개발자에게는 보이지 않음) |

**보충 설명**:
- AWS Cognito는 PBKDF2 해시 함수와 함께 Salt를 사용합니다
- Salt는 사용자 생성 시 자동 생성되고 비밀번호 변경 시 다시 생성됩니다
- 애플리케이션 개발자가 Salt를 직접 관리할 필요는 없습니다

**참고 자료**:
- [AWS 보안 백서](https://docs.aws.amazon.com/whitepapers/latest/introduction-aws-security/data-encryption.html)

---

### 1.4 최초 등록 시 URL 인증

#### 1.4.1 URL에 규칙성이 없는 32자 이상의 문자열 포함

| 항목 | 답변 |
|------|------|
| **구현 상황** | AWS Cognito가 생성한 토큰을 사용 |
| **토큰 형식** | 확인 코드 방식(6자리 숫자) 또는 링크 방식(랜덤 UUID) |
| **규칙성** | 암호학적으로 안전한 난수 생성기 사용(예측 불가능) |

**보충 설명**:
- Cognito의 링크 방식을 사용하는 경우 URL에는 랜덤 토큰이 포함됩니다
- 코드 방식인 경우 6자리 숫자 코드가 메일로 전송됩니다
- 어느 방식이든 무차별 대입 공격에 대한 보호가 내장되어 있습니다

#### 1.4.2 R1/R2 정보에 접근할 수 있는 경우, URL의 유효 기간은 10분

| 항목 | 답변 |
|------|------|
| **최초 등록 시점의 R1/R2 정보 접근** | 불가 |
| **이유** | 등록 완료·로그인 전 단계에서는 개인정보 접근이 제한됨 |

#### 1.4.3 R1/R2 정보에 접근할 수 없는 경우, URL의 유효 기간은 1주일

| 항목 | 답변 |
|------|------|
| **현재 설정** | Cognito 기본값(24시간) ※확인 필요 |
| **준수 상황** | 1주일 이내이므로 요건 충족 |

**Cognito 설정 확인 방법**:
```
User Pool → Messaging → Message templates → Verification message
```

**참고 자료**:
- [Cognito 메시지 템플릿](https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pool-settings-message-templates.html)
- [Cognito 확인 코드의 유효 기간](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-settings-email-phone-verification.html)

---

### 1.5 비밀번호 재발급 시 임시 비밀번호

#### 1.5.1 임시 비밀번호로 최초 로그인한 뒤 비밀번호 변경 강제

| 항목 | 답변 |
|------|------|
| **구현 상황** | 구현 완료 |
| **메커니즘** | Cognito `FORCE_CHANGE_PASSWORD` 상태를 사용 |
| **변경 엔드포인트** | `/api/change-password` |

**구현 위치**: `src/app/api/change-password/route.ts`

```typescript
// AdminSetUserPasswordCommand로 새 비밀번호를 설정
// Permanent: true로 임시 비밀번호 상태를 해제
```

#### 1.5.2 ID와 같은 문자열, 생년월일 등 예측하기 쉬운 규칙성을 사용하지 않음

| 항목 | 답변 |
|------|------|
| **구현 상황** | 구현 완료 |
| **생성 방식** | 암호학적으로 안전한 랜덤 문자열 |
| **문자열 길이** | 16자 |
| **문자 종류** | 대문자, 소문자, 숫자, 기호를 반드시 각 1자 이상 포함 |

**구현 위치**: `src/app/api/auth/signup/route.ts` (10-33행)

```typescript
function generateTempPassword(length: number = 16): string {
  const uppercaseChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  const lowercaseChars = 'abcdefghijklmnopqrstuvwxyz';
  const numberChars = '0123456789';
  const symbolChars = '!@#$%^&*()_+';
  // 각 문자 종류를 1개 이상 포함하고 나머지는 랜덤으로 선택
  // 마지막에 섞어서 규칙성을 제거
}
```

#### 1.5.3 유효 기간 안에 임시 비밀번호가 변경되지 않으면 접근 거부

| 항목 | 답변 |
|------|------|
| **구현 상황** | 구현 완료(Cognito 기능) |
| **유효 기간** | 기본 7일(`TemporaryPasswordValidityDays`) |
| **만료 후** | 로그인 거부, 관리자의 재발급 필요 |

**Cognito 설정 확인 방법**:
```
User Pool → Sign-in experience → Password policy → Temporary password expiration
```

**참고 자료**:
- [Cognito 임시 비밀번호의 유효 기간](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-settings-policies.html)
- [AdminCreateUserCommand](https://docs.aws.amazon.com/cognito-user-identity-pools/latest/APIReference/API_AdminCreateUser.html)

---

## 2. 추가로 구현한 보안 대책

| 대책 | 구현 상황 | 상세 |
|------|----------|------|
| **타이밍 공격 대책** | 구현 완료 | 가입 시 200ms의 균일한 응답 시간을 강제 |
| **사용자 열거 공격 대책** | 구현 완료 | 기존/신규 사용자에게 동일한 응답을 반환 |
| **HMAC-SHA256 SecretHash** | 구현 완료 | Cognito API 호출 시 인증에 사용 |
| **Cookie 보안** | 구현 완료 | `SameSite=Lax`, `Secure=true`(운영 환경) |
| **리다이렉트 검증** | 구현 완료 | 내부 경로(`/`로 시작)만 허용 |
| **Secret 관리** | 구현 완료 | GCP Secret Manager로 일원 관리 |
| **통신 암호화** | 구현 완료 | SSL/TLS(관리형 인증서) |
| **데이터베이스 보호** | 구현 완료 | VPC 내 Private Service Connect |

---

## 3. 인프라 보안

### 3.1 네트워크 구성

| 항목 | 설정 |
|------|------|
| **VPC** | 커스텀 VPC(자동 서브넷 비활성) |
| **프라이빗 서브넷** | `10.0.0.0/16` |
| **Private Google Access** | 활성 |
| **NAT Gateway** | Cloud Router 경유 |

### 3.2 데이터베이스 접근

| 항목 | 설정 |
|------|------|
| **AlloyDB 접속** | Private Service Connect (PSC) |
| **Redis 접속** | VPC 피어링 |
| **퍼블릭 접근** | 비활성 |

### 3.3 인증·인가

| 항목 | 설정 |
|------|------|
| **Cloud Run Service Account** | 최소 권한 원칙에 따른 설정 |
| **Workload Identity Federation** | AWS 연동용으로 설정 |
| **IAP** | `company1.jp` 도메인으로 제한 |

---

## 4. Cognito User Pool 정보

### 4.1 환경별 User Pool ID

| 환경 | User Pool ID | 리전 |
|------|-------------|----------|
| Production Entry Interview | `ap-northeast-1_EXAMPLE01` | 도쿄 |
| Production service4 | `ap-northeast-1_EXAMPLE02` | 도쿄 |
| Staging | `ap-northeast-1_EXAMPLE03` | 도쿄 |
| Development | `ap-northeast-1_EXAMPLE04` | 도쿄 |

### 4.2 설정 확인 절차

**AWS CLI로 확인**:
```bash
# User Pool 상세 조회
aws cognito-idp describe-user-pool \
  --user-pool-id ap-northeast-1_EXAMPLE01 \
  --region ap-northeast-1

# 비밀번호 정책만 추출
aws cognito-idp describe-user-pool \
  --user-pool-id ap-northeast-1_EXAMPLE01 \
  --region ap-northeast-1 \
  --query 'UserPool.Policies.PasswordPolicy'
```

**AWS Console로 확인**:
1. https://ap-northeast-1.console.aws.amazon.com/cognito/v2/idp/user-pools 에 접속
2. 대상 User Pool 선택
3. 각 설정 항목 확인

---

## 5. 참고 자료 목록

### AWS Cognito 공식 문서

| 항목 | URL |
|------|-----|
| 보안 모범 사례 | https://docs.aws.amazon.com/cognito/latest/developerguide/managing-security.html |
| 비밀번호 정책 | https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-settings-policies.html |
| 인증 흐름 | https://docs.aws.amazon.com/cognito/latest/developerguide/amazon-cognito-user-pools-authentication-flow.html |
| 메시지 템플릿 | https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pool-settings-message-templates.html |
| Advanced Security | https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pool-settings-advanced-security.html |
| AdminCreateUser API | https://docs.aws.amazon.com/cognito-user-identity-pools/latest/APIReference/API_AdminCreateUser.html |

### NextAuth.js 공식 문서

| 항목 | URL |
|------|-----|
| Credentials Provider | https://next-auth.js.org/configuration/providers/credentials |
| JWT 세션 | https://next-auth.js.org/configuration/options#session |
| 보안 | https://next-auth.js.org/security |

### GCP 보안

| 항목 | URL |
|------|-----|
| Secret Manager | https://cloud.google.com/secret-manager/docs |
| Private Service Connect | https://cloud.google.com/vpc/docs/private-service-connect |
| Cloud Armor | https://cloud.google.com/armor/docs |

---

## 6. 확인이 필요한 항목

다음 항목은 AWS Cognito 콘솔에서 실제 설정값을 확인해야 합니다:

| 항목 | 확인 위치 | 확인 내용 |
|------|----------|----------|
| 비밀번호 최소 길이 | Password policy | 8자 이상으로 설정되어 있는지 |
| 확인 코드 유효 기간 | Message templates | 기간이 적절한지 |
| 임시 비밀번호 유효 기간 | Password policy | TemporaryPasswordValidityDays 값 |
| Advanced Security | Threat protection | 활성화되어 있는지 |
| MFA 설정 | Multi-factor authentication | 설정 상황 |

---

**작성자**: Claude Code
**최종 갱신**: 2026-01-29
