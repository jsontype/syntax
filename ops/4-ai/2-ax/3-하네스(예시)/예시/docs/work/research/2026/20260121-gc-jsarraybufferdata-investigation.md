# GC / JSArrayBufferData 성능 조사

## 개요

| 항목 | 내용 |
|------|------|
| 작성일 | 2026-01-21 |
| 우선순위 | 중 |
| 영향 범위 | 면접 화면의 성능(GC 정지) |
| 관련 조사 | [20260121-vrm-viewer-performance-investigation.md](./20260121-vrm-viewer-performance-investigation.md) |

---

## 배경

video-box.tsx의 Canvas 재사용을 개선한 뒤 Major GC가 18.1%를 차지하게 되었다.
Allocation timeline 분석 결과, JSArrayBufferData가 대량의 메모리를 소비하는 것으로 드러났다.

---

## 조사에서 드러난 사실

### 메모리 소비 현황

| 객체 | 크기 | 비율 |
|-------------|--------|------|
| JSArrayBufferData | 170 MB | 43% |

### 반복 생성되는 버퍼

- **7,506 kB** 버퍼가 반복 생성되고 있다
- Stack wasn't recorded → 프로파일링 시작 전에 할당됨

### Retainers 체인(참조원 추적)

```
ArrayBuffer
  → Float32Array
    → Source
      → DataArrayTexture
        → BufferGeometry
          → SkinnedMesh
            → Group
              → Scene
                → use-scene-renderer.hook.ts
```

### 관련 파일

**use-scene-renderer.hook.ts**에서 참조되는 행:
- Line 59
- Line 103
- Line 127
- Line 137
- Line 141
- Line 145
- Line 175
- Line 202

---

## 전제 조건

### 기술적 전제

- Three.js를 사용한 VRM 모델 렌더링
- `SkinnedMesh`에 의한 스키닝 애니메이션
- `DataArrayTexture`를 통한 텍스처 관리
- `BufferGeometry`를 통한 정점 데이터 관리

### 제약

- VRM 아바타 표시 기능은 유지해야 함
- 실시간 애니메이션(lip-sync, blinking 등)은 계속 동작

---

## 목표상

### 최종 목표

**Major GC의 발생 빈도·정지 시간을 줄이고 프레임 드롭을 방지한다**

### 달성 조건

- [ ] Major GC 비율을 18.1% → 10% 이하로 감축
- [ ] JSArrayBufferData의 불필요한 재생성 방지
- [ ] 리소스의 적절한 dispose() 구현

### 기대되는 개선 효과

- GC에 의한 일시 정지(스파이크) 감소
- 프레임 레이트 안정화
- 메모리 사용량 감축

---

## 조사·대응 진행 방법(안)

### Phase 1: 소스 코드 확인

- [ ] `use-scene-renderer.hook.ts`의 해당 행 확인
- [ ] Three.js 리소스(Texture, Geometry, Material) 생성 위치 특정
- [ ] dispose() 호출 여부 확인

### Phase 2: 문제 패턴 특정

| 확인 항목 | 확인 내용 |
|----------|----------|
| 리소스 재생성 | 매 프레임 또는 자주 리소스를 new하고 있는지 |
| dispose 누락 | 불필요해진 리소스가 dispose되고 있는지 |
| 참조 유지 | 오래된 리소스에 대한 참조가 남아 있지 않은지 |

### Phase 3: 개선안 검토

| 개선안 | 설명 | 난이도 |
|--------|------|--------|
| 리소스 재사용 | Texture/Geometry를 돌려 쓴다 | 중 |
| 지연 dispose | 애니메이션 종료 후 한꺼번에 해제 | 하 |
| 객체 풀 | 자주 사용하는 객체를 풀링 | 상 |
| dispose 구현 | 빠진 dispose를 추가 | 하 |

### Phase 4: 구현·검증

- [ ] 개선안 구현
- [ ] Chrome DevTools Memory 탭에서 재계측
- [ ] Major GC 비율 확인

---

## 참고 정보

### 계측 방법

1. Chrome DevTools → Memory 탭
2. Allocation instrumentation on timeline 선택
3. 면접 화면에서 녹화 시작 → 수십 초 → 정지
4. 큰 할당을 선택해 Retainers 확인

### Three.js 리소스 해제 패턴

```typescript
// Texture 해제
texture.dispose();

// Geometry 해제
geometry.dispose();

// Material 해제
material.dispose();

// Scene 전체 정리
scene.traverse((object) => {
  if (object instanceof THREE.Mesh) {
    object.geometry?.dispose();
    if (Array.isArray(object.material)) {
      object.material.forEach(m => m.dispose());
    } else {
      object.material?.dispose();
    }
  }
});
```

### 증거

| 파일 | 내용 |
|----------|------|
| performance_40.png | Allocation timeline 전체 |
| performance_41.png | 큰 할당 상세 |
| performance_42.png | JSArrayBufferData 상세 |
| performance_43.png | Retainers 목록 |
| performance_44.png | use-scene-renderer.hook.ts 참조 |

---

## 비고

- 이 문제는 video-box.tsx의 Canvas 재사용 개선 후에 표면화했다
- camera_utils.js의 문제가 해소되면서 GC의 영향이 상대적으로 눈에 띄게 되었다
- VRM/Three.js의 리소스 라이프사이클 관리가 근본 원인일 가능성이 높다
