# 튜토리얼 종료 후 면접 동선 구현

작성일: 2025-01-16
담당자: 담당자C

## 📋 개요

튜토리얼 완료 후의 동선을 수정해, 종료 화면이 아니라 실전 면접 화면으로 전이시키는 구현.

## 🔍 조사 결과

### 현재의 동선 구조

#### 1. 일반 면접 시작 플로

```
[로그인/등록] 
    ↓
/interview-setup/enter-name (이름 입력)
    ↓
/interview-setup/config-check (설정 확인)
    ↓
/interview-setup/browser-check (브라우저 확인)
    ↓
/interview-setup/camera-check (카메라 확인)
    ↓
/interview-setup/mic-check (마이크 확인)
    ↓
/interview-setup/speaker-check (스피커 확인)
    ↓
/interview-setup/select-interviewer (면접관 선택)
    ↓ [면접 시작 버튼]
/interview/trial/[sessionId] (실전 면접 화면)
```

#### 2. 튜토리얼 모드

- **기동 조건**: 환경 변수 `NEXT_PUBLIC_IS_TUTORIAL_MODE=true`
- **UI 변경**: select-interviewer 화면의 버튼이 「튜토리얼 시작」으로 변경
- **전이 대상**: `/interview/tutorial/[sessionId]`

#### 3. 중요한 구현 상세

**기본 설정** (`src/types/interview-scene.ts`):
```typescript
export const INTERVIEW_URL_DEFAULT = '/interview/trial';
export const INTERVIEW_SCENE_DEFAULT = 'student';
```

**면접 URL 결정 로직** (`use-select-interviewer.hook.ts`):
- `useInterviewConfig` 훅에서 설정을 가져온다
- 기본값은 `/interview/trial`
- 새 세션 ID는 uuidv4()로 생성

**페이지 구조**:
- `/interview/trial/page.tsx`: 세션 ID를 생성해 리다이렉트
- `/interview/trial/[sessionId]/page.tsx`: 실제 면접 화면(InterviewScreen 사용)
- `/interview/tutorial/page.tsx`: 세션 ID를 생성해 리다이렉트
- `/interview/tutorial/[sessionId]/page.tsx`: 튜토리얼 화면(TutorialScreen 사용)

## 🔴 현재의 문제점

### 문제 코드(`tutorial-screen.tsx:497-504`)

```typescript
const handleInterviewClose = useCallback(() => {
  stopRecording();           // 녹화 정지
  stopUserVideoRecording();   // 사용자 녹화 정지
  
  const url = `${interviewEndUrl}/${sessionId}`;  // 종료 URL로
  logWithTime('url after interview', url);
  router.push(url);          // 리다이렉트
}, [stopRecording, stopUserVideoRecording, router, sessionId, interviewEndUrl]);
```

**문제**: 튜토리얼 완료 후 종료 화면(interviewEndUrl)으로 리다이렉트되어 버린다

## ✅ 구현 방침

### 수정 내용

1. **select-interviewer와 같은 로직을 채택**:
   - `select-interviewer`에서는 `useSelectInterviewer` 훅으로 `interviewURL`을 가져온다
   - `config.interviewUrl`에서 설정된 면접 URL을 사용
   - `router.push(interviewURL)`로 전이

2. **handleInterviewClose 함수 수정**:
```typescript
const handleInterviewClose = useCallback(() => {
  // 튜토리얼 완료 메시지
  console.log('튜토리얼 완료 - 본 면접으로 이동합니다');
  
  // select-interviewer와 같은 로직으로 설정된 면접 URL로 전이
  router.push(interviewUrl); // 설정에서 가져온 면접 URL
}, [router, interviewUrl]);
```

3. **면접 URL 취득 방법**:
   - `useInterviewConfig` 훅을 사용해 설정을 가져온다
   - 또는 `useSelectInterviewer` 훅과 같은 로직을 적용

### 구현의 근거

1. **기존 패턴과의 정합성**:
   - `select-interviewer` 화면과 같은 로직을 사용
   - 설정된 면접 URL을 존중(기본값: `/interview/trial`)
   - 일관성 있는 동선 설계

2. **설정 기반의 면접 URL**:
   - 환경이나 설정에 따라 면접 URL이 달라질 가능성
   - 하드코딩이 아니라 설정에서 가져온다

3. **녹화 처리 삭제**:
   - 담당자D가 별도로 삭제할 예정
   - 튜토리얼 녹화는 불필요

4. **사용자 정보 인계**:
   - Redis에 저장 완료(이름, 대학명, 선택 면접관)
   - 세션을 넘어가도 인계된다

## 📝 TODO

- [x] 현재 동선 조사
- [x] 면접 시작 플로 확인
- [x] 튜토리얼 시작 플로 확인
- [x] 조사 보고서 작성
- [ ] handleInterviewClose 함수 수정
- [ ] 테스트 실행과 동작 확인

## 🎯 기대 동작

1. 사용자가 튜토리얼을 완료
2. 「튜토리얼 완료」 메시지가 로그에 출력
3. 설정된 면접 URL(기본값: `/interview/trial`)로 전이
4. `/interview/trial/page.tsx`가 새 세션 ID를 생성해 리다이렉트
5. `/interview/trial/[새 세션 ID]`에서 실전 면접 화면이 표시된다

## ⚠️ 주의 사항

- 환경 변수 `NEXT_PUBLIC_IS_TUTORIAL_MODE` 설정에 의존하지 않는 구현
- 실전 면접으로의 전이는 항상 `/interview/trial`을 사용
- 에러 처리는 기존 패턴을 따른다