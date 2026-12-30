# WebGL·Three.js 모바일 최적화 구현 계획

작성일: 2025-08-17  
작성자: Claude Code

## 📋 개요

스마트폰 대응을 하면서 WebGL·Three.js 최적화가 필요하다. 면접을 한동안 계속하면 단말이 발열하거나 처리 지연이 생겨 면접을 진행할 수 없게 되는 문제에 대처한다.

## 🔍 조사 결과

### 성능 병목

1. **LipSyncAnimation(최고 부하)**
   - 매 프레임 2048샘플의 음성 데이터 처리
   - 60FPS에서 초당 약 122,880회의 계산
   - 시그모이드 함수를 포함한 복잡한 계산

2. **BreathAnimation(중간 부하)**
   - 매 프레임 4-6회의 Math.sin() 계산
   - 2개 본(spine, head)의 회전 업데이트
   - 말하는/듣는 상태에 따라 다른 계산 경로

3. **WebGLRenderer 설정**
   - antialias: true에 의한 추가 렌더링 부하
   - devicePixelRatio에 의한 고해상도 렌더링
   - frustumCulled: false에 의한 최적화 무효화

4. **기타 요인**
   - 여러 애니메이션의 동시 실행
   - VRM 모델의 복잡성
   - 메모리 누수 가능성(dispose 처리의 불완전함)

## 🎯 최적화 안(우선순위 순)

### Phase 1: 즉효성 높은 최적화(1주)

#### 1.1 디바이스 감지와 렌더링 품질의 동적 조정 ⭐⭐⭐⭐⭐
**효과: 높음** / **구현 난이도: 낮음**

```typescript
// 스마트폰 감지 시 설정 조정
const isMobile = /iPhone|iPad|Android/i.test(navigator.userAgent);
const pixelRatio = isMobile ? Math.min(window.devicePixelRatio, 2) : window.devicePixelRatio;
renderer.setPixelRatio(pixelRatio);

const renderer = new WebGLRenderer({
  canvas: canvas,
  alpha: true,
  antialias: !isMobile,
  powerPreference: 'high-performance'
});
```

- [x] 디바이스 감지 유틸리티 작성(기존 `device-detection.ts` 활용)
- [x] 렌더러 설정의 조건 분기 구현(`use-scene-renderer.hook.ts`에 구현)
- [ ] 테스트(iOS/Android)

**구현 상황(2025-08-17):**
- `src/utils/device-detection.ts`의 `isMobile()` 함수 사용
- `src/components/shared/vrm-viewer/hooks/render/use-scene-renderer.hook.ts`에서 모바일일 때 antialias 비활성화 구현
- PR 생성 완료: https://github.com/company1/app1-frontend/pull/1041

#### 1.2 LipSyncAnimation의 샘플링 레이트 감축 ⭐⭐⭐⭐⭐
**효과: 높음** / **구현 난이도: 낮음**

```typescript
// 현재: 매 프레임 2048샘플
// 개선: 256샘플(8분의 1), 2프레임마다
private frameCounter = 0;
update(delta: number) {
  this.frameCounter++;
  if (this.frameCounter % 2 !== 0) return; // 프레임 스킵
  
  const dataArray = new Uint8Array(256); // 2048 → 256
  this.analyser.getByteTimeDomainData(dataArray);
  // 이하 처리도 조정
}
```

- [ ] 샘플링 레이트 감축 구현
- [ ] 프레임 스킵 로직 추가
- [ ] 음성 동기화 품질 테스트

### Phase 2: 중기 최적화(2주)

#### 2.1 BreathAnimation 계산 최적화 ⭐⭐⭐⭐
**효과: 중간** / **구현 난이도: 중간**

```typescript
// 삼각함수를 룩업 테이블로 전환
private sinLookupTable: Float32Array;
private initializeLookupTable() {
  this.sinLookupTable = new Float32Array(360);
  for (let i = 0; i < 360; i++) {
    this.sinLookupTable[i] = Math.sin((i * Math.PI) / 180);
  }
}
```

- [ ] 룩업 테이블 구현
- [ ] 기존 삼각함수 계산 교체
- [ ] 성능 테스트

#### 2.2 애니메이션 우선도 시스템 구현 ⭐⭐⭐⭐
**효과: 중간** / **구현 난이도: 중간**

```typescript
interface AnimationPriority {
  lipSync: 'high' | 'medium' | 'low';
  breath: 'high' | 'medium' | 'low';
  blink: 'high' | 'medium' | 'low';
  nod: 'high' | 'medium' | 'low';
}

// 성능에 따라 우선도 조정
private adjustAnimationPriority(fps: number): AnimationPriority {
  if (fps < 30) {
    return { lipSync: 'high', breath: 'low', blink: 'medium', nod: 'low' };
  }
  // ...
}
```

- [ ] FPS 모니터링 시스템 구현
- [ ] 우선도에 따른 애니메이션 제어
- [ ] 동적 품질 조정 테스트

### Phase 3: 장기 최적화(1개월)

#### 3.1 LOD(Level of Detail) 시스템 구현 ⭐⭐⭐
**효과: 높음** / **구현 난이도: 높음**

```typescript
// 카메라 거리에 따른 모델 품질 전환
class VRMModelLOD {
  private models: { high: VRM; medium: VRM; low: VRM };
  
  updateLOD(cameraDistance: number) {
    if (cameraDistance > 5) return this.models.low;
    if (cameraDistance > 2) return this.models.medium;
    return this.models.high;
  }
}
```

- [ ] 여러 품질의 VRM 모델 준비
- [ ] LOD 전환 시스템 구현
- [ ] 부드러운 전환 애니메이션

#### 3.2 WebWorker를 사용한 음성 처리 분리 ⭐⭐⭐
**효과: 중간** / **구현 난이도: 높음**

```typescript
// 음성 분석을 WebWorker에서 처리
const audioWorker = new Worker('audio-processor.worker.js');
audioWorker.postMessage({ command: 'analyze', buffer: audioData });
audioWorker.onmessage = (e) => {
  this.updateLipSync(e.data.volume);
};
```

- [ ] WebWorker 구현
- [ ] 메인 스레드와의 통신 설계
- [ ] 지연 보상 구현

## 📊 효과 측정 지표

1. **FPS 측정**
   - 목표: 안정적인 30FPS 이상(모바일)
   - 측정 도구: Chrome DevTools, Safari Web Inspector

2. **메모리 사용량**
   - 목표: 200MB 이하
   - 측정: Performance.measureUserAgentSpecificMemory()

3. **발열 수준**
   - 30분 연속 사용에도 쾌적한 온도 유지
   - 사용자 테스트를 통한 체감 평가

## 🚀 구현 일정

| Phase | 기간 | 주요 작업 | 기대 효과 |
|-------|------|----------|----------|
| Phase 1 | 1주 | 디바이스 감지, 샘플링 감축 | 부하 50% 감축 |
| Phase 2 | 2주 | 계산 최적화, 우선도 시스템 | 추가 20% 감축 |
| Phase 3 | 1개월 | LOD, WebWorker | 추가 15% 감축 |

## ✅ 구현 체크리스트

### Phase 1
- [x] 디바이스 감지 유틸리티 작성(기존 `device-detection` 활용)
- [x] WebGLRenderer 설정 최적화(antialias 비활성화 구현 완료)
- [ ] LipSyncAnimation 샘플링 감축
- [ ] 모바일 디바이스에서 동작 확인
- [ ] 성능 테스트 실시

### Phase 2
- [ ] BreathAnimation 계산 최적화
- [ ] FPS 모니터링 시스템 구현
- [ ] 애니메이션 우선도 시스템 구축
- [ ] 품질 단계 정의와 테스트

### Phase 3
- [ ] VRM 모델의 LOD 버전 작성
- [ ] LOD 시스템 구현
- [ ] WebWorker 음성 처리 구현
- [ ] 종합적인 성능 테스트

## 📝 주의 사항

1. **단계적 구현**
   - 각 최적화를 개별로 구현하고 효과 측정
   - 예상치 못한 부작용에 주의

2. **품질과 성능의 균형**
   - 사용자 경험을 해치지 않는 범위에서 최적화
   - 특히 음성 동기화 품질 유지에 주의

3. **테스트 환경**
   - 실기기 테스트 필수(iOS/Android 모두)
   - 저사양 단말에서 동작 확인

## 🔗 관련 문서

- [CLAUDE.md](../../CLAUDE.md) - 프로젝트 전체 가이드라인
- [Three.js Performance Tips](https://threejs.org/manual/#en/optimize)
- [WebGL Best Practices](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices)

## 📅 구현 이력

### 2025-08-17
**모바일 디바이스에서 antialias 비활성화 구현**
- PR: https://github.com/company1/app1-frontend/pull/1041
  - 기존 `device-detection.ts` 활용
  - `use-scene-renderer.hook.ts`에서 조건 분기 구현
