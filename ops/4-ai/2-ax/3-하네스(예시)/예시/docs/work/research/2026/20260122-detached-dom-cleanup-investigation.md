# Detached DOM 클린업 조사

## 개요

| 항목 | 내용 |
|------|------|
| 작성일 | 2026-01-22 |
| 갱신일 | 2026-01-22 |
| 우선순위 | **높음** |
| 관련 조사 | [20260121-memory-leak-investigation.md](./20260121-memory-leak-investigation.md) |

---

## 조사 결과

### Heap Snapshot의 추이

Chrome DevTools Memory 탭의 계측 결과:

| Snapshot | 크기 | 증가량 | 상태 |
|----------|--------|--------|------|
| Snapshot 3 | 66.4 MB | - | 초기 상태 |
| Snapshot 4 | 87.6 MB | +21.2 MB | 1번째 면접 후 |
| Snapshot 5 | 121 MB | +33.4 MB | 2번째 면접 후 |
| Snapshot 6 | 169 MB | +48 MB | 3번째 면접 후 |

**총 증가: +102.6 MB(3세션)**

면접을 거듭할수록 메모리가 쌓이고 GC되지 않는다.

---

### Detached 요소의 특징

Detached elements로 검출된 주요 요소:

| 요소 | Node count | 설명 | 증거 |
|------|------------|------|------------|
| `<canvas width="640" height="480">` | 여러 개(각 1) | 비디오 미리보기 / VRM 캔버스 | performance_71, 72, 75 |
| `<div class="flex flex-col items-center justify-center">` | 69, 75 | UI 컨테이너 | performance_71, 72 |
| `<div class="h-screen w-full font-main bg-zinc-800">` | 48, 55 | 면접 화면 루트 요소 | performance_72, 75 |
| `background-image: url("/images/background_1920_1080...")` | - | 면접 배경 이미지 | performance_75 |

**증거 이미지:**

- **performance_70**: Heap Snapshot 목록(66.4MB → 169MB 추이), Detached elements 1-5 개요
- **performance_71**: Detached elements 4 상세 - Canvas 요소, UI 컨테이너(Node count: 75, 69)를 확인할 수 있음
- **performance_72**: Detached elements 5 상세 - 면접 화면 루트(bg-zinc-800), 여러 Canvas 요소를 확인할 수 있음
- **performance_75**: Detached elements 3의 상세 DOM 트리 구조 - 면접 화면의 계층 구조, 배경 이미지 URL을 확인할 수 있음

**중요한 발견**: 면접 화면 전체의 DOM 트리(루트 요소부터 Canvas, UI 컴포넌트까지)가 세션 종료 후에도 Detached 상태로 남아 있다.

---

## Node count의 이해

### 정의

**Node count = 해당 Detached 요소 아래에 있는 자식 노드의 총수**

- `<div>` Node count: 75 → 이 div 아래에 DOM 요소가 75개 있다
- `<canvas>` Node count: 1 → Canvas 요소 단독

### 메모리에 미치는 영향

| 요소 타입 | Node count | 실제 메모리 영향 |
|------------|------------|------------------|
| `<div>` 트리 (75노드) | 75 | 중간 정도(DOM + 스타일 + 이벤트) |
| `<canvas>` 640x480 | 1 | **큼**(픽셀 버퍼, WebGL 컨텍스트) |
| `<video>` | 1 | **매우 큼**(디코드 버퍼, MediaStream) |

**중요**: Node count가 적어도 Canvas/Video/WebGL 요소는 내부 리소스가 거대하다.

---

## 클린업 대상과 우선순위

### 최우선으로 해제해야 할 요소

| 우선순위 | 요소 | 이유 |
|--------|------|------|
| **P0** | `<canvas width="640" height="480">` | WebGL 컨텍스트, 픽셀 버퍼를 유지. 하나에 수십 MB를 소비할 가능성 |
| **P0** | `<div class="h-screen w-full font-main bg-zinc-800">` | 면접 화면의 루트. 이것이 사라지면 아래의 모든 요소도 해제된다 |
| **P1** | `<div class="flex flex-col items-center justify-center">` | 위 루트의 자식 요소이므로 함께 사라질 것 |

### 계층 구조의 이해

```
<div class="h-screen w-full font-main bg-zinc-800">  ← 면접 화면 루트(P0)
  └── <div class="flex flex-col items-center justify-center">  ← UI 컨테이너
        └── <canvas width="640" height="480">  ← 비디오/VRM 캔버스(P0)
```

**루트 요소가 제대로 해제되면 아래 요소도 연쇄적으로 해제된다**

---

## 현재의 문제

면접 세션이 끝난 뒤에도 **JavaScript의 참조가 남아 있어** GC되지 않는다.

```
1번째 면접 종료 → Detached로 잔존
2번째 면접 종료 → 추가로 더 잔존(배로 증가)
3번째 면접 종료 → 추가로 더 잔존(3배)
```

---

## 대응 방침

### 「사라지게」 하기 위해 필요한 것

1. **참조 해제**
   - 변수나 Ref의 참조를 null로 만든다
   - 전역 변수나 싱글턴의 참조를 해제

2. **이벤트 리스너 삭제**
   - `removeEventListener()`를 확실하게 실행
   - `once: true`여도 srcObject를 교체할 때는 남을 가능성

3. **WebGL/Three.js 리소스의 dispose()**
   - texture.dispose()
   - geometry.dispose()
   - material.dispose()
   - renderer.dispose()

4. **useEffect의 클린업 함수**
   - `return () => { ... }` 구현 확인
   - 비동기 처리 취소

---

## 조사 대상 파일

### Canvas 요소의 생성 위치

| 파일 | 역할 |
|----------|------|
| `src/components/shared/video-box/video-box.tsx` | 비디오 미리보기용 Canvas |
| `src/components/shared/vrm-viewer/` | VRM 3D 아바타용 Canvas |
| `src/services/vrm-viewer/` | VRM 렌더링 서비스 |

### 면접 화면 루트의 생성 위치

| 파일 | 역할 |
|----------|------|
| `src/components/contents/interview-screen/` | 면접 화면 콘텐츠 |
| `src/app/(interview)/` | 면접 루트 레이아웃 |

---

## 다음 단계

- [ ] `video-box.tsx`의 Canvas 생성·클린업 처리 확인
- [ ] `vrm-viewer`의 Three.js dispose 처리 확인
- [ ] 면접 화면의 useEffect 클린업 함수 확인
- [ ] 면접 종료 시 컴포넌트 언마운트 흐름 추적
