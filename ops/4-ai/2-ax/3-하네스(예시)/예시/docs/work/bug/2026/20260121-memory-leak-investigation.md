# 메모리 누수 조사(Detached WebGL / DOM)

## 개요

| 항목 | 내용 |
|------|------|
| 작성일 | 2026-01-21 |
| 갱신일 | 2026-01-21 |
| 우선순위 | **높음** |
| 영향 범위 | 면접 화면을 장시간 사용할 때의 메모리 증가 |
| 관련 조사 | [20260121-vrm-viewer-performance-investigation.md](./20260121-vrm-viewer-performance-investigation.md) |

---

## 현재 상태의 문제

### 측정 결과(performance_52, 53)

**면접을 2회 실행한 결과, Detached 객체가 두 배로 늘었다:**

| 객체 | 1회째 (Snapshot 11) | 2회째 (Snapshot 13) | 변화 |
|-------------|---------------------|---------------------|------|
| Snapshot 크기 | 425 MB | 508 MB | **+83 MB** |
| Detached WebGLProgram | x123 | x247 | **약 2배** |
| Detached `<div>` | x171 | x438 | **약 2.5배** |
| Detached WebGL2RenderingContext | x3 | x7 | **증가** |
| Detached `<video>` | x2 | x5 | **증가** |
| Detached `<input>` | x48 | x120 | **약 2.5배** |
| Detached WebGLShader | x114 | x164 | **증가** |
| Detached EventListener | x73 | x180 | **약 2.5배** |

**중요**: `dispose()` 로그는 출력되지만 리소스가 해제되지 않는다.

---

## 근본 원인 분석

### 원인 1: 매 프레임 임시 Canvas 생성(가장 중요)

**파일**: `src/components/shared/video-box/video-box.tsx` (347번째 줄 부근)

**문제 코드**:
```typescript
selfieSegmentation.onResults((results) => {
  // 매 프레임 새 canvas 요소를 생성
  const tempCanvas = document.createElement('canvas');  // ← 매 프레임 생성!
  tempCanvas.width = width;
  tempCanvas.height = height;
  const tempCtx = tempCanvas.getContext('2d');

  tempCtx.drawImage(results.image, 0, 0, width, height);
  // ...
  canvasCtx.drawImage(tempCanvas, 0, 0, width, height);
  // tempCanvas는 참조를 잃지만 메모리에 남는다
});
```

**영향**:
- 30fps × 초 수 = 매초 30개의 Canvas 요소가 메모리에 쌓인다
- 배경 블러가 켜져 있으면 계속 증가
- **이것이 Detached `<div>` 대폭 증가의 주원인**

---

### 원인 2: VrmAssetManager에 dispose() 메서드가 없다

**파일**: `src/services/vrm-viewer/vrm/vrm-asset-manager.ts`

**문제**:
```typescript
export class VrmAssetManager {
  // dispose() 메서드가 존재하지 않는다!

  public unloadVrm(): void {
    // unloadVrm은 있지만...
  }
}
```

**animation-manager.ts에서의 호출** (172-174번째 줄):
```typescript
// dispose 메서드가 없으므로 호출되지 않는다
if (this.vrmAssetManager && typeof (this.vrmAssetManager as any).dispose === 'function') {
  (this.vrmAssetManager as any).dispose();  // ← 호출되지 않는다
}
```

---

### 원인 3: LipSyncAnimation에 dispose() 메서드가 없다

**파일**: `src/services/vrm-viewer/animations/lip-sync-animation.ts`

**문제**:
```typescript
export class LipSyncAnimation {
  public readonly audio: AudioContext;
  public readonly analyser: AnalyserNode;
  public bufferSource: AudioBufferSourceNode | null = null;

  // dispose() 메서드가 없다!

  public stop() {
    this.isStpped = true;
    this.bufferSource?.stop();  // disconnect()가 없다!
  }
}
```

**영향**:
- AudioContext 내부의 그래프가 남는다
- `bufferSource`가 disconnect()되지 않은 채 쌓인다

---

### 원인 4: Windows 환경에서 EventListener 잔존

**파일**: `src/components/shared/video-box/video-box.tsx` (192-229번째 줄)

**문제 코드**:
```typescript
if (navigator.userAgent.includes('Windows')) {
  videoElement.addEventListener('loadedmetadata', async () => { /* ... */ }, { once: true });
  videoElement.addEventListener('canplay', () => { /* ... */ }, { once: true });
  videoElement.addEventListener('error', (e) => { /* ... */ }, { once: true });
  // 클린업 함수가 없다!
}
```

**영향**:
- `once: true`여도 srcObject를 교체할 때 리스너가 남을 가능성
- EventListener x73 → x180 증가의 원인

---

### 원인 5: AudioNode 매번 생성

**파일**: `src/components/shared/video-box/hook/use-voice-capture-and-recognition.ts` (50번째 줄 부근)

**문제 코드**:
```typescript
const source = audioContext.createMediaStreamSource(streamRef.current);
const analyser = audioContext.createAnalyser();
source.connect(analyser);
// getMicrophoneVolume()을 호출할 때마다 새로 생성
```

---

## 수정 계획

### Phase 1: 가장 중요한 수정(P0)

#### 1.1 video-box.tsx의 임시 Canvas 재사용

**수정 내용**:
```typescript
// Ref로 임시 Canvas를 보관
const tempCanvasRef = useRef<HTMLCanvasElement | null>(null);
const tempCtxRef = useRef<CanvasRenderingContext2D | null>(null);

selfieSegmentation.onResults((results) => {
  // 기존 Canvas를 재사용
  if (!tempCanvasRef.current) {
    tempCanvasRef.current = document.createElement('canvas');
  }
  const tempCanvas = tempCanvasRef.current;

  // 크기가 바뀔 때만 갱신
  if (tempCanvas.width !== width || tempCanvas.height !== height) {
    tempCanvas.width = width;
    tempCanvas.height = height;
    tempCtxRef.current = tempCanvas.getContext('2d');
  }

  const tempCtx = tempCtxRef.current;
  tempCtx.clearRect(0, 0, width, height);
  // ...
});

// 클린업
return () => {
  tempCanvasRef.current = null;
  tempCtxRef.current = null;
};
```

---

### Phase 2: VRM/Animation 수정(P1)

#### 2.1 VrmAssetManager에 dispose() 추가

**파일**: `src/services/vrm-viewer/vrm/vrm-asset-manager.ts`

```typescript
public dispose(): void {
  this.unloadVrm();
  // @ts-expect-error
  this.scene = null;
}
```

#### 2.2 LipSyncAnimation에 dispose() 추가

**파일**: `src/services/vrm-viewer/animations/lip-sync-animation.ts`

```typescript
public dispose(): void {
  this.stop();

  // AudioNode 연결 해제
  if (this.bufferSource) {
    try {
      this.bufferSource.disconnect();
    } catch {
      // 이미 연결이 끊긴 경우는 무시
    }
    this.bufferSource = null;
  }

  try {
    this.analyser.disconnect();
  } catch {
    // 이미 연결이 끊긴 경우는 무시
  }

  // 참조를 클리어
  this.expressionManager = undefined;
  this.currentLipSync = null;
}
```

---

### Phase 3: EventListener 수정(P2)

#### 3.1 Windows EventListener 클린업 추가

**파일**: `src/components/shared/video-box/video-box.tsx`

```typescript
useEffect(() => {
  // ...
  const handleLoadedMetadata = async () => { /* ... */ };
  const handleCanPlay = () => { /* ... */ };
  const handleError = (e: Event) => { /* ... */ };

  if (navigator.userAgent.includes('Windows')) {
    videoElement.addEventListener('loadedmetadata', handleLoadedMetadata, { once: true });
    videoElement.addEventListener('canplay', handleCanPlay, { once: true });
    videoElement.addEventListener('error', handleError, { once: true });
  }

  return () => {
    // 클린업 추가
    videoElement.removeEventListener('loadedmetadata', handleLoadedMetadata);
    videoElement.removeEventListener('canplay', handleCanPlay);
    videoElement.removeEventListener('error', handleError);
  };
}, [/* deps */]);
```

---

## 검증 방법

### 검증 절차

1. 수정 전 기준선 측정
   - 면접 화면 열기 → Heap Snapshot 1
   - 1회째 면접 완료 → Heap Snapshot 2
   - 2회째 면접 완료 → Heap Snapshot 3
   - Detached 객체 수를 기록

2. 수정 적용 후 측정
   - 같은 절차로 Heap Snapshot 취득
   - Detached 객체 수를 비교

### 성공 기준

| 지표 | 수정 전 | 목표 |
|------|--------|------|
| Detached `<div>` 증가율 | 2.5배/세션 | 1.1배 이하 |
| Detached WebGLProgram 증가율 | 2배/세션 | 1.1배 이하 |
| Snapshot 크기 증가 | +83 MB/세션 | +10 MB 이하 |

---

## 근거 자료

| 파일 | 내용 |
|----------|------|
| performance_52.png | 1회째 면접 후 Detached 목록 |
| performance_53.png | 2회째 면접 후 Detached 목록(두 배 증가 확인) |
| performance_24-26.png | 초기 조사 시 Detached 상세 |

---

## 수정 대상 파일 목록

| 파일 | 수정 내용 | 우선순위 |
|----------|----------|--------|
| `src/components/shared/video-box/video-box.tsx` | 임시 Canvas 재사용, EventListener 클린업 | P0/P2 |
| `src/services/vrm-viewer/vrm/vrm-asset-manager.ts` | dispose() 메서드 추가 | P1 |
| `src/services/vrm-viewer/animations/lip-sync-animation.ts` | dispose() 메서드 추가 | P1 |
| `src/services/vrm-viewer/animations/blink-animation.ts` | dispose() 메서드 추가(구현 완료 확인) | P1 |
| `src/services/vrm-viewer/animations/breath-animation.ts` | dispose() 메서드 추가(구현 완료 확인) | P1 |
| `src/services/vrm-viewer/animations/nod-animation.ts` | dispose() 메서드 추가(구현 완료 확인) | P1 |
| `src/services/vrm-viewer/animations/expression-animation.ts` | dispose() 메서드 추가(구현 완료 확인) | P1 |
| `src/services/vrm-viewer/animations/auto-look-at.ts` | dispose() 메서드 추가(구현 완료 확인) | P1 |

---

## 비고

- PR #2647에서 일부 애니메이션 클래스에 dispose()가 추가됨
- 다만 dispose()가 호출되지 않는 문제는 별도로 조사 중
- video-box.tsx의 임시 Canvas 문제가 가장 큰 요인으로 추정(수정 우선순위 최상)
