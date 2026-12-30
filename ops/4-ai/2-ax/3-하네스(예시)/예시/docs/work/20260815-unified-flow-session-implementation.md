# 통합 플로우 세션(전형 전체 세션 관리) — 구현 자료

작성일: 2026-08-15
최종 갱신: 2026-09-17
상태: Phase 1~5 모두 main에 머지 완료
조사 자료: [20260815-unified-flow-session-investigation.md](20260815-unified-flow-session-investigation.md)

## 0. 진행 상황(PR 목록)

범례: ✅ 머지 완료 / 🔵 리뷰 가능(open) / 📝 초안 / ❌ 닫힘 / 🚧 작업 중

### app1-frontend

| | Phase | PR | 내용 | 리스크 | 상태 |
|---|---|---|---|---|---|
| 🔵 | — | [#5197](https://github.com/company1/app1-frontend/pull/5197) | 조사 자료·구현 자료 | 없음(docs만) | open |
| ✅ | 1 | [#5198](https://github.com/company1/app1-frontend/pull/5198) | Prisma 스키마 + migration(`user_recruitment_flow_sessions` / `user_recruitment_flow_steps`) | 낮음(테이블 추가만) | main에 머지 완료(2026-08-15) |
| ✅ | 2 | [#5200](https://github.com/company1/app1-frontend/pull/5200) | 서버 lib + API Route + 타입 + 테스트 30건(신규 파일만) | 낮음(기존 코드 변경 없음) | main에 머지 완료(2026-08-15) |
| ✅ | 3 | [#5201](https://github.com/company1/app1-frontend/pull/5201) | 진행 기록 연결(entry에서 ensure / next의 advance로 완료 기록 / 도착 화면에서 완료 처리하는 안전망) | 중간(fire-and-forget·실패해도 기존 동작은 그대로) | main에 머지 완료(2026-09-17) |
| ✅ | 3.5 | [#5526](https://github.com/company1/app1-frontend/pull/5526) | 완료 승격 시 마지막 단계의 완료 기록도 남긴다(마지막 단계가 AI 면접인 모집에서 `interview_session_id`가 남지 않는 구멍을 막는다) | 낮음(기록 내용 추가만) | main에 머지 완료(2026-09-17) |
| ✅ | 4 | [#5203](https://github.com/company1/app1-frontend/pull/5203) | 재개(entry controller가 저장된 진행 상황을 읽어 중간 단계에서 initialize) | 중간~높음(entry 동작 변경) | main에 머지 완료(2026-09-17) |
| ✅ | 5 | [#5199](https://github.com/company1/app1-frontend/pull/5199) | E2E: 중단 → 재입장 → 이어서 진행(company2-ap) | 없음(테스트만) | main에 머지 완료(2026-09-17) |

### 머지 순서

```
#5198(DB)→ #5200(신규 코드)→ Phase 3(기록 연결)→ Phase 4(재개)→ #5199(E2E)
Phase 1~3은 넣어도 지원자에게 보이는 동작이 바뀌지 않는다(기록만 한다).
동작이 바뀌는 것은 Phase 4뿐이다. 되돌릴 때는 Phase 4만 revert하면 된다.
스택 PR은 base 브랜치가 머지되면 GitHub가 자동으로 리타깃한다고 가정한다(확인 필요).
```

### 검증 상황(2026-08-15 기준)

- **통합 검증**: Phase 1~4를 통합한 상태(api 브랜치의 스냅샷 커밋 포함)에서
  머지 충돌 없음·format / type-check / lint / prisma validate / test(2093건 pass) 모두 통과
- **API 경로 이전 후 재검증**: companies → jobs → users 계층으로 이전(#5200 b8368499f)하고
  클라이언트를 맞춘 변경(#5201 4bc58b1a3 / #5203 76ceed1b0 / #5199 9f02ce855)을 모든 브랜치에 반영한 뒤,
  리프 브랜치(= 전체 PR 통합 상태)에서 format / type-check / lint / full test(2106건 pass)를 다시 확인
- **횡단 리뷰**: 필수 수정 0건. 인가(entry 게이트 + 본인 일치·trial 혼입 없음)·동시 실행 안전성
  (P2002 복구·멱등 upsert·StrictMode 이중 실행 흡수)·재개 시 무한 리다이렉트 여부·
  레거시 경로에 미치는 영향 없음·migration 통합 확인 완료
- 리뷰 지적 반영(모두 완료): PATCH 입력 검증 강화(#5200 커밋 f7c3c5268·route 테스트 총 26건)·
  E2E resume의 경쟁 구간 완화(#5199 커밋 9b47d23f9·재입장 방식이라 고정 sleep 없음)·
  master 경로의 알려진 제약과 「완주 판정은 마지막 step 행으로 한다」는 읽기 계약(본 자료 §3-6 / §5)
- 미실시: Phase 4 머지 후 dev에서의 통과 확인(§6의 절차)

### Phase 1/2 구현 시 보충 설명

- 유니크 제약은 결정대로 partial unique index(`WHERE deleted_at IS NULL`) + `@@index([userId, jobId])`
- API에는 같은 계층의 interview-sessions route에 맞춰 entry 서비스 게이트(`NEXT_PUBLIC_SERVICE_TYPE !== 'entry'`이면 403)를 추가
- Query Keys 관례는 이 리포지토리에 없으므로 타입만 정의했다(entry controller와 같은 raw fetch를 호출하는 쪽)
- 다시 열 때는 completedAt을 null로 되돌린다. 이미 completed인 마지막 order를 다시 기록할 때는 completedAt을 유지한다

### 이번 라운드의 대상 외(다른 리포지토리·다른 라운드. 착수할 때 본 자료에 추가)

- **web(app1)**: 관리 화면에서 진행 상황 표시·채팅/폼 답변 열람. 공유 DB를 직접 읽는다
