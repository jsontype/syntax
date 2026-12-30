# app0의 기존 token을 AI 면접에서 싱크하는 대응

> 상태: 미착수 / 상세 내용 대기
> 관련 진행 관리: [20260530-progress-management.md](./20260530-progress-management.md)

## 개요

app0의 기존 token을 AI 면접 쪽에서 싱크(동기화)하기 위한 대응을 한다.

## 배경·목적

- ats2 고객 대상 태스크 「app0의 기존 token을 AI 면접에서 싱크하는 대응」.
- 현재 `oauth_clients.access_token` 갱신(app0에서 토큰 취득·저장)은 외부 클라이언트가 GET/POST `/api/v1/oauths/authorizations`를 직접 호출하는 것을 전제로 한다(`_update_oauth_client_token`).
- 이를 **사람(관리자)이 관리 화면에서 실행할 수 있게 하고 싶다**는 것이 이번 목표.
- 구체적으로는 「client_id별 인증 상태 확인」+「만료/미인증 시 client_secret을 넣어 토큰을 재취득·갱신」하는 조작을 관리 화면에서 완결시키고 싶다.

## 요청·하고 싶은 것(2026-05-30 사용자 인터뷰)

> 원문 뉘앙스 유지. `_update_oauth_client_token`(`oauth_clients.access_token`을 갱신하는 처리)을 관리 화면에서 실행할 수 있게 해 달라는 것이 요청이다.

### 예상 조작 흐름(이미지)

1. **① 인증 상태 판정**
   - 관리 화면에서 대상 `client_id`(=기업)의 「인증이 통과되는지(토큰이 유효한지)」를 판정·표시할 수 있다.
2. **② 미인증/만료 시 재취득**
   - 인증이 통과되지 않는 경우, `client_id`는 이미 존재한다는 전제이므로
   - **`client_secret`을 입력(추가)한 뒤** 토큰 취득(app0에 조회 → `oauth_clients.access_token` 갱신)을 실행할 수 있다.
3. 즉 「client_id별 인증 상태 확인 + 만료/미인증 시 secret을 넣어 토큰을 재취득·갱신」하는 조작을 관리 화면에서 완결시키고 싶다.

### 참고(조사를 마친 구현 포인트)

- 갱신 처리: `_update_oauth_client_token` … `app1/services/external-api/app/api/v1/oauths/authorizations.py:36-69`
- 토큰 취득 엔드포인트: GET/POST `/api/v1/oauths/authorizations`(같은 파일)
- 인증 검증: `app1/services/external-api/app/core/auth.py`의 `verify_token_with_app0` / `get_current_token`
- 저장 테이블: `oauth_clients`(client_id ↔ company_code ↔ access_token. `expires_in`은 저장하지 않음)

## 관리 화면의 소재(가벼운 확인 / 2026-05-30)

> ⚠️ 현시점에서 **관리 화면의 소재는 특정하지 못했다**. 깊이 파고들지 않고 후보와 확인 결과만 기재한다. 단정 불가.

- **app1-frontend**（`/Users/dev1/work/app1-frontend`）
  - `src/app` 바로 아래에 `admin`/`관리` 계열 라우트는 **보이지 않음**. `oauth_client` / `client_secret` / `시스템 연동`에 대한 참조도 **없음**.
  - → 이 프런트는 지원자/면접 흐름 중심이며 토큰 관리 화면은 없는 것으로 보인다.
- **external-api**（`/Users/dev1/work/app1/services/external-api`）
  - 라우터 등록은 `health` / `authorizations` / `job_candidates` / `jobs` / `applicant_ai_insights`뿐(`app/main.py:131-160`). **관리용 라우터는 존재하지 않는다**.
  - `oauth_clients` 행을 **생성(INSERT)하는 처리·seed·migration은 보이지 않음**(`OauthClient(...)` 생성 지점 없음). client_id ↔ company_code는 별도 경로(수동 DB 투입 등)로 사전 등록되어 있다는 전제로 추측.
- **app1/services/web**(기업용 Web)
  - `src/app` 바로 아래에 `(ats)` `(entry-movie)` `(entry)` `api` 등이 있다. `admin` 계열 디렉터리는 **확인하지 못한 범위에서는 보이지 않음**(추가 조사 필요). 기업용 관리 화면의 후보이기는 하나 특정하지 못함.
- **app0-v1-headquarter**（`/Users/dev1/work/app0-v1-headquarter`）
  - `시스템 연동` / `API 인증 정보` 관련 기술이 있음(docs 등). `authorizations.py`의 docstring에도 「client_id, client_secret은 **app0 기업 설정 화면 > 시스템 연동 > API 인증 정보 취득**에서 취득 가능」이라고 되어 있다(`authorizations.py:86-87,152-153`).
  - → **app0 측 관리 화면(기업 설정 > 시스템 연동)이 「인증 정보의 발급처」**라는 점은 확실하다. 다만 이번에 만들려는 「app1 측 `oauth_clients`의 토큰 갱신을 수행하는 관리 화면」이 여기에 올라가는지, 다른 곳인지는 **특정하지 못함**.
- **결론**: 이번의 「`oauth_clients`의 토큰 갱신을 수행하는 관리 화면」에 해당하는 기존 UI는 **특정하지 못함**. 새로 만들어야 할 가능성이 높지만, 어느 리포지토리/서비스에 둘지(web인지 / external-api에 관리 UI를 추가할지 / 별도 관리 기반인지)는 특정이 필요.

## 조사·확인 사항

- [x] app0 측과의 OAuth 토큰 주고받기 처리를 특정한다(2026-05-30 완료)
  - → 상세는 아래 「## 조사 결과(app0 OAuth 토큰)」에 기재
- [ ] AI 면접 측(app1-frontend / app1-ai-backend)과의 싱크 방법을 정리한다(의뢰 내용 대기)

## 조사 결과(app0 OAuth 토큰)

> 조사일: 2026-05-30 / 조사 대상 리포지토리: `app1`(external-api 서비스)
> 구현·수정은 하지 않음. 사실 조사만 수행.

### 1. 대상 파일의 역할

- 파일: `app1/services/external-api/app/api/v1/oauths/authorizations.py`
  - ※ 의뢰에 기재된 경로(`services/external-api/services/external-api/...`)는 중복이라 잘못됐다. 실제는 `services/external-api/app/...`(1단).
- 역할: ats2 등 외부 연동 클라이언트에게서 받은 `client_id` / `client_secret`을 사용해
  **app0 API(본체)에 프록시하여 「액세스 토큰을 발급/취득」하는 인증 엔드포인트**.
  취득한 토큰을 external-api 자체 DB(`oauth_clients` 테이블)에 저장하고 이후 API 인증에 사용한다.
- 라우터 등록: `app/main.py:138-143`(prefix `/api/v1/oauths`).

### 2. 엔드포인트 목록(authorizations.py)

| 메서드 | 경로 | 함수 | 인수를 받는 방식 | 행 |
|---|---|---|---|---|
| POST | `/api/v1/oauths/authorizations` | `authorize` | 요청 본문(`AuthRequest`: client_id / client_secret) | `authorizations.py:72-138` |
| GET | `/api/v1/oauths/authorizations` | `get_authorization` | 쿼리 파라미터(client_id / client_secret) | `authorizations.py:141-204` |

보조 함수: `_update_oauth_client_token(db, client_id, access_token)` … `authorizations.py:36-69`

### 3. 각 엔드포인트의 토큰 취득·교환 로직

두 엔드포인트 모두 **external-api가 직접 토큰을 생성하지 않고 app0 API로 중계해 취득한다**.

- 접속처: `f"{settings.APP0_API_BASE_URL}/api/v1/oauths/authorizations"`
  - `APP0_API_BASE_URL`의 기본값은 `https://api.vendor.example`(`app/core/settings.py:48`).
- POST（`authorize`）: `authorizations.py:89-138`
  - `httpx.AsyncClient().post(app0_url, json={client_id, client_secret}, timeout=30)` … `:95-102`
  - app0의 응답 JSON에서 `access_token` / `token_type` / `expires_in`을 취득 … `:129,134-137`
  - 취득한 `access_token`을 `oauth_clients`에 저장(`:132`)하고 `AuthResponse`로 호출자에게 반환한다.
- GET（`get_authorization`）: `authorizations.py:155-204`
  - `httpx.AsyncClient().get(app0_url, params={client_id, client_secret}, timeout=30)` … `:161-168`
  - 이후 처리(access_token 추출·DB 저장·응답 정형)는 POST와 거의 동일(`:195-204`).
- grant_type / 흐름: 이른바 표준 OAuth2의 grant_type 지정(`client_credentials` 등)은 **코드상에 나타나지 않는다**.
  app0 고유의 「client_id + client_secret을 넘겨 토큰을 얻는」 단순한 교환(app0 측 사양에 의존).
  POST는 본문 JSON, GET은 쿼리로 같은 인증 정보를 보낸다는 차이뿐.

### 4. 토큰의 저장처와 사용처

- 저장처 테이블: `oauth_clients`(모델 `app/models/oauth_client.py:15-55`)
  - 컬럼: `client_id`(unique), `company_code`(FK→companies.code), `access_token`(nullable, 최대 500자), `created_at`, `updated_at`
  - 역할 주석: 「app0 client_id를 app1 company_code에 매핑하고 현재 access_token을 보관」(`oauth_client.py:5,18`)
  - `access_token`에도 인덱스가 있음(`oauth_client.py:43`) = 토큰으로부터의 역조회를 상정.
- 저장 처리: `_update_oauth_client_token`(`authorizations.py:36-69`)
  - `client_id`로 기존 행을 검색 → 없으면 403 「Unregistered client_id」(`:59-63`)
  - 기존 행의 `access_token`을 최신 값으로 덮어쓰기 + `updated_at` 갱신(`:65-67`)
  - 즉 **사전에 `oauth_clients`에 client_id ↔ company_code가 등록되어 있어야 한다**(이 엔드포인트에서는 신규 client를 만들지 않는다).
- 사용처(인증): `app/core/auth.py`
  - `verify_token_with_app0(token)`(`auth.py:33-76`): 받은 Bearer 토큰을
    `GET {APP0_API_BASE_URL}/api/v1/oauths/jobs`에 `Authorization: Bearer token={token}`으로 보내 유효성을 검증(`auth.py:46-56`).
  - `get_current_token(...)`(`auth.py:79-118`): 위 검증 후 `oauth_clients.access_token == token`으로 행을 역조회해
    `company_code`를 해석(`auth.py:105-117`). 찾지 못하면 403.
  - 이 `get_current_token`을 Depends로 사용하는 보호 엔드포인트:
    - `app/api/v1/oauths/jobs.py:40`
    - `app/api/v1/oauths/job_candidates.py:73,129`
    - `app/api/v1/oauths/applicant_ai_insights.py:50`
    모두 `token.company_code`를 사용해 데이터 범위를 제한한다.

### 5. 토큰의 흐름(발급→저장→사용) 정리

1. 외부 클라이언트(ats2)가 `client_id`/`client_secret`을 POST 또는 GET으로 external-api에 보낸다.
2. external-api가 app0 API(`/api/v1/oauths/authorizations`)로 중계하고, app0가 `access_token`을 발급/반환.
3. external-api는 `oauth_clients`(사전 등록된 client_id 행)의 `access_token`을 덮어써 저장.
4. 이후 요청에서 클라이언트는 `Authorization: Bearer <token>`을 부여.
5. external-api는 app0 측 `/oauths/jobs`에서 토큰을 재검증하고, `oauth_clients.access_token`에서 `company_code`를 역조회해 인가 범위를 결정.

### 6. 「GET/POST 시점에 취득되고 있는 것 아니냐」는 사용자 인식에 대한 답변

- **대체로 맞다.** 토큰은 GET / POST `/api/v1/oauths/authorizations` 호출 시 app0에서 취득해 그 자리에서 `oauth_clients`에 저장한다.
- 보충:
  - external-api가 자체적으로 토큰을 발급하는 것이 아니라 **app0 API에 대한 단순 프록시/중계**다. 실제 발급처는 app0.
  - GET과 POST는 기능적으로 거의 동등하다(인증 정보를 쿼리로 넘기느냐 본문으로 넘기느냐의 차이뿐). 둘 다 DB 저장까지 수행한다.
  - 토큰 취득에는 대상 `client_id`가 `oauth_clients`에 **사전 등록**되어 있어야 한다(미등록이면 403).
  - `expires_in`은 app0 응답에서 받아 반환할 뿐 **DB에는 저장하지 않는다**(유효 기간 관리·자동 리프레시 구조는 이 파일에 없다). 토큰 만료 시에는 다시 GET/POST를 호출하는 운영으로 추측.
  - 인증 시 검증은 별도 경로(app0 `/oauths/jobs` 조회)이므로, app0 측에서 만료된 토큰은 검증 시 401이 된다.

### 7. AI 면접 측(app1-frontend / app1-ai-backend)과의 싱크에 관련될 만한 논점

> ※ 본 조사 시점에서는 external-api 내부만 확인. frontend/backend 측 대조는 하지 않음(의뢰 정리 후 추가 조사 필요).

- **토큰의 저장 단위**: external-api에서는 `oauth_clients`(client_id ↔ company_code ↔ access_token, 1 client = 1 token)로 관리. AI 면접 측이 사용자 단위/세션 단위로 보유하는 경우 입도 차이를 정리해야 한다.
- **유효 기간의 취급**: 본 구현은 `expires_in`을 저장하지 않고 리프레시 구조도 없다. 싱크 대상이 「만료될 수 있는 token」이라면 기한·갱신 트리거 설계가 논점.
- **company_code를 통한 식별 정보 통합**: external-api 측은 `company_code`(FK→companies.code)로 기업을 식별. AI 면접 측과 싱크하는 키가 company_code로 일치하는지 확인 필요.
- **토큰 검증 경로**: 검증은 app0 `/oauths/jobs`에 매번 조회하는 데 의존. AI 면접 측에서 같은 토큰을 사용할 경우, 검증/인가 로직을 공통화할지 external-api를 경유할지가 논점.
- **「기존 token을 싱크」의 방향성**: app0가 이미 발급한 토큰을 AI 면접 측으로 가져오는 것을 상정한다면, 본 엔드포인트(취득→`oauth_clients` 저장)가 연동 지점이 될 수 있다. 다만 현 상태는 client_id 사전 등록이 전제.
- 참고 문서: `app1/services/external-api/docs/api-spec/`(최신 `20260514_AI면접_외부연동API.md` 등)에 외부 연동 API 사양이 있다. 요건 정리 시 참조 권장.

## 구현 방침

> ⚠️ 현시점에서는 확정하지 않는다. 아래는 **논점·확인 필요 사항**으로 정리한 것(단정하지 않고 의문형/미확정). 요건이 굳는 대로 방침을 확정한다.

### 논점·확인 필요 사항

1. **관리 화면의 소재 — 특정 필요**
   - 토큰 갱신 관리 UI는 프런트(app1-frontend / web)에 두는가? external-api 측에 관리용 엔드포인트 + 간이 UI를 추가하는가? 아니면 별도의 관리 기반/리포지토리인가?
   - app0 측 「기업 설정 > 시스템 연동」은 인증 정보의 발급처인데, 여기에 app1의 `oauth_clients` 갱신 기능을 올리는 것을 상정하는가?(별도 관리일 수도 있음)

2. **「인증이 통과되는지」의 판정 방법**
   - app0의 `/oauths/jobs` 검증(`verify_token_with_app0`)을 재사용해 「저장된 토큰이 지금도 유효한지」를 매번 확인하는가?
   - 아니면 단순히 `oauth_clients.access_token`의 유무(NULL 여부)만으로 「미인증/인증 완료」를 표시하는가?
   - `expires_in`은 DB에 저장하지 않으므로 저장된 토큰만으로는 기한을 판정할 수 없는 점을 어떻게 다룰 것인가?

3. **client_secret 입력·보관의 취급**
   - secret은 DB에 저장하는가(재취득 때마다 재사용), 아니면 매번 입력(저장하지 않음)하는가?
   - 저장할 경우의 보안상 주의점(암호화, Secret Manager 등). `oauth_clients` 현재 스키마에 secret 컬럼이 없는 점도 확인 필요.

4. **기존 엔드포인트 재사용 또는 신규 관리용 엔드포인트**
   - 기존 GET/POST `/api/v1/oauths/authorizations`(외부 클라이언트용·인증 불필요)를 관리 화면에서 호출하는 형태로 할 것인가?
   - 아니면 관리자 전용 신규 엔드포인트(관리자 인증 포함 / 감사 로그 포함)를 만들 것인가?
   - 기존 엔드포인트는 미등록 client_id면 403을 반환하므로(행이 없으면 갱신 불가), 「인증 상태 확인」「행이 없을 때의 취급」을 어떻게 설계할 것인가.

5. **당초 제목 「AI 면접에서 싱크」와 이번 요청 「관리 화면에서 토큰 갱신」의 관계 정리**
   - 두 가지가 같은 목표인가, 별개의 단계(1단계=관리 화면에서의 토큰 갱신 운영 / 2단계=AI 면접 측으로의 싱크)인가?
   - 「AI 면접 측(app1-frontend / app1-ai-backend)과의 싱크」가 최종 목적이라면, 관리 화면에서의 토큰 갱신은 그 전 단계의 운영 정비라는 위치인지 확인 필요.

## TODO

- [ ] (미기입)

## 검증

- [ ] (미기입)

## 메모

(미기입)
