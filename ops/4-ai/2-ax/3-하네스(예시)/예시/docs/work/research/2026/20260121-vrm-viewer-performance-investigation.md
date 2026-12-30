# VRM Viewer 성능 조사

## 조사 개요

| 항목 | 내용 |
|------|------|
| 조사일 | 2026-01-21 |
| 조사 대상 | VRM Viewer 컴포넌트(면접 화면) |
| 조사 목적 | 성능 문제 특정과 개선안 수립 |
| 계측 시간 | 약 55초간 |
| 계측 URL | `localhost:3000/interview/trial/...` |

---

## 발견한 문제(요약)

| # | 문제 | 영향도 | 대응 시트 |
|---|------|--------|-----------|
| 1 | camera_utils.js가 최대 병목(58.6%) | 높음 | [별도 시트 작성 완료](./20260121-camera-utils-performance-optimization.md) |
| 2 | 메모리 누수(Detached WebGL/DOM) | 중간 | [별도 시트 작성 완료](./20260121-memory-leak-investigation.md) |
| 3 | Major GC가 빈번(약 15%) | 중간 | - |
| 4 | video-box.tsx의 처리 부하 | 낮음 | - |
| 5 | 프레임 드롭 발생 | 낮음 | - |

---

## 상세 분석

### 1. CPU 부하 분석(Performance 탭)

**전체 요약(55초간)**
| 카테고리 | 시간 | 비율 |
|----------|------|------|
| System | 11,179 ms | 20.3% |
| Scripting | 10,075 ms | 18.3% |
| Rendering | 346 ms | 0.6% |
| Painting | 173 ms | 0.3% |
| Idle | 약 33,000 ms | 약 60% |

**CPU 시간 소비 순위(Top 5)**
| Activity | Self time | Total time | 파일 |
|----------|-----------|------------|----------|
| Function call | 31.9 ms | 143.0 ms (58.6%) | **camera_utils.js** |
| Major GC | 26.3 ms | 26.3 ms (10.8%) | - |
| performWorkUntilDeadline | 15.4 ms | 59.8 ms (24.5%) | scheduler.development.js |
| WebGLRenderer.render | 10.1 ms | 12.2 ms (5.0%) | three.module.js |
| CPP GC | 9.5 ms | 9.5 ms (3.9%) | - |

**프레임 레이트**
- 33.7ms, 32.5ms인 프레임 있음 → 프레임 드롭 발생
- 60fps를 유지하려면 16.6ms 이하가 필요

---

### 2. 메모리 누수 분석(Memory 탭 - Heap Snapshot)

**Snapshot 크기 추이**
| Snapshot | 크기 | 비고 |
|----------|--------|------|
| Snapshot 1 | 342 MB | |
| Snapshot 2 | 340 MB | |
| Snapshot 3 | 341 MB | |
| Snapshot 4 | 342 MB | 전체는 안정적 |

**Detached 객체(누수)**
| 객체 | 개수 | Retained Size | 문제 |
|-------------|------|---------------|------|
| Detached WebGLProgram | x82 | 82.6 kB | WebGL 리소스가 해제되지 않음 |
| Detached `<div>` | x93 | 66.4 kB | DOM 요소가 삭제되지 않음 |
| Detached WebGLShader | x98 | 7.1 kB | 셰이더가 해제되지 않음 |
| Detached `<input>` | x24 | 18.1 kB | |
| Detached SVGSVGElement | x12 | 18.0 kB | |
| Detached `<video>` | - | 33.8 kB | |

**증가 추세인 객체**
| Constructor | 증가 수 |
|-------------|--------|
| (compiled code) | +3,297 |
| (string) | +407 |
| Array | +278 |
| Function | +224 |
| PerformanceEventTiming | 대폭 증가 |

---

### 3. 기타 문제

**video-box.tsx**
- Recalculate style: 7.7ms (video-box.tsx:359:25)
- anonymous function: 4.3ms (video-box.tsx:338:36)

**Three.js / VRM**
- WebGLRenderer.render: 10.1ms
- three-vrm update: 7.0ms (total 18.3ms)
- WebGLRenderer.setSize: 3.8ms(리사이즈가 빈번한가?)

---

## 증거

| 파일 | 내용 |
|----------|------|
| performance_1.png | 전체 타임라인 |
| performance_2.png | Call tree |
| performance_3.png | Bottom-up |
| performance_4.png | camera_utils.js 상세 |
| performance_10.png | 전체 요약 |
| performance_20-23.png | Heap Snapshot 1-4 |
| performance_24.png | Detached 객체 목록 |
| performance_25.png | Detached WebGLProgram 상세 |
| performance_26.png | Detached `<div>` 상세 |

---

## 개선 실시 결과

### 실시 내용: video-box.tsx Canvas 재사용(PR #2645)

**브랜치**: `perf/video-box-canvas-reuse`

**변경 내용**:
- 매 프레임 Canvas를 생성하지 않도록 `tempCanvasRef` / `tempCtxRef`로 ref를 유지
- 크기가 바뀔 때만 Canvas 크기를 갱신
- 매 프레임 `globalCompositeOperation`과 `clearRect`로 초기화
- 클린업 시 ref를 null로 설정

### 개선 결과(performance_30-32)

**전체 요약 비교**
| 항목 | 개선 전 | 개선 후 | 변화 |
|------|--------|--------|------|
| Total | 54,951 ms | 56,172 ms | - |
| Scripting | 10,075 ms | 7,385 ms | **-27%** |
| System | 11,179 ms | 5,396 ms | **-52%** |
| [unattributed] | 21,035 ms | 11,954 ms | **-43%** |

**camera_utils.js의 변화**
| 개선 전(performance_3) | 개선 후(performance_32) |
|------------------------|-------------------------|
| 143.0ms (58.6%) | 순위 밖 |

→ **최대 병목 해소**

**개선 후 CPU 시간 소비 순위(Top 5)**
| Activity | Self time | Total time | 파일 |
|----------|-----------|------------|----------|
| Major GC | 1,440.6 ms (18.1%) | 1,469.2 ms | - |
| WebGLRenderer.render | 621.4 ms (7.8%) | 780.7 ms | three.module.js |
| wasm-function | 582.5 ms (7.3%) | 582.5 ms | selfie_segmentation |
| update | 569.2 ms (7.1%) | 804.8 ms | three-vrm.module.js |
| Function call | 546.4 ms (6.8%) | 3,212.9 ms | use-vrm-viewer-controller.hook.ts |

### 평가

| 항목 | 결과 |
|------|------|
| camera_utils.js 병목 해소 | **효과 있음** |
| [unattributed] 43% 감소 | **효과 있음** |
| Scripting/System 시간 감축 | **효과 있음** |
| Major GC 비율 | 관찰 필요(18.1%로 증가) |

### 증거(개선 후)

| 파일 | 내용 |
|----------|------|
| performance_30.png | 개선 후 전체 요약 |
| performance_31.png | 개선 후 Call tree |
| performance_32.png | 개선 후 Bottom-up |

---

## 관련 문서

- [camera_utils.js 최적화](./20260121-camera-utils-performance-optimization.md) - 작성 완료
- [메모리 누수 조사](./20260121-memory-leak-investigation.md) - 작성 완료

---

## GC 원인 조사(performance_40-44)

### Allocation Timeline 분석

**대량 할당 발견**
| 객체 | 크기 | 비율 |
|-------------|--------|------|
| JSArrayBufferData | 170 MB | 43% |
| (compiled code) | - | - |
| (string) | - | - |

**반복 생성되는 버퍼**
- 7,506 kB 버퍼가 반복 생성
- Stack wasn't recorded(프로파일링 시작 전에 할당)

**Retainers 체인(참조원 추적)**
```
ArrayBuffer
  → Float32Array
    → Source
      → DataArrayTexture
        → BufferGeometry
          → SkinnedMesh
            → Group
              → Scene
                → use-scene-renderer.hook.ts (lines: 59, 103, 127, 137, 141, 145, 175, 202)
```

### 분석 결과

- Three.js의 `DataArrayTexture`, `BufferGeometry`, `SkinnedMesh`가 메모리를 유지
- VRM 모델의 스키닝 처리와 관련
- `use-scene-renderer.hook.ts`가 씬 관리의 중심

### 증거(GC 조사)

| 파일 | 내용 |
|----------|------|
| performance_40.png | Allocation timeline 전체 |
| performance_41.png | 큰 할당 상세 |
| performance_42.png | JSArrayBufferData 상세 |
| performance_43.png | Retainers 목록 |
| performance_44.png | use-scene-renderer.hook.ts 참조 |

---

## 관련 문서

- [camera_utils.js 최적화](./20260121-camera-utils-performance-optimization.md) - 작성 완료
- [메모리 누수 조사](./20260121-memory-leak-investigation.md) - 작성 완료
- [GC/JSArrayBufferData 조사](./20260121-gc-jsarraybufferdata-investigation.md) - 작성 완료

---

## 조사 완료 요약

### 완료한 작업

| # | 작업 내용 | 산출물 | 상태 |
|---|----------|--------|------------|
| 1 | 성능 전체 조사 | 본 문서 | ✅ 완료 |
| 2 | camera_utils.js 문제 특정·수정 | [별도 시트](./20260121-camera-utils-performance-optimization.md), PR #2645 | ✅ 완료·머지 완료 |
| 3 | video-box.tsx Canvas 재사용 개선 | PR #2645 | ✅ 완료·머지 완료 |
| 4 | 메모리 누수 근본 원인 특정 | [별도 시트](./20260121-memory-leak-investigation.md) | ✅ 조사 완료 |
| 5 | GC/JSArrayBufferData 원인 조사 | [별도 시트](./20260121-gc-jsarraybufferdata-investigation.md) | ✅ 조사 완료 |

### 개선 효과(실측값)

| 지표 | 개선 전 | 개선 후 | 효과 |
|------|--------|--------|------|
| Scripting | 10,075 ms | 7,385 ms | **-27%** |
| System | 11,179 ms | 5,396 ms | **-52%** |
| camera_utils.js | 58.6% (최대) | 순위 밖 | **해소** |

### 다른 담당자에게 인계 완료

| # | 과제 | 인계 문서 | 우선순위 |
|---|------|---------------------|--------|
| 1 | 메모리 누수 수정(5건) | [20260121-memory-leak-investigation.md](./20260121-memory-leak-investigation.md) | P0-P2 |

**메모리 누수 수정의 주요 항목:**
- P0: video-box.tsx 임시 Canvas를 매 프레임 생성
- P1: VrmAssetManager/LipSyncAnimation에 dispose() 추가
- P2: Windows EventListener 클린업

---

## 남은 과제(미착수)

- [ ] WebGLRenderer.setSize 호출 위치 특정
- [ ] use-scene-renderer.hook.ts의 리소스 관리 확인
- [ ] Major GC 18.1%의 근본 대책(조사는 완료)
