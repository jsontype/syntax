# Lessons Learned(재발 방지책) - Discovering Unknowns

작업할 때 반드시 확인할 것. 과거의 지적·실패에서 배운 프로젝트 고유 규칙 모음.

---

## 안티패턴

### (기입 예)패턴 이름 작성
- **날짜**: YYYY-MM-DD
- **상황**: 어떤 요청·어떤 상황에서 발생했는지
- **지적 내용**: 무엇을 지적받았는지
- **올바른 방법**:
  - 구체적인 대처
- **재발 방지책**: 다음에 같은 상황에서 무엇을 확인할지

### navigator.clipboard 에만 의존한 Copy 버튼(Artifact 샌드박스에서 무반응)
- **날짜**: 2026-07-06
- **상황**: 결함 맵 HTML 을 Claude Artifact 로 공유했는데, 사용자가 「Copy 선택 결과」를 눌러도 아무것도 복사되지 않았다. 로컬 file:// 에서는 정상 동작했으며, Artifact(claude.ai)의 샌드박스 iframe 에서 `navigator.clipboard.writeText` 가 거부되는 것이 원인
- **지적 내용**: 「Copy 선택 결과를 눌러도 선택한 내용이 복사가 안 되는데?」
- **올바른 방법**:
  - `navigator.clipboard.writeText` 가 reject 되면 `document.execCommand('copy')`(임시 textarea + select)로 폴백한다
  - 실패할 때도 버튼에 눈에 보이는 피드백을 표시한다(무반응으로 두지 않는다)
  - 검증은 Playwright 로 「일반」과 「writeText 를 reject 로 바꿔치기한 샌드박스 모사」 2가지 경로를 통과시킨다
- **재발 방지책**: Copy 버튼을 구현하면 반드시 execCommand 폴백과 에러 피드백을 세트로 넣는다. Artifact 배포를 전제로 한 HTML 은 clipboard API 를 쓸 수 없는 환경을 기본으로 간주한다
- **반영 상황**: 2026-08-06 에 SKILL.md 「해서는 안 되는 일탈」과 references 의 Copy 버튼 규약에 영구 규칙으로 승격 완료

---
