# 아바타 이름의 기업별 커스터마이즈 기능 - 설계서

작성일: 2026-01-10

## 개요

아바타 이름(현재: 스즈키 하나 / 다카하시 켄)을 기업별로 커스터마이즈할 수 있는 기능을 구현한다.

### 배경

- 기업에서 아바타 이름 커스터마이즈 요청이 있음
- 현재는 모든 기업에서 같은 이름(스즈키 하나/다카하시 켄)을 사용 중
- 음성 파일에도 이름이 녹음되어 있으므로 음성과 표시 이름의 정합성을 맞춰야 함

### 첫 대응 기업

- **기업 코드**: `company39`
- **여성 아바타 이름**: 아오이 하나코
- **남성 아바타 이름**: 아오이 타로

---

## 현황 분석

### 아바타 이름 정의 위치

**파일**: `src/types/interviewers.ts`

```typescript
export const INTERVIEWERS: { [key: string]: Interviewer } = {
  '1': { name: '스즈키 하나', ... },  // 여성
  '2': { name: '다카하시 켄', ... },  // 남성
  // ... ID 3-7도 동일
};
```

### 이름이 사용되는 위치

| 위치           | 파일                            | 용도                        |
| -------------- | ------------------------------- | --------------------------- |
| 선택 화면      | `select-interviewer.tsx`        | 페르소나 선택 시 이름 표시  |
| 채팅 기록      | `use-interview-history.hook.ts` | 발언자 이름으로 표시        |
| 인사말         | `interviewers.ts`               | `greetingText` 안에 삽입    |
| 튜토리얼       | `interviewers.ts`               | `tutorialGreetingText`      |

### 영향 범위(약 20개 파일)

#### 면접 화면 계열(use-interview-history.hook.ts)

- `src/components/contents/interview-screen/hooks/use-interview-history.hook.ts:63`
- `src/components/contents/v2/interview-screen/hooks/use-interview-history.hook.ts:63`
- `src/components/contents/v3/interview-screen/hooks/use-interview-history.hook.ts:63`
- `src/components/contents/interview-screen-mobile/hooks/use-interview-history.hook.ts:63`
- `src/components/contents/tutorial-screen/hooks/use-interview-history.hook.ts:63`
- `src/components/contents/presentation-screen/hooks/use-interview-history.hook.ts:63`

#### 선택 화면

- `src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx:143`

#### 피드백 리포트 계열

- `src/components/contents/feedback-report/feedback-report.tsx:35`
- `src/components/contents/feedback-report/mobile/feedback-report-mobile.tsx:32`
- `src/components/contents/feedback-custom-report/company28/feedback-custom-report-company28.tsx:38`
- `src/components/contents/feedback-custom-report/company11/feedback-custom-report-company11.tsx:34`
- `src/components/contents/feedback-custom-report/company7/feedback-custom-report-company7.tsx:34`
- `src/components/features/service1/transcript/transcript.tsx:29`

#### 가상 인간 뷰어

- `src/components/features/engine1-viewer/engine1-viewer.tsx:91`
- `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:73`

#### 공통 컴포넌트

- `src/components/shared/interviewer-item/interviewer-item.tsx:18`

#### 타입 정의

- `src/types/interviewers.ts:142` (getCustomGreetingText 내)
- `src/types/interviewers.ts:155` (getBaseAudioPath 내)

### 음성 데이터에 대한 영향

- **고정 음성 파일**: `greeting.wav`에는 이름이 녹음되어 있음
- **기존 커스텀**: `/audios/custom/{companyCode}/audios/{gender}/` 패턴이 존재
- **company28**: 이미 커스텀 음성 파일이 배치되어 있음

### 백엔드(app1-ai-backend)에 대한 영향

#### 이름이 정의된 위치

| 파일                                         | 행   | 내용                                                          |
| -------------------------------------------- | ---- | ------------------------------------------------------------- |
| `app/services/virtual_human_service/main.py` | L267 | `interviewer_name: Optional[str] = "스즈키 하나"` (기본값)  |
| `cli/local/start_dialogue/main.py`           | L92  | `interviewer_name = args.interviewer_name or "스즈키 하나"` |

#### 데이터 흐름

```
프런트엔드
  ↓ API request (interviewerId: "1", interviewerName: "스즈키 하나")
interview_response.py (InterviewRequestModel.interviewerName)
  ↓
DialogueManager (self.interviewer_name = interviewer_name)
  ↓
VirtualHumanService (프롬프트 템플릿에서 사용)
  ↓
LLM 응답 생성
```

#### 중요 포인트

- **프런트에서 `interviewerName`을 API로 전송** → 프런트 측 변경으로 대응 가능
- 백엔드의 기본값 `"스즈키 하나"`는 프런트에서 이름을 보내지 않을 때의 fallback
- **리팩터링 시점에는 백엔드 변경 불필요**(프런트에서 같은 이름을 보내므로)
- **company39 설정을 추가하면 프런트에서 커스텀 이름이 전송됨** → 백엔드 변경 불필요

#### 프런트 측 전송 위치

`src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`:

```typescript
const interviewer = getInterviewer(selectedInterviewerId); // ← 여기를 수정
const interviewerName = interviewer?.name;
// ...
interviewerName: interviewerName; // ← 백엔드로 전송
```

`getInterviewer(selectedInterviewerId, companyCode)`로 변경하면 커스텀 이름이 백엔드에도 자동으로 전송된다.

---

## 설계 방침

### 설정 방법 옵션 비교

| 항목                   | Option A: 코드 변경  | Option B: DB 관리 | Option C: 하이브리드  |
| ---------------------- | -------------------- | ---------------- | ---------------------- |
| 구현 비용              | 낮음                 | 높음             | 높음                   |
| 운용 비용              | 중간(배포 필요)      | 낮음             | 중간                   |
| 기존 패턴과의 정합성   | 높음                 | 낮음             | 중간                   |
| 음성 파일과의 동기화   | 높음                 | 낮음             | 낮음                   |
| 향후 확장성            | 중간                 | 높음             | 높음                   |

### 채택안: Option A(코드 변경으로 대응)

#### 선정 이유

1. **기존 패턴과의 정합성**: `CUSTOM_COMPANY_GREETINGS`와 같은 접근 방식
2. **음성 파일과의 동기화**: Speech Studio에서 음성 생성 → 코드 변경을 동시에 할 수 있음
3. **특정 1개사부터 시작**: 파일럿 도입에는 단순한 구현이 적절
4. **낮은 리스크**: 기존 코드에 대한 영향이 최소

#### 운용 흐름

```
1. 기업에서 커스텀 이름 요청을 받음
2. Speech Studio에서 새 이름의 음성 생성
3. /audios/custom/{companyCode}/audios/{gender}/에 음성 파일 배치
4. CUSTOM_COMPANY_INTERVIEWERS에 이름 추가
5. CUSTOM_COMPANIES_CONFIG의 interview-audio를 true로 설정
6. 배포
```

---

## 상세 설계

### 변경 대상 파일

#### 1. `src/types/interviewers.ts`

**추가할 상수**:

```typescript
// 기업별 커스텀 아바타 이름 정의
export const CUSTOM_COMPANY_INTERVIEWERS: Record<string, Partial<Record<string, { name: string }>>> = {
  company39: {
    '1': { name: '아오이 하나코' }, // 여성
    '2': { name: '아오이 타로' }, // 남성
  },
};
```

**변경할 함수**:

```typescript
// getInterviewer를 확장해 companyCode를 받음
export const getInterviewer = (interviewerId: string, companyCode?: string): Interviewer | undefined => {
  const baseInterviewer = INTERVIEWERS[interviewerId];
  if (!baseInterviewer) return undefined;

  // 커스텀 이름이 있으면 덮어씀
  if (companyCode && CUSTOM_COMPANY_INTERVIEWERS[companyCode]?.[interviewerId]) {
    return {
      ...baseInterviewer,
      name: CUSTOM_COMPANY_INTERVIEWERS[companyCode][interviewerId]!.name,
    };
  }

  return baseInterviewer;
};
```

**getCustomGreetingText 수정**:

```typescript
export const getCustomGreetingText = (interviewerId: string, companyCode?: string): string => {
  const interviewer = getInterviewer(interviewerId, companyCode); // companyCode를 전달
  if (!interviewer) return '';

  if (companyCode && CUSTOM_COMPANY_GREETINGS[companyCode]) {
    return CUSTOM_COMPANY_GREETINGS[companyCode].replace('{name}', interviewer.name);
  }

  return interviewer.greetingText;
};
```

#### 2. `src/utils/company-custom-helper.ts`

`CUSTOM_COMPANIES_CONFIG`에 기업 추가:

```typescript
company39: {
  'feedback-report': false,
  'company-report': false,
  'interview-results': false,
  'interview-audio': true,  // 커스텀 음성 사용
  'disable-submission': false,
  'chat-sidebar': true,
  tutorial: false,
},
```

### 음성 파일 배치

```
public/audios/custom/company39/audios/
├── female/
│   ├── greeting.wav          # 커스텀 이름을 포함한 인사 음성
│   ├── greeting-tutorial.wav # 튜토리얼용 인사 음성
│   ├── continue1.wav         # (기존과 같아도 OK)
│   ├── continue2.wav
│   ├── fillers1.wav
│   ├── fillers2.wav
│   └── fillers3.wav
└── male/
    └── (위와 같음)
```

---

## 구현 계획

### PR 분할

| PR      | 내용                               | 브랜치명                                 |
| ------- | ---------------------------------- | ---------------------------------------- |
| **PR1** | 문서 작성                          | `docs/custom-interviewer-name-design`    |
| **PR2** | 운용 절차서 작성                   | `docs/custom-interviewer-name-operation` |
| **PR3** | 커스터마이즈 기반 리팩터링         | `refactor/custom-interviewer-name-base`  |
| **PR4** | company39용 설정값 추가          | `feature/company39-custom-interviewer-name`    |

### PR3과 PR4의 분리 포인트

**PR3(리팩터링)의 목적**:

- `getInterviewer()`에 `companyCode` 인수 추가
- `CUSTOM_COMPANY_INTERVIEWERS`를 빈 객체 `{}`로 추가
- 모든 사용 위치에서 `companyCode`를 전달하도록 수정
- **기존 동작과 완전히 동일함을 보장**

**PR4(company39 설정 추가)의 목적**:

- `CUSTOM_COMPANY_INTERVIEWERS`에 company39 설정 추가
- `CUSTOM_COMPANIES_CONFIG`에 company39 추가
- 음성 파일 배치

### 테스트·검증

- [ ] `npm run type-check` - 타입 에러가 없을 것
- [ ] `npm run lint` - 린트 에러가 없을 것
- [ ] `npm run test` - 테스트가 통과할 것
- [ ] 개발 환경에서 동작 확인(기본 이름·커스텀 이름)

---

## 향후 확장 가능성

- 기업 수가 늘어나면 Option B(DB 관리)로의 이행 검토
- 관리 화면에서의 설정 기능은 향후 개선 과제로 계획 가능
- 현시점에서는 운용 흐름(Speech Studio → 코드 변경 → 배포)으로 대응
