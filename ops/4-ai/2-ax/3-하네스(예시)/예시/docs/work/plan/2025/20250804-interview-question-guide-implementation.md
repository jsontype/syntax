# 면접 질문 항목 커스터마이즈 기능 구현 계획

## 구현 개요

interview-sidebar에 표시되는 질문 항목(items)만 외부 API에서 가져와 커스터마이즈하는 기능의 구현 계획.

## Phase별 구현 계획

### Phase 1: 커스텀 질문 항목 조회 훅 구현 🔄

#### 1.1 훅 작성

**파일**: `src/components/contents/interview-screen/hooks/use-custom-question-items.hook.ts`

```typescript
export const useCustomQuestionItems = (company: string | null) => {
  const [items, setItems] = useState<string[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // 외부 API 호출: GET {API_BASE_URL}/interview-questions/custom/${company}
  // 에러 핸들링·새니타이제이션 처리
  
  return { items, isLoading, error };
};
```

#### 1.2 외부 API 사양

**엔드포인트**: `GET {AI_API_BASE_URL}/interview-questions/custom/{company}`
**응답**: `{ "items": ["항목1", "항목2", "항목3"] }`
**환경 변수**: `NEXT_PUBLIC_AI_API_BASE_URL`

### Phase 2: InterviewScreen 통합 구현 🔄

#### 2.1 InterviewScreen 통합

**대상 파일**: `src/components/contents/interview-screen/interview-screen.tsx`

**변경 위치**:
1. **훅 추가**
   ```typescript
   import { useCustomQuestionItems } from './hooks/use-custom-question-items.hook';
   
   // sceneType="custom"인 경우에만 API 호출
   const customQuestionItems = useCustomQuestionItems(
     sceneType === 'custom' ? promptVersion : null
   );
   ```

2. **InterviewSidebar에 props 추가**
   ```typescript
   <InterviewSidebar
     // 기존 props...
     customQuestionItems={customQuestionItems.items}
   />
   ```

#### 2.2 Props 타입 정의 추가

**대상 파일**: `src/components/features/interview-sidebar/interview-sidebar.tsx`

```typescript
type Props = {
  // 기존 props...
  customQuestionItems?: string[];  // 신규 추가
};
```

### Phase 3: InterviewSidebar 통합 🔄

#### 3.1 interview-sidebar.tsx 통합

**대상 파일**: `src/components/features/interview-sidebar/interview-sidebar.tsx`

**변경 위치**:
1. **Props 타입 정의에 추가** (line 17-24)
   ```typescript
   type Props = {
     InterviewHistory: InterviewHistory;
     setInputUserMessage: React.Dispatch<React.SetStateAction<string>>;
     canUserRespond: boolean;
     onClickToggleSidebar?: () => void;
     language: InterviewLanguageType;
     customQuestionItems?: string[];  // 신규 추가
   };
   ```

2. **질문 가이드 조회 로직 변경** (line 38-39)
   ```typescript
   const { interviewScene } = useSelectInterviewer();
   
   // 커스텀 항목이 있으면 기존 structure와 조합
   const questionGuide = customQuestionItems
     ? { 
         ...INTERVIEW_QUESTIONS[language][interviewScene], 
         items: customQuestionItems,
         duration: `면접 시간은 약 ${customQuestionItems.length * 5}분입니다.`  // 동적 계산
       }
     : INTERVIEW_QUESTIONS[language][interviewScene];
   ```

#### 3.2 interview-sidebar-plain.tsx 통합

**대상 파일**: `src/components/features/interview-sidebar-plain/interview-sidebar-plain.tsx`

- [ ] 마찬가지로 Props 추가·로직 변경 구현

### Phase 4: 테스트 구현 🔄

#### 4.1 단위 테스트

**파일**: `src/components/contents/interview-screen/hooks/use-custom-question-items.hook.test.ts`
```typescript
describe('useCustomQuestionItems', () => {
  test('company가 null인 경우 빈 배열이 반환될 것', () => { ... });
  test('API 호출 성공 시 항목 배열이 반환될 것', () => { ... });
  test('API 호출 실패 시 빈 배열이 반환될 것', () => { ... });
  test('잘못된 응답 시 빈 배열이 반환될 것', () => { ... });
});
```

#### 4.2 통합 테스트

- [ ] sceneType="custom"에서 커스텀 항목이 표시될 것
- [ ] 기존 면접 유형에서 기본 항목이 표시될 것
- [ ] 모바일 버전(sidebar-plain)의 동작 확인

### Phase 5: 외부 API 연동 테스트 🔄

#### 5.1 API 연동 확인

- [ ] 외부 API(app1-ai-backend) 엔드포인트 확인
- [ ] 환경 변수 `NEXT_PUBLIC_AI_API_BASE_URL` 설정
- [ ] 응답 형식 확인: `{ "items": ["항목1", "항목2"] }`
- [ ] 에러 핸들링 동작 확인

## 구현 시 주의점

### 1. 기존 패턴 답습

- `use-interview-config.ts`와 같은 우선순위 로직 구현
- 에러 핸들링 패턴 통일
- TypeScript 타입 정의의 일관성

### 2. 하위 호환성 확보

- 신규 필드는 Optional(nullable)
- 설정이 없으면 기존 `INTERVIEW_QUESTIONS` 사용
- 기존 사이드바 표시 플로우에 대한 영향 최소화

### 3. 보안 대책

- JSON 파싱 시의 에러 핸들링
- 가이드 텍스트의 새니타이제이션
- 최대 글자 수·배열 요소 수 제한 구현

### 4. 성능 고려

- 질문 가이드 조회는 면접 화면 표시 시에만
- JSON 파싱 처리 최적화
- 불필요한 API 호출 피하기

## 검증 항목

### 기능 검증
- [ ] 커스텀 질문 가이드가 정상적으로 표시된다
- [ ] JSON 배열 파싱이 정상 동작한다
- [ ] 설정이 없으면 기본 가이드가 표시된다
- [ ] 면접 유형 전환 시 동작 확인
- [ ] 모바일 버전의 표시 확인

### 품질 검증
- [ ] TypeScript 타입 에러 없음
- [ ] ESLint 에러 없음
- [ ] 단위 테스트 전체 통과
- [ ] 기존 테스트에 영향 없음

### 성능 검증
- [ ] 사이드바 표시 시간의 큰 지연 없음
- [ ] 메모리 누수 없음
- [ ] 불필요한 네트워크 통신 없음

## 리스크·대책

### 리스크 1: 기존 사이드바 기능에 대한 영향
- **대책**: 기존의 기본 동작을 완전히 유지
- **검증**: 설정이 없는 구인에서 기존과 같은 동작 확인

### 리스크 2: JSON 파싱 에러
- **대책**: 예외 처리와 폴백 구현
- **검증**: 잘못된 JSON으로 동작 확인

### 리스크 3: 데이터베이스 마이그레이션
- **대책**: nullable 필드로 단계적 이행
- **검증**: 운영 환경에서의 신중한 적용

## 완료 기준

- [ ] 전체 Phase의 TODO 완료
- [ ] 단위 테스트·통합 테스트 전체 통과
- [ ] 타입 체크·린트 전체 통과
- [ ] 기존 기능에 대한 영향 확인 완료
- [ ] QA 데이터로 동작 확인 완료

## 진척 관리

| Phase | 상태 | 완료 예정 | 비고 |
|-------|------|----------|------|
| Phase 1: DB·API 기반 | 🔄 Pending | - | 스키마 설계 완료 |
| Phase 2: 로직 구현 | 🔄 Pending | - | |
| Phase 3: UI 통합 | 🔄 Pending | - | |
| Phase 4: 테스트 | 🔄 Pending | - | |
| Phase 5: QA 데이터 | 🔄 Pending | - | |

---

**비고**: 각 Phase는 순차적으로 구현하고 단계적으로 동작을 확인한다. 기존 기능에 대한 영향을 최소화하기 위해 하위 호환성을 최우선으로 한다.