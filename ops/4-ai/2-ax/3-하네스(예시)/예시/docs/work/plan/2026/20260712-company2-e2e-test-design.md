# company2AP(company2-ap-v3) E2E 테스트 설계 v2

app1 issue #1420의 sub-issue 군(결함 보고·분기·검증)을 반영한 재설계.
대상 환경은 dev(`E2E_BASE_URL` 기본값). 브랜치는 main 머지 완료 상태라 dev의 코드와 일치한다.

## 프로파일 방침

| 프로파일 | 적용 방법 | 대상 |
|---|---|---|
| mobile(실제 지원자 상당) | 파일 최상위에서 `test.use({ ...devices['Pixel 7'] })` | 기본 플로·분기·검증·내비게이션 |
| PC | 덮어쓰기 없음(config 기본값인 Desktop Chrome) | PC 고유 화면(movie-seminar PC 버전·PC 면접 URL)과 주요 플로의 PC 재현 |

디바이스 분기가 있는 화면은 movie-seminar뿐(PC=`MovieSeminarWatch`). 다른 화면은 PC에서도 같은 컴포넌트.
면접 URL: mobile=`/v2/interview/mobile/ap/custom/...`(middleware redirect)/ PC=`/v2/interview/ap/custom/...`.

## spec 파일 구성(specs/flows/companies/company2-ap/)

| 파일 | 프로파일 | 내용 |
|---|---|---|
| `company2-ap-v3.spec.ts`(기존) | mobile | 전진 플로 / 뒤로 버튼 / AI 면접 2회 왕복→thank-you 착지→뒤로 |
| `company2-ap-v3-branching.spec.ts`(신규) | mobile | 입력 내용에 따른 분기 |
| `company2-ap-v3-validation.spec.ts`(신규) | mobile | 잘못된 입력의 오류 표시·이동 차단 |
| `company2-ap-v3-navigation.spec.ts`(신규) | mobile | 브라우저 뒤로 가기 / 앞 단계 URL 직접 입력 가드 / 연령 확인 / 면접 중 브라우저 뒤로 가기 |
| `company2-ap-v3-pc.spec.ts`(신규) | PC | PC 전진 플로 / PC 뒤로 가기 계열 / PC 면접 2회 왕복+착지 / PC 면접 브라우저 뒤로 가기 |

공통 skip 가드(전 spec): `!hasAuthState()` / `E2E_AUTH_JOB_CODE !== 'company2-ap-v3'`.
면접 2회 왕복(PC)에만 WAV 가드를 추가. 면접 브라우저 뒤로 가기는 WAV 불필요(면접 화면 도달까지로 충분).

## 테스트 케이스 목록

### branching(mobile)

| ID | 조작 | 기대 결과 | 관련 issue |
|---|---|---|---|
| B1-1 | chat q2에서 실격 선택지 「충족하지 않음」 | 실격 문구 「…이번에는 근무 조건과의 관계로 안내해 드리지 못하게 되었습니다. …」 표시·이후 설문이 나오지 않음·「다음으로」 없음 | #1565 #1615 |
| B1-2 | 실격 선택지를 비실격 선택지로 다시 선택 | reveal이 재개되고 전 문항에 답하면 최종 확인 문구+「다음으로」 부활 | #1565 |
| B1-3 | 전 문항 답변 후 q2의 다른 선택지를 누름 | q3 이후의 답변이 파기되고 「다음으로」 소멸 → 다시 답하면 부활 | #1718 |
| B1-4 | 리셋 아이콘(↻) | 모든 답변이 지워지고 Q1만 표시된 상태로 돌아감 | - |
| B1-5 | q5 답변 후 | 확인 문구 「확인하셨다면 아래 버튼을 눌러 진행해 주세요.」 표시(#4845에서 수정 완료) | #1736 |
| B2-1 | q7 「버스」or「전철」 | 「대중교통을 이용하시는 분」 섹션 출현(가장 가까운 역 text 필수 포함) | - |
| B2-2 | q7을 「자전거」로 변경 | 대중교통 섹션 소멸·「자전거로 통근하시는 분」 출현 | - |
| B2-3 | q7 「도보」 | 추가 섹션 없음 | - |
| B2-4 | q23 「아니요」 | q25→q28 출현(q24/q27은 나오지 않음). 「예」로 되돌리면 q24/q27 | - |
| B2-5 | q26 등에서 「기타」 선택 | 자유 입력 TextInput(placeholder 입력해 주세요) 출현 | #1624 |
| B3-1 | personal-info 학력을 5건 추가 | 「+ 학력 추가」 버튼이 사라짐(5건 상한) | #1628 |
| B3-2 | 경력 「있음」→「없음」 | 상세 필드가 출현→비표시 | - |
| B3-3 | personal-info의 라디오에서 라벨 글자 클릭 | 선택됨(#1778 수정 완료. id/htmlFor 연계) | #1778 |

### validation(mobile)

방식의 차이에 주의: chat/enter-name=버튼이 나오지 않음·비활성 / entry-movie·personal-info=버튼이 항상 활성이며 **눌러도 이동하지 않음+빨간 글씨**.

| ID | 조작 | 기대 결과(정확한 문구) | 관련 issue |
|---|---|---|---|
| V1-1 | enter-name 성명에 공백 없음 | 「이름(한자)은 성과 이름 사이에 공백을 넣어 입력해 주세요.」+버튼 비활성 | - |
| V1-2 | 후리가나에 히라가나 | 「이름(읽는 법)은 가타카나 또는 영어 표기만 사용할 수 있습니다.」 | #1742 |
| V1-3 | 후리가나(가타카나)에 공백 없음 | 「이름(읽는 법)은 성과 이름 사이에 공백을 넣어 입력해 주세요.」 | - |
| V1-4 | 올바른 값으로 수정 | 오류 소멸·버튼 활성 | - |
| V2-1 | entry-movie를 빈 채로 다음으로 | 「미입력·미수정 항목이 있습니다」+「{섹션명}: n건」+각 칸 「필수 항목입니다」+URL 불변 | #1577 |
| V2-2 | q8에 6자 이상 | 「5자 이내로 입력해 주세요」(q8은 text화가 끝나 문자도 입력 가능=수치 검증 없음) | #1717 |
| V2-3 | q17 시작≧종료 | 「시작 시각은 종료 시각보다 앞으로 선택해 주세요」 | - |
| V2-4 | 기타 선택+텍스트를 비운 채 다음으로 | 해당 칸 「필수 항목입니다」 | #1624 |
| V3-1 | personal-info를 빈 채로 다음으로 | 요약+「필수 항목입니다」+URL 불변 | #1577 |
| V3-2 | email에 「abc」 | 「이메일 주소 형식이 올바르지 않습니다」 | - |
| V3-3 | 생년월일 2001/2/31 | 「생년월일을 올바르게 입력해 주세요」 | - |
| V3-4 | 학력 1건을 추가하고 빈 채로 다음으로 | 학력 5개 항목(종류/학교명/학부/재학 기간/재학 상태)에 「필수 항목입니다」 | - |
| V3-5 | 재학 기간 시작≧종료 | 「시작 연월은 종료 연월보다 앞으로 입력해 주세요」 | - |

대상 외(구현상 발화하지 않는 dead code이기 때문. 별도 issue 후보로 보고):
- personal-info의 18세 미만 오류(`BIRTHDAY_FIELD_ID='birthday'`가 실제 필드 ID `master-N`과 불일치)
- 고등학교 중퇴 검사(같은 ID 불일치)

### navigation(mobile)

| ID | 조작 | 기대 결과 | 관련 issue |
|---|---|---|---|
| N1 | 각 화면에서 `page.goBack()`(chat→movie→chat→entry→chat…enter-name→personal) | 이전 화면으로 돌아가고(sync-backward), 저장된 답변이 복원된 상태로 다시 전진할 수 있음 | #1460 |
| N2 | introduction 도달 후 `/personal-info`를 URL 직접 입력 | `/not-found`로(앞 단계 건너뛰기 가드) | #1460 |
| N3-1 | `/?company_code=…&job_code=…`(Top)에 새 컨텍스트로 접속 | 「연령 확인」 모달 표시 →「지원하기」→ 모달 소멸·리로드해도 다시 표시되지 않음(sessionStorage) | #1644 #1707 |
| N3-2 | 같은 모달에서 「지원하지 않기」 | `/age-restricted`+「죄송합니다만, 18세 이상인 분만 지원하실 수 있습니다.」 | #1644 |
| N4-1 | 면접 화면에서 브라우저 뒤로 가기 | 「면접을 종료하시겠습니까?」 모달 →「취소」하면 면접에 잔류 | #1754 |
| N4-2 | 다시 브라우저 뒤로 가기 →「AI 면접 종료」 | camera-check/mobile로 돌아감(Route Plan의 이전 항목) | #1760 |

### pc(PC 프로파일)

| ID | 조작 | 기대 결과 | 관련 issue |
|---|---|---|---|
| P1 | 전진 전체 플로 | PC movie-seminar는 「이용 전 확인」→「본 규약 등에 동의하고 이용한다」→(시청 게이트 없음)「동영상 시청을 마친다」. 다른 화면은 mobile과 동일. enter-name 도달 | - |
| P2 | 뒤로 가기 계열 | chat/entry/personal/enter-name/디바이스 확인의 뒤로 버튼=mobile과 같은 동작. movie-seminar(PC)는 뒤로 버튼 없음→브라우저 뒤로 가기로 introduction에 돌아갈 수 있음 | - |
| P3 | AI 면접 2회 왕복(WAV 필요) | PC URL `/v2/interview/ap/custom/...`에서 2회 왕복→수동 퇴실→ `/interview-results/thank-you/mobile`(7/7)→뒤로 가면 camera-check | #1759 |
| P4 | 면접 브라우저 뒤로 가기(WAV 불필요) | 모달→취소로 잔류→다시 뒤로→「AI 면접 종료」→ camera-check | #1754 #1760 |

## 구현 메모

- 부분 도달 헬퍼 `walkToChatInterview` / `walkToEntryMovie` / `walkToPersonalInfo`를 flow에 추가해 각 spec이 중간 화면부터 검증을 시작할 수 있게 한다(Route Plan 제약으로 URL 직행이 불가하기 때문)
- PC용은 `company2-ap-v3-pc.flow.ts`(PC movie-seminar에 대응하는 walk / PC 면접 URL 패턴)와 `pages/recruitment-flow/movie-seminar-pc.page.ts`를 신설
- entry-movie의 라디오는 label 비연계인 채(input을 직접 check). chat과 personal-info는 label 클릭 가능
- 동일 사용자의 재실행에서 답변이 복원된다는 전제를 유지한다(기존의 프리필 내성을 깨지 않는다)
- 우편번호 주소 검색은 자체 API(GET만)지만 master seed에 의존하므로 이번에는 대상 외(필요해지면 page.route mock으로 추가)
