# 면접 종료 시 동영상 Chunk 덮어쓰기 문제 수정 방침

## 📋 문제 개요

### 현상
- 10초 단위의 동영상 chunk가 면접 종료 시 덮어써진다
- 예: 001, 002, 003(ver1, ver2)처럼 되어 ver1이 빠진 동영상이 된다
- 끝에서 두 번째 chunk가 면접 종료 시 만들어지는 chunk로 덮어써진다

### 근본 원인
면접 종료 시의 처리 타이밍 문제:

1. **평상시 chunk 생성 흐름:**
   ```
   녹화 시작(fileIndex=0) → 10초 후 stop → onstop(fileIndex=1) → chunk upload
   ```

2. **면접 종료 시의 문제 흐름:**
   ```
   면접 종료 → stopRecording() → MediaRecorder 중지
   → chunk upload(이전 fileIndex) → onstop(fileIndex 증가) 
   ```

### 구체적인 예시 시나리오
```
00-10초: chunk-000.webm (fileIndex=0→1)
10-20초: chunk-001.webm (fileIndex=1→2)  
20-30초: chunk-002.webm (fileIndex=2→3)
30-35초: [면접 종료]
         └── chunk-002.webm으로 덮어쓰기 ❌ (fileIndex=2 그대로)
         └── 그 후 fileIndex=3으로 증가(사용되지 않음)
```

## 🔍 코드 분석

### 관련 파일
- `src/components/contents/interview-screen/interview-screen.tsx`
- `src/components/contents/interview-screen/hooks/use-screen-recording.hook.ts`
- `src/components/contents/interview-screen/hooks/use-user-video-recording.hook.ts`
- `src/components/contents/interview-screen/hooks/use-upload-video-chunk.hook.ts`

### 문제 지점
#### useScreenRecording.hook.ts
```typescript
// 문제: 면접 종료 시의 stopRecording()에서 fileIndex가 미리 증가하지 않음
mediaRecorder.onstop = () => {
  fileIndexRef.current += 1;  // ← 이 증가 타이밍이 늦음
};

const stopRecording = useCallback(() => {
  // MediaRecorder 중지 → chunks state 갱신 → upload 실행
  // 이 시점에는 아직 fileIndex가 이전 값
});
```

#### interview-screen.tsx
```typescript
// 면접 종료 처리
const handleInterviewClose = useCallback(() => {
  requestFeedbackAnalytics();
  stopRecording();        // ← 여기서 fileIndex 증가가 필요
  stopUserVideoRecording(); // ← 여기서 fileIndex 증가가 필요
  
  const url = `${baseInterviewEndUrl}/${sessionId}`;
  router.push(url);
}, [requestFeedbackAnalytics, stopRecording, stopUserVideoRecording, router, sessionId]);

// chunk upload 처리
useEffect(() => {
  if (chunks.length > 0 && !isRecordingDisabled) {
    const blob = new Blob(chunks, { type: 'video/webm' });
    upload(blob, userId, sessionId, fileIndex, 'chunk-screen-movie'); // ← 이전 fileIndex 사용
    cleanup();
  }
}, [userId, sessionId, chunks, upload, fileIndex, cleanup, isRecordingDisabled]);
```

## 🛠️ 수정 방침

### Option A: 훅 안에서 fileIndex를 미리 증가(권장)
**영향 범위:** 최소한  
**안전성:** 높음

```typescript
// use-screen-recording.hook.ts, use-user-video-recording.hook.ts
const stopRecording = useCallback(() => {
  return new Promise<void>((resolve) => {
    if (mediaRecorderRef.current && mediaRecorderRef.current.state === 'recording') {
      // 🔧 수정: 면접 종료 시 fileIndex를 미리 증가
      fileIndexRef.current += 1;
      
      mediaRecorderRef.current.onstop = () => {
        setIsRecording(false);
        // fileIndex 증가는 이미 완료됨
      };
      mediaRecorderRef.current.stop();
    }
    // ... 기존 처리
  });
}, []);
```

### Option B: interview-screen.tsx 쪽에서 제어
**영향 범위:** 중간  
**안전성:** 중간

```typescript
// interview-screen.tsx
const handleInterviewClose = useCallback(() => {
  requestFeedbackAnalytics();
  
  // 🔧 수정: 중지 전에 fileIndex 증가를 지시
  forceIncrementFileIndex(); // 새 메서드
  stopRecording();
  stopUserVideoRecording();
  
  const url = `${baseInterviewEndUrl}/${sessionId}`;
  router.push(url);
}, []);
```

### Option C: 업로드 시 fileIndex 보정
**영향 범위:** 큼  
**안전성:** 낮음(복잡해짐)

## 📝 구현 계획

### Phase 1: Option A(권장안) 구현
- [ ] `use-screen-recording.hook.ts` 수정
  - [ ] `stopRecording()` 안에서 fileIndex를 미리 증가
  - [ ] `onstop` 핸들러의 중복 증가를 방지
- [ ] `use-user-video-recording.hook.ts` 수정
  - [ ] 같은 fileIndex 사전 증가 로직 구현
- [ ] 테스트 구현
  - [ ] 단위 테스트: fileIndex가 올바르게 증가하는지 확인
  - [ ] 통합 테스트: 면접 종료 시나리오 검증

### Phase 2: 검증·개선
- [ ] 동작 확인
  - [ ] 평상시 chunk 생성이 정상 동작
  - [ ] 면접 종료 시 chunk 번호 중복이 해소
  - [ ] 동영상 합성 처리의 정상 동작 확인
- [ ] 오류 처리 강화
- [ ] 로그 출력 개선

### Phase 3: 품질 관리
- [ ] 코드 리뷰
- [ ] TypeScript 타입 체크
- [ ] ESLint 체크
- [ ] 포맷 적용

## ⚠️ 주의점

### 구현 시 고려 사항
1. **평상시 chunk 생성에 영향을 주지 않을 것**
   - 10초 간격 chunk 생성에서 이중 증가 방지
2. **두 녹화(화면·사용자 영상) 모두에서 일관성 유지**
   - screen recording과 user video recording의 동기화
3. **예외 처리**
   - MediaRecorder 상태 체크
   - 녹화 비활성화 시의 동작 확인

### 기존 기능에 대한 영향
- **합성 처리**: chunk 번호의 연속성 확보
- **업로드 처리**: 파일명의 고유성 유지
- **디버그 기능**: 로그 출력의 정합성

## 🎯 기대 효과

### 수정 후의 정상 흐름
```
00-10초: chunk-000.webm (fileIndex=0→1)
10-20초: chunk-001.webm (fileIndex=1→2)  
20-30초: chunk-002.webm (fileIndex=2→3)
30-35초: [면접 종료]
         └── fileIndex 사전 증가(3→4)
         └── chunk-003.webm 정상 생성 ✅
```

### 품질 향상
- chunk 번호 중복 해소
- 동영상 합성 처리의 신뢰성 향상
- 디버깅 시 추적 가능성 개선

---

**작성일:** 2025-07-31  
**대상 버전:** app1-frontend v1.0  
**관련 Issue:** TBD