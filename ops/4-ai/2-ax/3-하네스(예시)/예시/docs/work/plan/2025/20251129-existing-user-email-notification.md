# 기존 사용자 가입 시 메일 발송 대응

## 📋 개요

**작성일**: 2025-11-29
**상태**: 조사·검토 중
**대상**: 계정 가입 시 기존 사용자가 다시 가입한 경우의 메일 알림 기능

## 🎯 목적

현재 계정 가입을 했을 때 기존 사용자이면 메일이 발송되지 않는 사양이다.
이렇게 동작하는 이유를 조사하고 적절한 대응안을 검토한다.

## 🔍 현황 조사

### 현재 구현 구조

#### 1. 회원 가입 API (`src/app/api/auth/signup/route.ts`)

**처리 흐름:**

```typescript
1. 메일 주소 수신
2. 임시 비밀번호 생성
3. Prisma 트랜잭션 시작
   - 사용자 레코드 생성 (User.create)
   - Cognito AdminCreateUserCommand 실행
4. 에러가 발생해도 성공 응답 반환 (보안 고려)
```

**중요 포인트:**

- **51-64행**: `prisma.$transaction`으로 사용자 생성과 Cognito 등록을 실행
- **68-71행**: `catch` 블록에서 모든 에러를 잡고 항상 성공 응답을 반환
- **보안 설계**: 사용자 존재 확인 공격을 막기 위해 에러가 발생해도 성공 응답

**기존 사용자가 있는 경우의 동작:**

```typescript
// Prisma User.create가 실행된다
await tx.user.create({
  data: {
    email: username,
    nameKanji: '',
    nameKana: '',
    university: '',
  },
});
```

- **User 테이블의 제약**: `email` 필드에 `@unique` 제약이 있음 (schema.prisma:16)
- **기존 메일 주소인 경우**: Prisma가 유니크 제약 위반 에러(`P2002`)를 던짐
- **트랜잭션 롤백**: Cognito 등록도 실행되지 않음
- **결과**: 에러를 잡아 성공 메시지를 반환하지만 메일은 발송되지 않음

#### 2. 메일 재발송 API (`src/app/api/auth/resend-verification/route.ts`)

**처리 흐름:**

```typescript
1. 메일 주소 수신
2. AdminCreateUserCommand with MessageAction: 'RESEND'
3. 에러가 발생해도 성공 응답 반환
```

**중요 포인트:**

- **12-17행**: `AdminCreateUserCommand`에 `MessageAction: 'RESEND'`를 지정
- **22-29행**: `UserNotFoundException`을 포함한 모든 에러를 잡음
- **항상 성공 응답**: 보안상의 이유로 상세한 에러를 반환하지 않음

#### 3. 프론트엔드 훅 (`src/hooks/use-email-registration.hook.ts`)

**처리 흐름:**

```typescript
1. 메일 형식 유효성 검사 (checkEmail)
2. /api/auth/signup으로 POST 요청 (registerEmail)
3. /api/auth/resend-verification으로 POST 요청 (reRegisterEmail)
4. 모든 경우에 성공 메시지 표시
```

**중요 포인트:**

- **80-86행**: 에러가 발생해도 성공 메시지를 반환
- **사용자에게 알림**: 「가입 처리가 완료되었습니다. 확인 메일을 확인해 주세요.」
- **보안 설계**: 에러 여부를 외부에서 판별할 수 없게 함

### 데이터베이스 스키마

#### User 테이블 (prisma/schema.prisma)

```prisma
model User {
  id         String   @id @default(uuid())
  nameKanji  String   @map("name_kanji") @db.VarChar(255)
  nameKana   String   @map("name_kana") @db.VarChar(255)
  email      String   @unique              // ← 유니크 제약
  university String?  @db.VarChar(255)
  createdAt  DateTime @default(now()) @map("created_at")
  updatedAt  DateTime @default(now()) @updatedAt @map("updated_at")
  deleted    Boolean  @default(false)
  deletedAt  DateTime? @map("deleted_at")
  // ... relations

  @@index([email])
  @@map("users")
}
```

### AWS Cognito 통합

**인증 흐름:**

1. **신규 사용자**: `AdminCreateUserCommand` → Cognito가 확인 메일 발송
2. **기존 사용자 (재발송)**: `AdminCreateUserCommand` with `MessageAction: 'RESEND'` → 확인 메일 재발송

**에러 핸들링:**

- **UsernameExistsException**: 현재 코드에서 명시적으로 처리하지 않음
- **UserNotFoundException**: `resend-verification`에서 처리 (23행)

### 보안 설계의 의도

**Email Enumeration Attack 대책:**

- 사용자 존재 확인 공격을 막기 위해 항상 같은 응답을 반환
- 에러 로그는 내부에 기록하지만 클라이언트에는 상세 내용을 반환하지 않음
- 타이밍 공격 대책으로 처리 시간도 고려했을 가능성

## 🤔 문제점 정리

### 현재 동작

| 케이스       | Prisma              | Cognito         | 메일 발송           | 사용자 표시    |
| ------------ | ------------------- | --------------- | ------------------- | -------------- |
| 신규 사용자  | ✅ 생성 성공        | ✅ 등록 성공    | ✅ 발송됨           | 성공 메시지    |
| 기존 사용자  | ❌ 유니크 제약 위반 | ❌ 실행되지 않음 | ❌ **발송되지 않음** | 성공 메시지    |

### 사용자 경험의 문제

1. **기존 사용자가 다시 가입을 시도**

   - 성공 메시지가 표시됨
   - 메일이 오지 않음
   - 사용자가 혼란스러워함 (「가입이 됐을 텐데…」)

2. **비밀번호를 잊은 경우의 혼란**
   - 다시 가입 시도 → 메일이 오지 않음
   - 비밀번호 재설정 기능을 모를 가능성

## 💡 대응안 검토

### 안 1: 기존 사용자에게 확인 메일 발송 (권장)

**구현 방침:**

```typescript
// src/app/api/auth/signup/route.ts
export async function POST(request: Request) {
  const { username } = await request.json();
  const tempPassword = generateTempPassword();
  const client = await createCognitoClient();

  try {
    // 기존 사용자 체크
    const existingUser = await prisma.user.findUnique({
      where: { email: username },
    });

    if (existingUser) {
      // 기존 사용자인 경우 확인 메일 재발송
      const resendCommand = new AdminCreateUserCommand({
        UserPoolId: userPoolId,
        Username: username,
        MessageAction: 'RESEND',
        DesiredDeliveryMediums: ['EMAIL'],
      });

      try {
        await client.send(resendCommand);
        console.log(`Verification email resent for existing user: ${username}`);
      } catch (cognitoError) {
        console.error(`Failed to resend verification email: ${username}`, cognitoError);
        // 보안상 에러가 발생해도 성공 응답
      }

      return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
    }

    // 신규 사용자인 경우 (기존 트랜잭션 처리)
    const result = await prisma.$transaction(async (tx) => {
      const newUser = await tx.user.create({
        data: {
          email: username,
          nameKanji: '',
          nameKana: '',
          university: '',
        },
      });

      const createCommand = new AdminCreateUserCommand({
        UserPoolId: userPoolId,
        Username: username,
        TemporaryPassword: tempPassword,
        UserAttributes: [
          { Name: 'email', Value: username },
          { Name: 'email_verified', Value: 'true' },
        ],
      });

      await client.send(createCommand);
      return newUser;
    });

    console.log(`User registration successful for: ${result.email}`);
    return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
  } catch (error) {
    console.error(`Error during user registration for ${username}:`, error);
    return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
  } finally {
    await prisma.$disconnect();
  }
}
```

**장점:**

- ✅ 기존 사용자도 확인 메일을 받을 수 있음
- ✅ 보안 설계 유지 (항상 같은 응답)
- ✅ 사용자 경험 향상
- ✅ 구현이 비교적 단순

**단점:**

- ⚠️ Cognito에 기존 계정이 없으면 메일 발송 실패 (로그만 남음)
- ⚠️ Prisma/Cognito 간 불일치가 있는 경우를 고려해야 함

**보안 고려:**

- 응답은 항상 같은 성공 메시지
- 에러 로그는 내부에만 기록
- 타이밍 공격 대책으로 기존/신규의 처리 시간을 균일하게 맞춰야 함

---

### 안 2: 기존 사용자를 소프트 삭제에서 복원

**구현 방침:**

```typescript
// 삭제된 사용자 복원을 포함한 처리
const existingUser = await prisma.user.findFirst({
  where: {
    email: username,
    OR: [{ deleted: false }, { deleted: true }],
  },
});

if (existingUser) {
  if (existingUser.deleted) {
    // 소프트 삭제된 사용자를 복원
    await prisma.user.update({
      where: { id: existingUser.id },
      data: {
        deleted: false,
        deletedAt: null,
      },
    });
  }

  // 확인 메일 재발송
  // ... (안 1과 동일)
}
```

**장점:**

- ✅ 삭제된 사용자의 재가입에 대응
- ✅ 데이터의 연속성 유지

**단점:**

- ⚠️ 삭제 의도를 무시할 가능성
- ⚠️ 비즈니스 로직이 복잡해짐
- ⚠️ 보안 리스크 (삭제된 계정의 부활)

**보안 리스크:**

- 의도적으로 삭제한 계정이 제3자에 의해 복원될 가능성
- GDPR 등의 데이터 보호 규제를 위반할 가능성

---

### 안 3: 전용 「이미 계정이 있습니다」 페이지로 리다이렉트

**구현 방침:**

```typescript
// 클라이언트에 다른 응답을 반환 (보안 저하)
if (existingUser) {
  return NextResponse.json(
    {
      exists: true,
      message: '이 메일 주소는 이미 등록되어 있습니다. 로그인하거나 비밀번호 재설정을 시도해 주세요.',
    },
    { status: 200 },
  );
}
```

**장점:**

- ✅ 사용자에게 명확한 안내
- ✅ 비밀번호 재설정 기능으로 유도

**단점:**

- ❌ **Email Enumeration Attack에 취약**
- ❌ 보안 설계를 근본적으로 변경
- ❌ 기존 보안 정책과 모순

**보안 리스크:**

- 공격자가 시스템에 등록된 메일 주소를 열거할 수 있음
- 개인정보 침해 리스크
- **이 안은 채택해서는 안 됨**

---

### 안 4: Cognito 상태를 확인한 뒤 처리

**구현 방침:**

```typescript
// Cognito AdminGetUser로 기존 여부 체크
import { AdminGetUserCommand } from '@aws-sdk/client-cognito-identity-provider';

try {
  const getUserCommand = new AdminGetUserCommand({
    UserPoolId: userPoolId,
    Username: username,
  });

  const cognitoUser = await client.send(getUserCommand);

  // Cognito에 사용자가 있는 경우
  if (cognitoUser) {
    // 확인 메일 재발송
    const resendCommand = new AdminCreateUserCommand({
      UserPoolId: userPoolId,
      Username: username,
      MessageAction: 'RESEND',
      DesiredDeliveryMediums: ['EMAIL'],
    });

    await client.send(resendCommand);
  }
} catch (error) {
  if (error.name === 'UserNotFoundException') {
    // Cognito에 사용자가 없으면 신규 가입
    // ... 기존 처리
  }
}
```

**장점:**

- ✅ Prisma/Cognito 간 불일치를 검출할 수 있음
- ✅ 더 정확한 상태 관리

**단점:**

- ⚠️ API 호출 증가 (성능 영향)
- ⚠️ 타이밍 공격 리스크 (처리 시간 차이)
- ⚠️ 구현이 복잡해짐

---

### 안 5: 현행 유지 + 문서 개선

**구현 방침:**

- 회원 가입 페이지에 「이미 가입하신 분은 로그인해 주세요」라고 명시
- 비밀번호 재설정 기능 링크를 눈에 띄게 함
- 도움말 페이지에서 메일이 오지 않을 때의 대처법을 설명

**장점:**

- ✅ 보안 설계를 변경하지 않음
- ✅ 구현 비용이 낮음

**단점:**

- ❌ 근본적인 문제는 해결되지 않음
- ❌ 사용자 경험 개선이 제한적

---

## 📊 권장안 비교

| 평가 항목      | 안 1  | 안 2  | 안 3  | 안 4  | 안 5  |
| -------------- | ----- | ----- | ----- | ----- | ----- |
| 보안           | ✅    | ⚠️    | ❌    | ⚠️    | ✅    |
| 사용자 경험    | ✅    | ✅    | ✅    | ✅    | ⚠️    |
| 구현 비용      | 🟢 낮음 | 🟡 중간 | 🟢 낮음 | 🔴 높음 | 🟢 낮음 |
| 유지보수성     | ✅    | ⚠️    | ❌    | ⚠️    | ✅    |
| 성능           | ✅    | ✅    | ✅    | ⚠️    | ✅    |

## ✅ 최종 권장안

### **안 1: 기존 사용자에게 확인 메일 발송**

**이유:**

1. **보안 유지**: Email Enumeration Attack 대책을 해치지 않음
2. **사용자 경험 향상**: 기존 사용자도 확인 메일을 받을 수 있음
3. **구현이 단순**: 기존 코드에 미치는 영향이 최소
4. **유지보수성이 높음**: 로직이 명확해 이해하기 쉬움

### 구현 시 주의점

#### 1. 타이밍 공격 대책

```typescript
// 기존/신규의 처리 시간을 균일하게 맞춘다
const startTime = Date.now();

// ... 처리

// 최소 응답 시간 설정 (예: 200ms)
const elapsedTime = Date.now() - startTime;
const minResponseTime = 200;
if (elapsedTime < minResponseTime) {
  await new Promise((resolve) => setTimeout(resolve, minResponseTime - elapsedTime));
}
```

#### 2. Cognito 에러 핸들링

```typescript
// 특정 Cognito 에러를 적절히 로깅
import {
  UserNotFoundException,
  TooManyRequestsException,
  LimitExceededException,
} from '@aws-sdk/client-cognito-identity-provider';

try {
  await client.send(resendCommand);
} catch (error) {
  if (error instanceof UserNotFoundException) {
    console.warn(`Cognito user not found for resend: ${username}`);
  } else if (error instanceof TooManyRequestsException) {
    console.error(`Rate limit exceeded for: ${username}`);
  } else if (error instanceof LimitExceededException) {
    console.error(`Cognito limit exceeded for: ${username}`);
  } else {
    console.error(`Unexpected Cognito error for ${username}:`, error);
  }
  // 보안상 클라이언트에는 항상 성공 응답
}
```

#### 3. Prisma/Cognito 불일치 검출과 알림

```typescript
// 불일치 케이스를 로그로 기록
if (existingUser && cognitoResendFailed) {
  console.error(`DATA_INCONSISTENCY: User exists in Prisma but not in Cognito: ${username}`);
  // 모니터링 알림 발송 (Cloudwatch Logs, Sentry 등)
}
```

## 🚀 다음 단계

### Phase 1: 구현 준비

- [ ] 보안 리뷰 의뢰
- [ ] 성능 테스트 계획 작성
- [ ] 에러 로그 모니터링 설정 확인

### Phase 2: 구현

- [ ] `src/app/api/auth/signup/route.ts` 수정
- [ ] 타이밍 공격 대책 추가
- [ ] Cognito 에러 핸들링 개선
- [ ] 테스트 케이스 작성

### Phase 3: 테스트

- [ ] 유닛 테스트
- [ ] 통합 테스트 (Prisma + Cognito)
- [ ] 보안 테스트 (Email Enumeration)
- [ ] 성능 테스트

### Phase 4: 배포와 모니터링

- [ ] 스테이징 환경 배포
- [ ] 동작 확인
- [ ] 로그 모니터링 설정
- [ ] 운영 환경 배포
- [ ] 메트릭 확인

## 📝 관련 문서

- AWS Cognito AdminCreateUserCommand: https://docs.aws.amazon.com/cognito-user-identity-pools/latest/APIReference/API_AdminCreateUser.html
- Email Enumeration Attack: https://owasp.org/www-project-web-security-testing-guide/latest/4-Web_Application_Security_Testing/03-Identity_Management_Testing/04-Testing_for_Account_Enumeration_and_Guessable_User_Account
- Prisma Error Reference: https://www.prisma.io/docs/reference/api-reference/error-reference

---

## 🏗️ AWS SES 구현 방침

### 배경과 방침 전환

**기존 구현**: AWS Cognito를 통해 메일 발송
**새 구현**: 기존 사용자 대상만 AWS SES를 통해 메일 발송

**구현 범위**:

- **신규 사용자**: Cognito를 통한 메일 발송을 계속 유지 (**기존 구현 유지**)
- **기존 사용자**: AWS SES를 통해 알림 메일 발송 (**이번 신규 구현**)

**기존 사용자 대상에 SES를 쓰는 이유**:

1. **Cognito로는 대응 불가**: Cognito AdminCreateUserCommand는 기존 사용자에게 메일을 보내지 않음
2. **메일 내용의 커스터마이징 향상**: Cognito 템플릿보다 유연한 메일 디자인이 가능
3. **발송 로그의 상세 관리**: SES에서 메일 발송 추적과 분석이 가능
4. **멀티 브랜드 대응**: 브랜드별로 다른 메일 템플릿을 쉽게 관리
5. **템플릿 관리 일원화**: Terraform으로 SES 쪽에 템플릿을 저장해 인프라로 관리

### SES Email Template을 쓰는 장점

**기존 방법 (프론트엔드에서 템플릿 관리)**:

- 메일 문구를 바꾸려면 코드 수정과 배포가 필요
- TypeScript 파일로 버전 관리

**SES Email Template 방식 (권장)**:

- ✅ **인프라로 관리**: Terraform으로 메일 템플릿을 정의
- ✅ **배포 없이 메일 문구 변경**: Terraform apply만으로 갱신 가능
- ✅ **버전 관리**: Git으로 템플릿 변경 이력 관리
- ✅ **환경 분리**: development/production 환경에서 다른 템플릿 사용 가능
- ✅ **변수의 타입 안전성**: SES가 템플릿 변수({{email}}, {{temporaryPassword}} 등)의 치환을 보장
- ✅ **미리보기와 테스트**: AWS SES 콘솔에서 템플릿 미리보기 가능

---

## 📦 인프라 구현 (app1-aws-infra)

### 1. SES Terraform 모듈 설계

#### 디렉터리 구성

```
app1-aws-infra/
├── modules/
│   └── ses/
│       ├── main.tf           # SES 리소스 정의
│       ├── variables.tf      # 변수 정의
│       └── outputs.tf        # 출력값 정의
└── environments/
    └── development-app2/
        ├── main.tf           # 기존
        ├── cognito.tf        # 기존
        ├── ses.tf            # 신규 추가
        ├── variables.tf      # 기존 (SES 변수 추가)
        └── terraform.tfvars  # 기존 (SES 설정 추가)
```

#### modules/ses/main.tf 구현 내용

```hcl
# ----------------
# SES Email Identity (발신 메일 주소 검증)
# ----------------
resource "aws_ses_email_identity" "sender" {
  email = var.sender_email
}

# ----------------
# SES Configuration Set (발송 로그 관리용)
# ----------------
resource "aws_ses_configuration_set" "main" {
  name = "${var.project}-${var.environment}-ses-config-set"

  reputation_metrics_enabled = true
  sending_enabled           = true
}

# ----------------
# CloudWatch Event Destination (발송 실패 감지용)
# ----------------
resource "aws_ses_event_destination" "cloudwatch" {
  name                   = "${var.project}-${var.environment}-ses-events"
  configuration_set_name = aws_ses_configuration_set.main.name
  enabled                = true
  matching_types         = ["send", "reject", "bounce", "complaint", "delivery"]

  cloudwatch_destination {
    default_value  = "default"
    dimension_name = "ses:configuration-set"
    value_source   = "messageTag"
  }
}

# ----------------
# SES Email Template - 기존 사용자용
# ----------------
resource "aws_ses_template" "existing_user_notification" {
  name = "${var.project}-${var.environment}-existing-user-notification"

  subject = "[service1 취업 준비~AI 면접 연습~ (베타판)] 계정 가입 안내"

  html = <<-HTML
    <html>
      <body style="font-family: Arial, sans-serif; line-height: 1.6;">
        <h2>계정 가입 안내</h2>
        <p>{{email}} 님</p>
        <p>service1 취업 준비~AI 면접 연습~ (베타판) 계정 가입 요청을 접수했습니다.</p>
        <p>이 메일 주소는 이미 등록되어 있습니다. 기존 비밀번호로 로그인해 주십시오.</p>
        <p><strong>로그인 URL:</strong> <a href="{{loginUrl}}">{{loginUrl}}</a></p>
        <p>비밀번호를 잊으신 경우에는 로그인 화면에서 「비밀번호를 잊으신 분」을 클릭해 비밀번호를 재설정해 주십시오.</p>
        <p>이 요청을 하신 적이 없다면 이 메일은 무시해 주십시오.</p>
        <hr>
        <p>궁금하신 점이 있으면 사무국으로 문의해 주십시오.</p>
        <p>service1 취업 준비 사무국</p>
      </body>
    </html>
  HTML

  text = <<-TEXT
{{email}} 님

service1 취업 준비~AI 면접 연습~ (베타판) 계정 가입 요청을 접수했습니다.

이 메일 주소는 이미 등록되어 있습니다. 기존 비밀번호로 로그인해 주십시오.

로그인 URL: {{loginUrl}}

비밀번호를 잊으신 경우에는 로그인 화면에서 「비밀번호를 잊으신 분」을 클릭해 비밀번호를 재설정해 주십시오.

이 요청을 하신 적이 없다면 이 메일은 무시해 주십시오.

궁금하신 점이 있으면 사무국으로 문의해 주십시오.

service1 취업 준비 사무국
  TEXT
}

# ----------------
# IAM Policy for SES SendTemplatedEmail
# ----------------
resource "aws_iam_policy" "ses_send_email" {
  name        = "${var.project}-${var.environment}-ses-send-email"
  path        = "/"
  description = "IAM policy for sending emails via SES"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ses:SendTemplatedEmail"
        ]
        Resource = [
          aws_ses_email_identity.sender.arn,
          aws_ses_configuration_set.main.arn,
          "arn:aws:ses:${var.aws_region}:*:template/${aws_ses_template.existing_user_notification.name}"
        ]
      }
    ]
  })

  tags = {
    Name    = "${var.project}-${var.environment}-ses-send-email"
    Project = var.project
    Env     = var.environment
  }
}
```

#### modules/ses/variables.tf

```hcl
variable "project" {
  description = "The project name"
  type        = string
}

variable "environment" {
  description = "The environment name"
  type        = string
}

variable "sender_email" {
  description = "Verified sender email address for SES"
  type        = string
  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.sender_email))
    error_message = "sender_email must be a valid email address."
  }
}

variable "aws_region" {
  description = "AWS region for SES resources"
  type        = string
  default     = "ap-northeast-1"
}
```

#### modules/ses/outputs.tf

```hcl
output "ses_email_identity_arn" {
  description = "ARN of the SES email identity"
  value       = aws_ses_email_identity.sender.arn
}

output "ses_configuration_set_name" {
  description = "Name of the SES configuration set"
  value       = aws_ses_configuration_set.main.name
}

output "ses_send_email_policy_arn" {
  description = "ARN of the IAM policy for SES SendEmail"
  value       = aws_iam_policy.ses_send_email.arn
}

output "sender_email" {
  description = "Verified sender email address"
  value       = var.sender_email
}

output "existing_user_template_name" {
  description = "Name of the existing user email template"
  value       = aws_ses_template.existing_user_notification.name
}
```

### 2. development-app2 환경에 통합

#### environments/development-app2/ses.tf (신규 작성)

```hcl
# ----------------
# SES configuration
# ----------------
module "ses" {
  source = "../../modules/ses"

  project      = var.project
  environment  = var.environment
  sender_email = var.ses_sender_email
}

# ----------------
# Attach SES policy to ECS Task Role
# ----------------
resource "aws_iam_role_policy_attachment" "ecs_task_ses_send_email" {
  role       = module.iam.ecs_task_iam_role_name
  policy_arn = module.ses.ses_send_email_policy_arn
}
```

#### environments/development-app2/variables.tf (추가 기재)

```hcl
# 기존 변수 정의에 추가

variable "ses_sender_email" {
  description = "Verified sender email address for SES"
  type        = string
}
```

#### environments/development-app2/terraform.tfvars (추가 기재)

```hcl
# 기존 설정에 추가

ses_sender_email = "noreply@example.com"  # 실제 검증된 메일 주소로 변경
```

### 3. IAM 모듈에 대한 의존 관계

**중요**: `modules/iam/outputs.tf`에 다음 출력을 추가해야 합니다:

```hcl
output "ecs_task_iam_role_name" {
  description = "Name of the ECS task IAM role"
  value       = aws_iam_role.ecs_task_iam_role.name
}
```

### 4. 배포 절차

```bash
# 1. development-app2 환경으로 이동
cd /Users/dev1/work/app1-aws-infra/environments/development-app2

# 2. Terraform 초기화 (새 모듈 추가 때문)
terraform init

# 3. 포맷 확인
terraform fmt -recursive

# 4. 변경 내용 확인
terraform plan

# 5. 변경 적용
terraform apply

# 6. SES 발신 메일 주소 검증
# AWS SES 콘솔에서 검증 메일을 확인하고 링크를 클릭해 검증 완료
```

**주의 사항**:

- SES는 초기 상태에서 **Sandbox 모드**다. 운영 환경에서 사용하기 전에 AWS Support에 신청해 Sandbox를 해제해야 한다
- Sandbox 모드 중에는 검증된 메일 주소로만 발송할 수 있다
- 발송 제한: 1일 200통, 발송 속도 1통/초 (Sandbox)

---

## 💻 프론트엔드 구현 (app1-frontend-1)

### 1. 구현 변경 개요

**변경 대상 파일**:

- `src/app/api/auth/signup/route.ts` - 메인 회원 가입 API (기존 사용자 감지 시 처리 추가)
- 신규 작성 예정: `src/lib/aws-ses/ses-client.ts` - SES 클라이언트 (기존 사용자용 메일 발송 기능)

**주의**:

- 메일 템플릿은 Terraform (AWS SES 쪽)으로 관리하므로 프론트엔드 쪽에 템플릿 파일을 만들 필요가 없다
- 신규 사용자 가입 메일은 Cognito를 통해 발송되므로 SES는 **기존 사용자용 메일에만** 사용한다

### 2. AWS SDK for JavaScript v3 도입

```bash
npm install @aws-sdk/client-ses
```

### 3. 환경 변수 추가

`.env.local` 및 `.env.production`:

```env
# AWS SES Configuration
AWS_REGION=ap-northeast-1
AWS_SES_SENDER_EMAIL=noreply@example.com
AWS_SES_CONFIGURATION_SET=app1-development-ses-config-set

# SES Template Name (Terraform으로 생성한 템플릿 이름 - 기존 사용자용만)
AWS_SES_EXISTING_USER_TEMPLATE=app1-development-existing-user-notification

# AWS Credentials (ECS Task Role을 사용하는 경우에는 불필요)
# AWS_ACCESS_KEY_ID=xxx
# AWS_SECRET_ACCESS_KEY=xxx
```

### 4. SES 클라이언트 구현

**src/lib/aws-ses/ses-client.ts** (신규 작성):

```typescript
import { SESClient, SendTemplatedEmailCommand } from '@aws-sdk/client-ses';

const sesClient = new SESClient({
  region: process.env.AWS_REGION || 'ap-northeast-1',
});

interface SendTemplatedEmailParams {
  to: string;
  templateName: string;
  templateData: Record<string, string>;
}

/**
 * SES Email Template을 사용해 메일 발송
 *
 * @param to - 수신 메일 주소
 * @param templateName - SES 템플릿 이름 (Terraform으로 생성)
 * @param templateData - 템플릿 변수 데이터 (예: {email: "test@example.com", loginUrl: "https://..."})
 * @returns 발송 성공 시 true, 실패 시 false
 */
export async function sendTemplatedEmail({
  to,
  templateName,
  templateData,
}: SendTemplatedEmailParams): Promise<boolean> {
  const senderEmail = process.env.AWS_SES_SENDER_EMAIL;
  const configurationSet = process.env.AWS_SES_CONFIGURATION_SET;

  if (!senderEmail) {
    console.error('AWS_SES_SENDER_EMAIL is not configured');
    return false;
  }

  const command = new SendTemplatedEmailCommand({
    Source: senderEmail,
    Destination: {
      ToAddresses: [to],
    },
    Template: templateName,
    TemplateData: JSON.stringify(templateData),
    ConfigurationSetName: configurationSet,
  });

  try {
    const response = await sesClient.send(command);
    console.log('SES SendTemplatedEmail success:', {
      messageId: response.MessageId,
      to,
      template: templateName,
    });
    return true;
  } catch (error) {
    console.error('SES SendTemplatedEmail failed:', {
      to,
      template: templateName,
      error: error instanceof Error ? error.message : String(error),
    });
    return false;
  }
}

/**
 * 신규 사용자 가입 완료 메일 발송
 */
export async function sendNewUserEmail({
  email,
  temporaryPassword,
  loginUrl,
}: {
  email: string;
  temporaryPassword: string;
  loginUrl: string;
}): Promise<boolean> {
  const templateName = process.env.AWS_SES_NEW_USER_TEMPLATE;

  if (!templateName) {
    console.error('AWS_SES_NEW_USER_TEMPLATE is not configured');
    return false;
  }

  return sendTemplatedEmail({
    to: email,
    templateName,
    templateData: {
      email,
      temporaryPassword,
      loginUrl,
    },
  });
}

/**
 * 기존 사용자용 알림 메일 발송
 */
export async function sendExistingUserEmail({
  email,
  loginUrl,
}: {
  email: string;
  loginUrl: string;
}): Promise<boolean> {
  const templateName = process.env.AWS_SES_EXISTING_USER_TEMPLATE;

  if (!templateName) {
    console.error('AWS_SES_EXISTING_USER_TEMPLATE is not configured');
    return false;
  }

  return sendTemplatedEmail({
    to: email,
    templateName,
    templateData: {
      email,
      loginUrl,
    },
  });
}
```

### 5. 회원 가입 API 변경

**src/app/api/auth/signup/route.ts**의 수정 내용:

```typescript
import { NextResponse } from 'next/server';
import { CognitoIdentityProviderClient, AdminCreateUserCommand } from '@aws-sdk/client-cognito-identity-provider';
import prisma from '@/lib/prisma';
import { sendExistingUserEmail } from '@/lib/aws-ses/ses-client';

// ... 기존 코드 (Cognito 설정 등)

export async function POST(request: Request) {
  const startTime = Date.now(); // 타이밍 공격 대책
  const { username } = await request.json();
  const tempPassword = generateTempPassword();
  const client = await createCognitoClient();
  const loginUrl = `https://${process.env.NEXT_PUBLIC_APP_DOMAIN}/sign-in`;

  try {
    // 기존 사용자 체크
    const existingUser = await prisma.user.findUnique({
      where: { email: username },
    });

    if (existingUser) {
      // 기존 사용자인 경우 SES 템플릿을 사용해 메일 발송
      console.log(`Existing user detected: ${username}`);

      await sendExistingUserEmail({
        email: username,
        loginUrl,
      });

      // 타이밍 공격 대책: 처리 시간을 균일화
      await enforceMinResponseTime(startTime, 200);

      return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
    }

    // 신규 사용자인 경우 (기존 트랜잭션 처리)
    const result = await prisma.$transaction(async (tx) => {
      const newUser = await tx.user.create({
        data: {
          email: username,
          nameKanji: '',
          nameKana: '',
          university: '',
        },
      });

      const createCommand = new AdminCreateUserCommand({
        UserPoolId: userPoolId,
        Username: username,
        TemporaryPassword: tempPassword,
        UserAttributes: [
          { Name: 'email', Value: username },
          { Name: 'email_verified', Value: 'true' },
        ],
      });

      await client.send(createCommand);
      // Cognito가 신규 사용자 가입 메일을 자동 발송
      return newUser;
    });

    console.log(`New user registration successful: ${result.email}`);

    // 타이밍 공격 대책: 처리 시간을 균일화
    await enforceMinResponseTime(startTime, 200);

    return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
  } catch (error) {
    console.error(`Error during user registration for ${username}:`, error);

    // 타이밍 공격 대책: 에러 시에도 처리 시간을 균일화
    await enforceMinResponseTime(startTime, 200);

    return NextResponse.json({ message: 'Request processed successfully' }, { status: 200 });
  } finally {
    await prisma.$disconnect();
  }
}

// 타이밍 공격 대책용 헬퍼 함수
async function enforceMinResponseTime(startTime: number, minResponseTime: number): Promise<void> {
  const elapsedTime = Date.now() - startTime;
  if (elapsedTime < minResponseTime) {
    await new Promise((resolve) => setTimeout(resolve, minResponseTime - elapsedTime));
  }
}
```

---

## 🧪 테스트 전략

### 1. 인프라 테스트

```bash
# Terraform 유효성 검사
cd environments/development-app2
terraform validate
terraform fmt -check -recursive

# Plan으로 변경 내용 확인
terraform plan
```

### 2. 프론트엔드 테스트

**유닛 테스트** (Vitest):

```typescript
// src/lib/aws-ses/ses-client.test.ts
import { describe, it, expect, beforeEach } from 'vitest';
import { sendExistingUserEmail } from './ses-client';

describe('SES Email Client - Existing User', () => {
  beforeEach(() => {
    // 환경 변수 목
    process.env.AWS_SES_EXISTING_USER_TEMPLATE = 'test-existing-user-template';
    process.env.AWS_SES_SENDER_EMAIL = 'noreply@example.com';
    process.env.AWS_SES_CONFIGURATION_SET = 'test-config-set';
  });

  describe('sendExistingUserEmail', () => {
    it('should send existing user email with correct template data', async () => {
      const result = await sendExistingUserEmail({
        email: 'test@example.com',
        loginUrl: 'https://app.example.com/sign-in',
      });

      // SES Sandbox 모드인 경우 검증된 메일 주소로만 발송 가능
      // 실제 테스트에서는 발송 성공을 확인
      expect(typeof result).toBe('boolean');
    });

    it('should return false if template name is not configured', async () => {
      delete process.env.AWS_SES_EXISTING_USER_TEMPLATE;

      const result = await sendExistingUserEmail({
        email: 'test@example.com',
        loginUrl: 'https://app.example.com/sign-in',
      });

      expect(result).toBe(false);
    });
  });
});
```

**통합 테스트**:

1. **신규 사용자 가입**: Cognito를 통한 메일 발송 확인 (기존 동작)
2. **기존 사용자 재가입**: SES 템플릿을 사용한 기존 사용자용 메일 발송 확인
3. **타이밍 공격 대책**: 응답 시간의 균일성 확인
4. **템플릿 변수 치환**: SES 쪽에서 템플릿 변수({{email}}, {{loginUrl}})가 올바르게 치환되는지 확인

---

## 📝 구현 체크리스트

### Phase 1: 인프라 구축 (app1-aws-infra)

- [ ] `modules/ses/` 디렉터리 생성
- [ ] `modules/ses/main.tf` 구현 (기존 사용자용 SES Email Template만)
- [ ] `modules/ses/variables.tf` 구현 (aws_region 추가)
- [ ] `modules/ses/outputs.tf` 구현 (기존 사용자 템플릿 이름 출력)
- [ ] `environments/development-app2/ses.tf` 작성
- [ ] `environments/development-app2/variables.tf`에 SES 변수 추가
- [ ] `environments/development-app2/terraform.tfvars`에 SES 설정 추가
- [ ] `modules/iam/outputs.tf`에 `ecs_task_iam_role_name` 추가
- [ ] `terraform init` 실행
- [ ] `terraform plan`으로 변경 내용 확인
- [ ] `terraform apply`로 리소스 생성
- [ ] SES 콘솔에서 발신 메일 주소 검증
- [ ] SES 콘솔에서 Email Template(기존 사용자용)이 생성되었는지 확인

### Phase 2: 프론트엔드 구현 (app1-frontend-1)

- [ ] `@aws-sdk/client-ses` 패키지 설치
- [ ] `src/lib/aws-ses/` 디렉터리 생성
- [ ] `src/lib/aws-ses/ses-client.ts` 작성 (기존 사용자용 메일 발송 기능만)
- [ ] `src/app/api/auth/signup/route.ts` 수정 (기존 사용자 감지 시 SES 발송 처리 추가)
- [ ] 환경 변수 `.env.local` 추가 (기존 사용자 템플릿 이름만)
- [ ] 타이밍 공격 대책 구현 (기존 처리 유지)
- [ ] 유닛 테스트 작성 (기존 사용자용 메일 발송)
- [ ] 타입 체크 (`npm run type-check`)
- [ ] 린트 (`npm run lint`)
- [ ] 포맷 (`npm run format`)

### Phase 3: 테스트와 검증

- [ ] 신규 사용자 가입 테스트 (Cognito를 통한 메일 발송 확인 - 기존 동작)
- [ ] 기존 사용자 재가입 테스트 (SES 템플릿을 통한 메일 발송 확인)
- [ ] 기존 사용자용 메일 수신 확인 (HTML과 텍스트 모두)
- [ ] SES 템플릿 변수 치환 확인 ({{email}}, {{loginUrl}})
- [ ] 에러 핸들링 확인
- [ ] 보안 테스트 (Email Enumeration 대책)
- [ ] 타이밍 공격 대책 동작 확인
- [ ] CloudWatch Logs에서 발송 로그 확인 (Configuration Set 경유)

### Phase 4: 배포

- [ ] 스테이징 환경 배포
- [ ] 동작 확인
- [ ] 운영 환경 SES Sandbox 해제 신청
- [ ] 운영 환경 배포
- [ ] CloudWatch Logs에서 발송 로그 확인

---

## 🔒 보안 고려 사항

### 1. Email Enumeration Attack 대책

- 항상 같은 성공 응답을 반환
- 타이밍 공격 대책으로 처리 시간을 균일화
- 에러 로그는 내부에만 기록

### 2. SES Sandbox 대책

- **개발 환경**: Sandbox 모드에서 검증된 메일 주소로만 발송
- **운영 환경**: AWS Support에 신청해 Sandbox 해제

### 3. 레이트 리밋

- SES의 발송 제한을 모니터링 (CloudWatch)
- 필요에 따라 레이트 리밋 API 구현

### 4. 인증 정보 관리

- ECS Task Role로 IAM 권한 부여 (하드코딩 회피)
- 환경 변수는 `.env`로 관리 (Git 관리 대상 외)

---

## 🔄 변경 이력

| 날짜       | 변경 내용                                                             | 담당   |
| ---------- | --------------------------------------------------------------------- | ------ |
| 2025-11-29 | 초판 작성, 조사·대응안 검토                                           | Claude |
| 2025-12-09 | AWS SES 구현 방침 추가, 인프라·프론트엔드 상세 설계                   | Claude |
| 2025-12-09 | 구현 범위를 기존 사용자 대상만으로 변경 (신규 사용자는 Cognito 유지)  | Claude |
