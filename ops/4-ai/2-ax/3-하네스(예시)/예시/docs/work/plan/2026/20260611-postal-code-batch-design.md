# 우편번호→주소 검색(KEN_ALL 월간 배치) 설계 메모

## 1. 개요

지원자 정보 입력 화면에, 우편번호로 주소를 자동 입력하는 주소 검색 기능을 추가한다.

## 2. 방식: KEN_ALL(일본우편 데이터) 월간 배치 가져오기

- 일본우편의 `utf_ken_all.csv`(UTF-8·1레코드 1행판, 약 12만 행)를 월간 배치로 전건 교체(truncate → insert).
- 기존 배치 기반(run-job 모듈: Cloud Run Jobs / Cloud Scheduler)에 얹는다.
- 검색 API는 자체 DB에 대한 단순 검색만.
- **장점**:
  - 런타임의 외부 API 의존이 0(TTL 재취득·네거티브 캐시·장애 fallback 불필요).
  - 데이터 신선도는 월간 갱신으로 충분(외부 우편번호 API도 실체는 KEN_ALL의 월간 가져오기).
  - 기존 기반에 얹으므로 신규 인프라 구축은 불필요.
- **주의점**:
  - 동·리 지역 필드의 정규화 처리(「以下に掲載がない場合」(아래에 게재가 없는 경우), 괄호 주기 등)가 실질적인 작업의 메인.
  - 1우편번호 = 복수 주소를 허용하는 테이블 설계가 필요.

## 3. 테이블 설계

### 보유 정보의 취사선택(KEN_ALL 15개 항목 → 유지하는 것)

KEN_ALL CSV는 15열이지만, 주소 자동 입력에 필요한 것만 유지한다.

| KEN_ALL 항목 | 유지 | 이유 |
|--------------|:---:|------|
| 우편번호(7자리) | ✅ | 검색 키 |
| 도도부현명(한자) | ✅ | 자동 입력 |
| 시구정촌명(한자) | ✅ | 자동 입력 |
| 동·리 지역명(한자) | ✅ | 자동 입력(정규화 필요) |
| 도도부현/시구정촌/동·리 지역 가나 | ✅ | 후리가나 보완·향후 용도. utf_ken_all은 이미 전각 가타카나이므로 그대로 유지(변환 불필요. 2026-06-25 실데이터로 확인) |
| 전국 지방공공단체 코드(JIS 코드 5자리) | ✅ | 지자체 특정·시구정촌 변경 추종에 유용 |
| 구 우편번호(5자리) | ❌ | 불필요 |
| 각종 플래그(복수 번호/소자/초메/복수 동·리 지역) | ❌ | 정규화 처리에서는 참조하지만 DB에는 저장하지 않음 |
| 갱신 표시·변경 사유 | ❌ | 전건 교체이므로 불필요 |

### 설계 포인트

- **1우편번호 = 복수 주소를 허용**: `zipcode`는 unique로 하지 않고 `@@index([zipcode])`. 1우편번호에 복수 동·리 지역이 있는 경우는 여러 행으로 표현.
- **논리 삭제 없음**: 월간 truncate → insert(전건 교체) 운용이므로 `deleted` 계열은 두지 않는다.
- **동·리 지역은 정규화 후의 값을 저장**: 「以下に掲載がない場合」(아래에 게재가 없는 경우)는 빈 문자열, 괄호 주기(예: `（〜を除く）`(~를 제외))는 제거한 값을 `town`에 넣는다.
- **기업·채용 job에 연결되지 않는 독립 마스터**: 다른 테이블과의 FK는 갖지 않는다.

### ER 다이어그램

```mermaid
erDiagram
    PostalCodeMaster {
        bigint id PK "ID"
        string zipcode "우편번호 7자리(하이픈 없음)·@@index"
        string prefecture "도도부현(한자)"
        string city "시구정촌(한자)"
        string town "동·리 지역(한자·정규화 후/게재 없음은 빈 문자열)"
        string prefectureKana "도도부현 가나(전각)"
        string cityKana "시구정촌 가나(전각)"
        string townKana "동·리 지역 가나(전각)"
        string jisCode "전국 지방공공단체 코드(5자리)"
        datetime createdAt "생성 일시"
        datetime updatedAt "갱신 일시"
    }
```

## 4. 배치 처리 흐름

확정 방식(2026-06-25): **(가) 배치가 일본우편에서 DL → GCS에 아카이브 저장 → GCS에서 읽어 처리**.

```
Cloud Scheduler(월간)
   → Cloud Run Jobs(batch-runner / monthly)
        1. 일본우편에서 zip을 DL
           URL: https://www.post.japanpost.jp/service/search/zipcode/download/utf/zip/utf_ken_all.zip
           - axios·timeout 60s
           - 재시도: 네트워크/5xx/타임아웃만 지수 백오프로 최대 3회
           - 404/HTML 등 예상 밖 응답은 즉시 중단(재시도하지 않음)
        2. zip을 GCS에 저장(아카이브)
           - @google-cloud/storage(표준 자동 재시도·최대 3회)
        3. GCS에서 zip을 읽어 → fflate로 전개 → utf_ken_all.csv 취득
        4. ★여러 행에 걸친 레코드의 연결(괄호 `（`가 열린 채 `）`로 닫히지 않은 행은 다음 행으로 이어지므로, 닫힐 때까지 연결해 1레코드로 만든다)
        5. 파싱 + 동·리 지역 정규화(괄호 주기 제거 / 「以下に掲載がない場合」(아래에 게재가 없는 경우) 처리)
           ※ 가나의 반각→전각 변환은 불필요(utf_ken_all은 이미 전각. 2026-06-25 실데이터로 확인)
        6. 콘텐츠 검증(zip 타당성 / CSV 행 수 ≥ 하한). NG면 DB를 변경하지 않고 중단
        7. PostalCodeMaster를 전건 교체(DELETE + 분할 INSERT를 tx로 감쌈)
```

- **취득원 URL은 확정 완료**(구 `/zipcode/dl/...`은 폐지되고 `/service/search/zipcode/download/...`로 이전. 2026-06-25 확인. curl로도 HTTP 200 / application/zip / ~2MB 취득 가능).
- **여러 행 분할에 대해(2026-06-25 실검증으로 판명)**: 여러 행 분할은 **Shift_JIS의 `ken_all.csv` 쪽 동작**이며, 이번에 채택한 **`utf_ken_all`(「1레코드 1행」판)에서는 분할이 발생하지 않는다**(실데이터 124,511행에서 괄호 불균형 행 0건을 확인). 구현에서는 괄호의 개폐를 보고 행을 연결하는 로직을 **안전망으로 남겨 두었지만**, 이 판에서는 실질적으로 no-op. 배포물을 Shift_JIS판으로 바꾸는 경우에는 이 연결이 효력을 낸다.
- **전건 교체는 TRUNCATE가 아니라 DELETE + 분할 INSERT를 트랜잭션으로 감싼다**(MySQL의 TRUNCATE는 암묵적 커밋이라 롤백이 불가하기 때문. 배치 접속 대상은 PG=AlloyDB). 실패 시에는 구 데이터 유지.
- 어느 단계에서 실패해도 **DB는 구 데이터 유지 + Sentry 알림 + 프로세스 0이 아닌 코드로 종료**(Cloud Run Job 실패 → 감시/Scheduler에서 알림).

## 5. 검색 API / 프런트

- `GET /api/postal-code/{zipcode}`로 자체 DB를 조회해 `{ prefecture, city, town }`(복수 있으면 배열)을 반환한다.
- 프런트는 우편번호 7자리 입력 시에 호출해, 도도부현·시구정촌·동·리 지역을 자동 완성. 번지·건물명은 수기 입력.
- 복수 주소가 반환된 경우에는 후보에서 선택하는 UI.

## 6. 사용 라이브러리와 채택 근거(zip 압축 해제 = fflate)

> 조사일: 2026-06-25. 배치는 TS로 작성하고 컴파일 후 `node`로 실행(Next.js 비경유). 운영은 Docker `batch-runner`(amazonlinux + Node 20·운영 의존성만·`unzip` 바이너리 없음)에서 동작한다.

### 구성상의 결정

| 부품 | 채택 | 의존성 추가 |
|---|---|---|
| 다운로드 | `axios`(기존에 선언된 운영 의존성) | 없음 |
| **zip 압축 해제** | **`fflate`**를 `dependencies`에 명시 선언(`^0.8.2`) | **있음(추가 필요)** |
| CSV 파싱 | 직접 작성한 파서 | 없음 |
| 반각 가나→전각 | **불필요**(utf_ken_all은 이미 전각. 2026-06-25 실데이터로 확인) | 없음 |

### 왜 zip 라이브러리 추가가 「불가피」한가

- **JS/Node에 `.zip` 아카이브를 전개하는 표준 기능은 없다**. `node:zlib`는 gzip/deflate 전용이며 `.zip`(PKZIP 컨테이너)은 다룰 수 없다.
  - 실증: 진짜 `.zip`(선두 `50 4b 03 04` = `PK`)을 `zlib.unzipSync`에 넘기면 **`incorrect header check`로 실패**. `fflate.unzipSync`는 성공.
  - 주의: `zlib.unzipSync`라는 이름은 「gzip/deflate를 전개」한다는 의미이며 `.zip`용이 아니다(헷갈리는 함정).
- `batch-runner` 이미지에 `unzip` 바이너리가 없고(`runner`/web 쪽에는 있지만 별도 이미지), 또한 `npm ci --omit=dev`로 devDependencies도 들어가지 않으므로, **셸 unzip도 devDeps에 기대는 것도 불가**. → 운영 의존성의 JS 라이브러리가 필요.

### 왜 fflate인가(후보 비교)

`fflate` vs `adm-zip`(그 밖에 unzipper / yauzl / jszip도 검토). 월간 배치에서는 속도 차(fflate ~13ms / adm-zip ~54ms)는 결정 요인이 되지 않으며, **풋프린트·의존성 리스크·타입 대응**으로 선정.

- **의존성 0**(공급망 공격 면이 최소) / 순수 JS(네이티브 빌드 불필요, Node 20에서 동작).
- **이미 트리에 해결 완료**(`jspdf` / `@types/three` 경유의 transitive·`0.8.2`). `^0.8.2`를 명시 선언하면 **신규 DL도 버전 충돌도 없이** dedup 유지(= 간접 의존성 → 직접 의존성으로의 승격).
  - 「이미 node_modules에 있다」≠「채택 완료」. `package.json`에 기재하지 않은 채 import하는 것은 안티패턴이므로 **명시 선언은 필수**.
- TS 타입을 본체에 동봉(`lib/index.d.ts`) / MIT.
- `adm-zip`의 이점은 API가 약간 읽기 쉽다는 점뿐이고, **완전히 새로운 의존성 추가**가 되며, 과거에 Zip Slip 계열 CVE 이력이 있음(이번에는 메모리 읽기뿐이라 실질적으로 무관하지만).

### 채택 근거의 뒷받침 조사(2026-06-25 시점)

**A. 필수**
- 라이선스: **MIT**(재배포·상용 OK, 정책 정합).
- 취약성: `npm audit`에서 **fflate에 해당하는 취약성 없음**(프로젝트 전체 73건은 다른 패키지 유래). 알려진 CVE도 확인되지 않음.
- Zip Slip / zip bomb: **메모리에 읽기만 하고 디스크에 전개하지 않으므로** Zip Slip은 무관. 입력은 신뢰할 수 있는 일본우편. 스케일 PoC에서 RSS 증가 +47.6MB = 허용 범위.
- 버전 정합: 기존 트리 `0.8.2`(최신 `0.8.3`, 2026-05-16 공개). `^0.8.2` 선언으로 충돌 없음. **0.x(pre-1.0)**인 점은 유의(semver상 breaking 가능성)하지만, API는 안정적이고 파괴적 변경 실적은 드물다.

**B. 건전성**
- 유지보수: 최종 push 2026-05-16, 최신 릴리스 0.8.3(같은 날), archived가 아님. 초판 2020-09·총 54 릴리스. `0.8.2`(2024-02)→`0.8.3`(2026-05)은 약 2.3년 간격 = 갱신은 완만하지만 성숙해 안정적.
- bus factor: 실질적으로 개인 유지보수(101arrowz 씨). 단독 유지보수는 리스크지만, 의존성 0·작은 코드베이스·매우 폭넓은 채택으로 지속성은 실질적으로 높다.
- 채택 실적: **주간 약 5,188만 DL**, GitHub **stars 2,905**.

**C. 실증(PoC)**
- 표준 PKZIP: `fflate.unzipSync` 성공 / `zlib.unzipSync`는 실패(위 서술).
- **12만 행 규모**(합성 19.4MB CSV)의 zip: unzip **77ms**·전개 후 행 수 일치·RSS +47.6MB(Node 22 로컬. fflate는 순수 JS라 Node 20에서도 동등).
- 실제 KEN_ALL 파일(2026-06-25 실검증·해결 완료): 구 URL `…/zipcode/dl/utf/zip/utf_ken_all.zip`은 **HTTP 404(이전)**. 올바른 URL은 **`https://www.post.japanpost.jp/service/search/zipcode/download/utf/zip/utf_ken_all.zip`**(curl로 HTTP 200 / application/zip / 2,033,105바이트 취득 가능). fflate로 전개해 **124,511행**·글자 깨짐 없음·괄호 주기/「以下に掲載がない場合」(아래에 게재가 없는 경우) 행의 실재를 확인.

### 남은 과제

- 취득원 URL은 확정 완료. 앞으로 KEN_ALL의 배포처가 다시 변경될 경우에 대비해, URL은 설정(환경 변수 또는 상수)으로 교체할 수 있게 해 둔다.
