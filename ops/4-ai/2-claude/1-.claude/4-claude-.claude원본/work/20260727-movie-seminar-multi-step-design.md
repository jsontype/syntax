# 採用フロー「動画説明会ステップの複数化」設計（2026-07-30）

対象 issue: [#2039](https://github.com/jsontyper/wing/issues/2039)（親 [#1648](https://github.com/jsontyper/wing/issues/1648)）
先行設計: `.claude/work/20260725-recruitment-flow-step-identity-design.md`（[#2027](https://github.com/jsontyper/wing/issues/2027)。**本書はその §8-3 を展開したもの**）
関連: [#2038](https://github.com/jsontyper/wing/issues/2038)（AI 面接ステップの複数化）/
[#2031](https://github.com/jsontyper/wing/issues/2031)（プレースホルダー解決失敗でフロー制御が丸ごと無効化される）/
[#2030](https://github.com/jsontyper/wing/issues/2030)（採用フローからのセミナー新規作成。PR #2034 で close 済み）/
[#2035](https://github.com/jsontyper/wing/issues/2035)（公開ブロック。方針見直しで close）

**本書は設計方針であり、コードは 1 行も変更していない。** 実装着手前に §12 の未決事項の合意が要る。

解くべき問題を 1 行で言うと:

> **動画説明会ステップの「中身」（`SeminarInfo`）が募集単位でしか引けず、
> ステップ行との対応が存在しない。** 1 募集に 2 つ置いた瞬間、両方が同じセミナーを指す。

リポジトリ表記:

- `company-web` = `wing/services/company-web`（企業管理画面）— 本書のパスは特記なき限りこのリポジトリの相対パス
- `wing-frontend` = 応募者向けサービス。**Prisma schema の真実源**（`.claude/skills/schema-sync`）

---

## 0. 本書の結論（提案。**未合意**）

| # | 提案 | 内容 |
|---|---|---|
| 1 | **`SeminarInfo.jobRouteUrlId`（nullable・単一カラム `@member-10`）を追加する** | 先行設計 §8-3 の推奨をそのまま採る。`NULL` =「採用フローのステップに紐付かない募集単位のセミナー」と恒久的に定義する。§3 |
| 2 | **URL・ルート形状は一切変えない** | `/movie-seminar/{seminar_access_uid}/1` のまま。ステップごとに別セミナーになれば `seminarAccessUid` が自然に異なるため一意になる。**検証済み。§4** |
| 3 | **「1 募集 = 1 セミナー」の不変条件は明示的に破棄し、「1 `job_route_urls` 行 = 最大 1 セミナー」に置き換える** | 前者は元々どこにも強制されていない（ローカルに 3 件のセミナーを持つ募集が実在）。後者は DB の `@member-10` で強制する。§5 |
| 4 | **migration は 1 本のみ**（`job_route_url_id` 追加 + FK + unique + backfill） | #2027 が 4 本必要だったのに対し、URL 書き換えも unique 撤廃も不要。§6 |
| 5 | **応募者側の `{seminar_access_uid}` 解決を「行ごと」に変える** | `resolveServerSidePlaceholders`（`wing-frontend/src/libs/route-urls-extension.ts:39-58`）は現在 job 単位で 1 セミナーしか解決していない。§4-2 |
| 6 | **`routeControlEnabled: false` の挙動は本 issue では変えない** | #2031 のスコープ。ただし**行単位化は #2031 の発火確率を上げうる**ため、未束縛行への job 単位フォールバックを必ず残す。§9 |

**#2027 との比較で本設計が軽い理由**: #2027 は「URL に新しい識別子を載せる」ため、
URL 書き換え migration・応募者側の動的セグメントページ追加・旧ページの後方互換・1 か月の猶予期間が要る。
本件は**セミナーごとに既に不透明な一意識別子（`seminarAccessUid`）が URL に載っている**ため、
「どのセミナーを指すか」を行単位にするだけで URL が一意になる。**応募者側のページは 1 行も変えなくてよい**（§4-3）。

---

## 1. 現状の整理

### 1.1 同一性の連鎖と、切れている箇所

```
[企業側] 動画説明会ステップ UI（右カラム）
    MovieSeminarContent は companyCode / jobCode しか知らない
        src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:31-32
        （props は type / title / header のみ: :10-19）
          ↓  ①切れている: どのステップかが中身へ渡らない
[企業側] セミナーの取得
    GET /api/companies/{companyCode}/jobs/{jobCode}/seminars
        src/components/.../movie-seminar-content/hooks/use-seminar.hook.ts:33
        → getSeminarInfoByJobId(company, job.id)
           src/libs/seminars.server.ts:325-337  … findFirst + orderBy { id: 'desc' }
          ↓  ②切れている: 募集単位で 1 件しか返らない
[DB]    seminar_infos
    jobId は index のみ。行との対応カラムが無い
        wing-frontend/prisma/schema.prisma:825-849
          ↓  ③切れている: 2 つのステップが同じセミナーを共有
[DB]    job_route_urls 行（= 応募者導線の 1 URL）
    url は '/movie-seminar/{seminar_access_uid}/1' のリテラル（種別から決まる）
        src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:171-172
          ↓
[応募者] 応募開始時のプレースホルダー解決
    job 単位で 1 セミナーを解決し、全行に同じ uid を配る
        wing-frontend/src/libs/route-urls-extension.ts:43-57
          ↓  ④切れている: 2 つのステップの URL が同一文字列になる
[応募者] Route Plan の現在位置特定
    routes.findIndex(url 一致) = 先頭一致
        wing-frontend/src/libs/route-plan-url-sync.ts:41
          ↓  ⑤ 2 つ目に到達できない（#2028 と同型）
```

**①〜⑤のうち、③を直せば④⑤は自動的に消える**（`seminarAccessUid` が別値になるため）。
これが #2027 と決定的に違う点で、#2027 は URL 自体に識別子が無いので④を直すために URL 形式の変更が必要だった。

### 1.2 company-web 側の該当箇所

| # | 箇所 | 現状 | 問題 / 行単位化後 |
|---|---|---|---|
| 1 | `src/libs/seminars.server.ts:325-337` `getSeminarInfoByJobId` | `findFirst({ jobId, companyId, deletedAt: null })` + `orderBy: { id: 'desc' }` | 募集単位で 1 件。**`orderBy` は id 単一キーなので決定的ではある**（非決定なのは応募者側。#1.3 の 14） |
| 2 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/seminars/route.ts:25` | 上記の唯一の呼び出し元。未設定時は `200 / null` を返す（`:26`） | `?jobRouteUrlId=` を受ける。**`null` を返す契約は維持する**（#2034 の作成分岐がこれに依存） |
| 3 | `src/components/features/agenda/recruitment-flow-contents/movie-seminar-content/hooks/use-seminar.hook.ts:10` | query key が `['seminar', companyCode, jobCode]` | **ステップ単位のキーに変える必要がある**（同一募集の 2 ステップがキャッシュを共有してしまう） |
| 4 | 同 `:33` / `:46` / `:71` | GET は job 単位・POST は `/companies/{code}/seminars`・PUT は `.../jobs/{jobCode}/seminars/{seminar.id}` | GET に `?jobRouteUrlId=`、POST に `jobRouteUrlId` を追加 |
| 5 | `src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:10-19`, `:31-32` | `MovieSeminarContent` に `header` しか渡さない | **`jobRouteUrlId` を渡す配管が必要。これは #2027 PR 7 の前提に乗る**（§10） |
| 6 | `src/app/api/companies/[companyCode]/seminars/route.ts:31-46` `POST` | `validateCreateSeminarInfoInput(body)`（`src/libs/seminars.server.ts:34-82`）は `jobId` を**型チェックするだけ**（`:77-79`）。**`body.jobId` が `companyCode` の募集かを検証していない** | `jobRouteUrlId` を足すなら**行のテナント突合が必須**（§5-4。本 issue で新たに見つかった穴） |
| 7 | `src/libs/seminars.server.ts:372-420` `createSeminarInfoWithMovies` | `isOpen: false` 固定（`:392`）。`seminarAccessUid` は `randomUUID()` 仮値 → id 確定後に `generateSeminarAccessUid`（`:248-250`、sha256 64 hex）で UPDATE | `jobRouteUrlId` を受けて insert に含める。2 段書き込みの構造自体は変えない |
| 8 | `src/libs/job-route-urls.server.ts:509-529` `deleteJobRouteUrl` | 行を論理削除するだけ | 束縛されたセミナーが「削除済み行を指したまま」残る（#2027 の孤児 config と同型。§8-4） |
| 9 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/duplicate/route.ts:106-129` | `job_route_urls` の行だけコピーし、**セミナーはコピーしない** | 複製先は動画説明会ステップがあってセミナーが無い状態になる（**現状すでにそう**。§8-5） |
| 10 | `src/components/features/movie-seminar/form/movie-seminar-form.tsx:64,76,128-159` | `/movie-seminar/new` `/copy` `/edit` から `jobId` を選んで POST / PUT | **`jobRouteUrlId` を送らない → NULL のまま。現行どおり動く**（§8-3） |

### 1.3 wing-frontend（応募者）側の該当箇所

| # | 箇所 | 現状 | 問題 / 行単位化後 |
|---|---|---|---|
| 11 | `src/libs/route-urls-extension.ts:43-44` | `{seminar_access_uid}` を含む行が 1 つも無ければ早期 return | 行単位化後もこの早期 return はそのまま使える |
| 12 | 同 `:46` | `getPublishedSeminarInfoByJobId(jobId)` を**1 回だけ**呼ぶ | **job 単位で 1 セミナーしか解決していない。本件の核心** |
| 13 | 同 `:54-57` | 全行を `map` して同じ uid を埋める | **行ごとに別 uid を埋める形へ**（`map` 構造はそのまま使える） |
| 14 | `src/libs/seminars.server.ts:63-86` `getPublishedSeminarInfoByJobId` | `isOpen: true` を `createdAt desc` で取り、`isPublished`（`:28-39`）を満たす先頭 | **`createdAt` は `@member-11Timestamp(0)`（秒精度）で同値が実在するため非決定**（§1.5 で実測）。`id` のタイブレークが要る |
| 15 | 同 `:68-81` の `select`（`route-urls-extension.ts`） | `order / url / flowStep / flowStepType / stepTitle / stepDescription / durationLabel / stepDetail`。**行 id が無い** | 行単位解決には `id` が要る。**`RouteUrlEntry`（`src/types/route-control.ts:1-10`）への型追加は不要**（解決後に落とす。§4-2） |
| 16 | 同 `:84` | プレースホルダー解決失敗で `{ routeControlEnabled: false }` | **本 issue では変えない**（#2031）。ただし発火条件が変わる。§9 |
| 17 | 同 `:92-101` master 経路 | `select` は `order / url` のみ。master 行は募集横断で行識別子を持てない | **ローカルに `{seminar_access_uid}` を含む master 行は 0 件**（§1.5）。実害なし |
| 18 | `src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/page.tsx:58-76` | `fetchSeminarWithMovies(companyCode, uid, jobCode)` で解決し、**セミナーの全動画を描画**。`movie_id` は「入口の整合性チェックのみ」（`:70-71` のコメント） | **変更不要。**セミナーが分かれれば動画セットも自動的に分かれる |
| 19 | `src/libs/seminar-movies.server.ts:35-55` / `src/libs/seminars.server.ts:88-135` `getSeminarInfo` | `where: { seminarAccessUid, companyId, jobId, deletedAt: null }` + `isPublished` でなければ 403（`:127-132`） | **変更不要。**uid は company × job でスコープ済みなので、他募集の uid を貼っても 404 |
| 20 | `src/middleware.ts:118` | `/movie-seminar/:path*` が matcher 対象 | **ルート形状を変えないので影響なし**（#2027 案D を適用した場合は影響が出る） |
| 21 | `src/libs/movie-log.server.ts:52-63` | `MovieLog.seminarInfoId` にセミナー id を記録 | ステップごとにセミナーが分かれれば視聴ログも自然に分かれる。集計側の前提は**未確認**（§13） |

### 1.4 関係テーブルのスコープ

| テーブル | 一意制約 | 実質スコープ | 同種ステップ複数化 |
|---|---|---|---|
| `SeminarInfo`（`wing-frontend/prisma/schema.prisma:825-849`） | `seminarAccessUid @member-10`（`:829`）。`jobId` は `@@index` のみ（`:847`） | 暗黙に「1 募集 = 1 セミナー」だが **DB 制約なし。アプリ側にもガードなし** | 制約上は可。取得側が非決定 |
| `MovieInfo`（同 `:851-870`） | **`@@id([seminarInfoId, id])`**（`:868`） | セミナー単位。`id` はセミナー内で 1 始まりの連番 | セミナーが分かれれば自動的に分かれる |
| `JobRouteUrl`（同 `:190-213`） | `@@unique([jobId, order])` | 行単位（唯一の行単位 id を持つ） | 可（既に複数行を作れる） |
| `JobRouteUrlMaster`（同 `:215-228`） | — | **募集横断**（行識別子を持てない） | プレースホルダーを含む master 行はローカルに 0 件 |

`MovieInfo.id` の採番:
`createSeminarInfoWithMovies` は `i + 1`（`src/libs/seminars.server.ts:414`）、
`updateSeminarInfoWithMovies` は既存最大 id + 1（`:461`）。**URL の `/1` はこの「1 始まり」に依存している**（§4-4）。

**行番号の訂正**: issue #2039 本文と先行設計 §1.4 は `SeminarInfo` を `prisma/schema.prisma:822-846`、
`JobRouteUrl` を `:189-212` と書いているが、`origin/main`（および `release/20260804`）の実際の位置は
**`SeminarInfo` = `:825-849`・`JobRouteUrl` = `:190-213`** で、それぞれ 3 行・1 行ずれている。
本書は実測値を使う。

### 1.5 ローカル DB で確認した実データ（2026-07-30 時点）

`postgresql://localhost:5432/wing`（**SELECT のみ実行。書き込みはしていない**）。PostgreSQL 14.18。
**本番・staging のデータは未確認**（§13）。

**セミナーの重複**

| 観測 | 値 |
|---|---|
| `seminar_infos` 全行 | 10（うち未削除 8） |
| **同一 job に複数の未削除セミナーを持つ募集** | **2 件** — `1d27e2e8…`（id 2 / 3 / 4）・`bf9f1b94…`（id 1 / 5） |
| 削除済み含めた重複 | 3 件（上記 + `0bee8468…` の id 16 / 17 / 18。うち未削除は 17 のみ） |
| セミナーを 1 件以上持つ募集 | 5 件 |
| `movie_infos` 未削除 | 8（セミナー 1→1 件 / 2→3 件 / 4→2 件 / 5→1 件 / 17→1 件）。**id はすべて 1 始まりの連番** |
| `movie_logs` | 1 件（`seminar_info_id = 5`） |

**動画説明会ステップの重複**

| 観測 | 値 |
|---|---|
| `flow_step_type = 'movieSeminar'` の未削除行 | 74 |
| **`movieSeminar × 2` の募集** | **2 件** — `f6f98648…`（行 645 / 663）・`f7f98da9…`（行 804 / 805）。**どちらも `form × 2` と `personalInfo × 2` も併せ持つ**（#2027 の再現データでもある） |
| `movieSeminar` ステップを持つ募集 | 72 |
| `{seminar_access_uid}` を含む未削除行 | **75**（`movieSeminar` 74 + **`flow_step_type IS NULL` が 1 行**: id 12 / job `1d27e2e8…`） |
| `{seminar_access_uid}` を含む `job_route_url_masters` 行 | **0** |

**両者の交差 — ここが一番重要**

| 観測 | 値 |
|---|---|
| `{seminar_access_uid}` を含む行を持つ募集 | 73 |
| **うちセミナーを 1 件も持たない募集** | **68**（= 今この瞬間 `routeControlEnabled: false` になる募集） |
| うちセミナーを持つ募集 | 5 |
| **`movieSeminar × 2` の 2 募集のセミナー数** | **どちらも 0 件** |

`movieSeminar × 2` の 2 募集は、そもそもセミナーが 1 件も無いため
「2 つ目に到達できない」以前に**フロー制御自体が無効**になっている。
issue 本文が引いた「両方が同じセミナーを指す」状態は、
**ローカルには 1 例も存在しない**（複数セミナーを持つ募集は、いずれも `movieSeminar` ステップが 1 つだけ）。
本 issue は「今壊れているデータを直す」ではなく「これから作られる構成を壊れなくする」設計である。

**`getPublishedSeminarInfoByJobId` の非決定性の実証**

```
job_id 1d27e2e8… の未削除セミナー 3 件（id 2 / 3 / 4）の created_at はすべて
'2026-07-10 21:20:24' で同一（seminar_infos.created_at は @member-11Timestamp(0) = 秒精度）
```

現在は id 2 が公開期間切れ・id 3 が `isOpen = false` のため実際に返るのは id 4 で一意だが、
**2 件以上が同時に公開条件を満たすと `orderBy: { createdAt: 'desc' }` は順序を決められない**（#1.3 の 14）。

**企業側の編集対象と応募者側の解決結果の一致**

| job | company-web の編集対象（`id desc`） | 応募者の解決結果（公開中・`createdAt desc`） | 乖離 |
|---|---|---|---|
| `0bee8468…` | 17 | なし（`isOpen=false`） | — |
| `1d27e2e8…` | 4 | 4 | なし |
| `342fe1ff…` | 20 | なし | — |
| `90c2e7c1…` | 19 | なし | — |
| `bf9f1b94…` | 5 | 5 | なし |

**ローカルでは乖離ゼロ**。§7 の backfill が既存の応募者体験を変えないことの根拠になる。
**本番では未確認**（§13）。

---

## 2. 方式の選択肢と比較

前提（先行設計 §2 と共通）: **`decideUrlSyncAction` は pathname のみで照合する**
（`wing-frontend/src/libs/route-plan-url-sync.ts:40-41`）。**クエリパラメータでの識別は使えない。**

### 案S-A ★採用: `SeminarInfo.jobRouteUrlId` を追加し、ステップごとに別セミナーを紐付ける

`seminarAccessUid` は既に `@member-10`（`prisma/schema.prisma:829`）な不透明識別子で、既に URL に載っている。
「どのセミナーを指すか」を行単位にすれば、URL は**現在の形のまま**一意になる。

- 長所:
  - **URL・ルート形状・middleware matcher が一切変わらない**
  - **応募者側のページ（`[seminar_access_uid]/[movie_id]/page.tsx`）が無変更**
  - **migration が 1 本**（additive のみ。URL 書き換えも unique 撤廃も無い）
  - **進行中の応募者の Route Plan が壊れない**（URL 文字列が変わらないため。§8-1）
  - 募集複製が「壊れ方を変えない」（今もセミナーは複製されない。§8-5）
- 短所:
  - 「1 ステップ = 1 セミナー」を新しい不変条件として運用に載せる必要がある（§5）
  - セミナー一覧画面（`/movie-seminar`）に、採用フロー由来のセミナーが混ざって並ぶ（今も同じだが件数が増える）
  - 未束縛（`NULL`）の行が残る間、job 単位フォールバックが必要で、その間は衝突が残りうる（§4-5）

### 案S-B: `{step_access_uid}` をパスに足す — `/movie-seminar/{step_access_uid}/{seminar_access_uid}/1`

#2027 の案D をそのまま movieSeminar にも適用する。

- 長所: #2027 と機構が完全に揃う。セミナーが 1 件しか無くても 2 ステップを区別できる
- 短所:
  - **ルート形状が変わる**。`/movie-seminar/:path*` は middleware matcher 対象（`wing-frontend/src/middleware.ts:118`）
  - `src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/page.tsx` の書き換えと、
    公開版 `movie-seminar/public/[seminar_access_uid]/**`（4 ファイル）との整合が要る
  - URL 書き換え migration（75 行）と旧 URL の後方互換・猶予期間が要る
  - **それでも「2 ステップが同じセミナーを共有する」問題は残る**。ステップは区別できるが中身は同じ
- 評価: **不採用。**ステップ識別はできても本 issue の「両方が同じセミナーを指す」を解かない。
  コストは案S-A より一桁大きい

### 案S-C: `job_route_urls.url` に実 uid を書き込む（プレースホルダーをやめる）

セミナー作成時に `url` を `/movie-seminar/<実uid>/1` へ更新する。

- 長所: 応募者側の解決ステップが不要になる
- 短所:
  - **募集複製が壊れる**。`duplicate/route.ts:121-128` は url をそのままコピーするので、複製先がコピー元の uid を指す
  - セミナーを削除・差し替えるたびに URL の書き戻しが要る（書き漏れ = 応募者の即死）
  - 先行設計 §2 の D-2 で不採用にしたのと同じ理由
- 評価: **不採用**

### 案S-D: 取得側の `orderBy` を決定的にするだけ（対症療法）

`findFirst` の順序を固定して「どのセミナーが編集対象か」だけを決定的にする。

- 長所: DB 変更ゼロ・移行不要。**「編集対象が非決定」だけは直る**
- 短所: 2 つのステップが同じセミナーを指す問題も、2 つ目に到達できない問題も残る
- 評価: **単独では不採用。**ただし §1.3 の 14（`createdAt` 同値による非決定）は
  **案S-A の一部として必ず入れる**（案S-A でも未束縛行のフォールバックで同じ順序に依存するため）

### 比較まとめ

| | **S-A ★** | S-B | S-C | S-D |
|---|---|---|---|---|
| 2 ステップが別の中身を持てる | **○** | ✗ | ○ | ✗ |
| 応募者が 2 つ目に到達できる | **○** | ○ | ○ | ✗ |
| 編集対象が決定的になる | **○** | ✗ | ○ | ○ |
| URL / ルート形状の変更 | **不要** | 必要 | 不要 | 不要 |
| middleware への影響 | **なし** | あり | なし | なし |
| 応募者側ページの変更 | **不要** | 必要（5 ファイル） | 不要 | 不要 |
| migration 本数 | **1** | 2〜3 | 1 | 0 |
| 進行中応募者への影響 | **なし** | あり（猶予期間要） | あり | なし |
| 募集複製 | 現状維持 | 現状維持 | **壊れる** | 現状維持 |
| 実装量 | **中** | 大 | 中 | 小 |

---

## 3. 推奨案の詳細

### **案S-A を採用する。**

1. `SeminarInfo` に `jobRouteUrlId BigInt?`（`@member-10`・FK → `JobRouteUrl.id`）を追加する。
2. 既存セミナーは、募集ごとに 1 件だけ「今その募集で解決される行」へ backfill する（§7）。
3. company-web の取得系を `jobRouteUrlId` で引けるようにし、未指定時は決定的な順序でフォールバックする。
4. company-web の作成系（`POST /api/companies/{companyCode}/seminars`）が `jobRouteUrlId` を受ける。
5. wing-frontend の `resolveServerSidePlaceholders` を**行ごとの解決**に変える。
6. **URL・ルート・middleware・応募者側ページは変更しない。**

### 3.1 `jobRouteUrlId` を nullable にする理由（恒久的に維持する）

`NULL` を「旧データ」の一時的な状態としてではなく、**恒久的に意味のある状態**として定義する。

| NULL になるケース | 恒久 / 一時 | 根拠 |
|---|---|---|
| `/movie-seminar/new` `/copy` から作られたセミナー | **恒久** | 動画セミナー機能は採用フローと独立して存在する。`movie-seminar-form.tsx:76` は `jobId` だけを選ばせる |
| 同一 job の 2 件目以降の既存セミナー | **恒久** | ローカルに 3 件（job `1d27e2e8…` の id 2・3、job `bf9f1b94…` の id 1）。どれを捨てるかを migration で決められない |
| 動画説明会ステップを持たない募集のセミナー | **恒久** | 紐付ける行が存在しない |
| ステップ行が論理削除されたあとのセミナー | **一時（放置）** | §8-4 |

したがって **NOT NULL 化のロードマップは持たない**。
`NULL` の意味は「**採用フローのステップに紐付かない、募集単位の代表セミナー**」と定義する。

### 3.2 `@member-10` を単一カラムにする理由

```prisma
jobRouteUrlId BigInt? @member-10 @member-12("job_route_url_id")
```

Postgres の unique index は NULL 同士を衝突させないため、
「1 行につきセミナーは最大 1 件」を保証しつつ、未束縛セミナーは何件でも共存できる。
`@@unique([jobId, jobRouteUrlId])` にしない理由は、**行 id はグローバルに一意なので `jobId` が冗長**であることと、
「別 job の行に誤って束縛する」事故を単一カラム unique では防げないため
**アプリ側で `(id, jobId, companyId)` の突合を必ず行う**（§5-4）方針を明示するため。

### 3.3 取得側の切り替え方

**company-web** — `getSeminarInfoByJobId`（`src/libs/seminars.server.ts:325-337`）にオプションを足す:

```ts
export async function getSeminarInfoByJobId(
  company: { id: string; code: string },
  jobId: string,
  options?: { jobRouteUrlId?: bigint },
): Promise<SeminarInfoWithMovieInfos | null>
```

優先順位:

| # | 条件 | 返すもの |
|---|---|---|
| 1 | `jobRouteUrlId` 指定あり | その行に束縛されたセミナー。**無ければ `null`**（404 ではない） |
| 2 | `jobRouteUrlId` 指定なし（旧呼び出し） | 未束縛セミナーのうち `id desc` の先頭 → 無ければ束縛済みも含めて `id desc` の先頭 |

**1 で `null` を返すことが重要**。`use-seminar.hook.ts:33-38` は `200 / null` を受けて
「セミナー未作成」として扱い、#2034 の作成分岐に入る。**行単位でも同じ契約を保つことで、
「ステップを開いたらそのステップ用のセミナーを作る」導線がそのまま成立する。**

API は `GET /api/companies/{companyCode}/jobs/{jobCode}/seminars?jobRouteUrlId=1790`。
`route.ts:25` の 1 箇所だけの変更で済む。

**wing-frontend** — `getPublishedSeminarInfoByJobId`（`src/libs/seminars.server.ts:63-86`）を
「job の公開中セミナーを**全部**返す」形に拡張し、呼び出し側で行にマッチさせる（§4-2）。
既存シグネチャを残す場合でも **`orderBy` に `id: 'desc'` のタイブレークを必ず足す**（§1.5 の実測より）。

---

## 4. 「URL を変えなくて済む」ことの検証

**結論: 成立する。ただし条件が 3 つある**（下記 4-5・4-6・4-7）。

### 4-1. 一意性の論証

| 主張 | 根拠 |
|---|---|
| 2 つの動画説明会ステップは別々のセミナーを持つ | `SeminarInfo.jobRouteUrlId @member-10` により 1 行 = 最大 1 セミナー。ステップを 2 つ作れば、それぞれが自分のセミナーを作る（§5-2） |
| 別セミナーなら `seminarAccessUid` は必ず異なる | `seminarAccessUid @member-10`（`prisma/schema.prisma:829`）。生成は `sha256(SALT + companyCode + seminarId)`（`company-web/src/libs/seminars.server.ts:248-250`）で **id が異なれば異なる** |
| 異なる uid なら解決後の URL 文字列が異なる | `/movie-seminar/<uidA>/1` ≠ `/movie-seminar/<uidB>/1` |
| 異なる URL なら Route Plan が一意に照合できる | `decideUrlSyncAction` の `state.routes.findIndex((r) => normalize(r.url) === currentPath)`（`route-plan-url-sync.ts:41`）が 1 つだけマッチ |
| ルート形状が変わらない | パスのセグメント数・型（`[seminar_access_uid]/[movie_id]`）が同一 |
| middleware に影響しない | `/movie-seminar/:path*`（`wing-frontend/src/middleware.ts:118`）は配下すべてを既にカバー |
| uid 形式のガードを通る | `SEMINAR_ACCESS_UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/`（`wing-frontend/src/libs/seminar-access-uid.ts:8`）。64 hex は通る。**未解決の `{seminar_access_uid}` は波括弧のため通らず 400 になる**（fail loud で望ましい） |

### 4-2. `{seminar_access_uid}` の解決をステップ単位にする

**現状は job 単位で 1 セミナーしか解決していない**（`wing-frontend/src/libs/route-urls-extension.ts:46`）。
ここが本設計で唯一の非自明な変更になる。

現状（`:39-58`）:

```
1. どれかの行がプレースホルダーを含むか判定        :43-44
2. getPublishedSeminarInfoByJobId(jobId) を 1 回     :46
3. null なら null を返す（→ :84 で全体無効）        :47-52
4. 全行を map して同じ uid を埋める                 :54-57
```

変更後の形:

```
1. どれかの行がプレースホルダーを含むか判定        （そのまま）
2. その job の公開中セミナーを findMany で全件取得し、isPublished でフィルタ
   → Map<jobRouteUrlId, seminar> と、jobRouteUrlId IS NULL の中から
     決定的順序（createdAt desc, id desc）で選んだ fallback を作る
3. 行ごとに map.get(row.id) ?? fallback で解決する
4. 解決できない行が 1 つでもあれば null を返す      （本 issue では現状維持。§9）
```

- **クエリ回数は増えない**（`findFirst` 相当 1 本 → `findMany` 1 本）
- 行 id を得るために `:68-81` の `select` に `id: true` を足す必要がある。
  ただし **`RouteUrlEntry`（`src/types/route-control.ts:1-10`）には追加しない**。
  解決関数の内部でだけ使い、返す前に落とす。**BigInt がサーバー境界の外に出ない**（#2027 案D-1 と同じ性質）
- master 経路（`:92-101`）は `select` に `order / url` しか無く行 id を持てないが、
  **`{seminar_access_uid}` を含む master 行はローカルに 0 件**（§1.5）。
  master 経路は `fallback` のみで解決する形にし、コメントで制約を明記する

### 4-3. 応募者側ページは無変更でよい

`src/app/(entry)/movie-seminar/[seminar_access_uid]/[movie_id]/page.tsx`:

- `:58` `fetchSeminarWithMovies(companyCode, seminar_access_uid, jobCode)` は
  `getSeminarInfo(company, seminarAccessUid, job.id, ...)`（`src/libs/seminars.server.ts:88-135`）を呼び、
  **uid + companyId + jobId で一意に引く**。行の概念を必要としない
- `:70-76` のコメントどおり、**このページはセミナーの全動画を 1 画面に集約する**。
  `movie_id` は入口の整合性チェックにしか使われない
- したがって「ステップ A はセミナー A の動画群、ステップ B はセミナー B の動画群」が
  **ページ側の変更なしにそのまま成立する**

これが案S-A を選ぶ最大の実利。#2027 は応募者側に動的セグメントページを 3 つ新設し、
旧ページを 1 か月残す必要があった。

### 4-4. 検証で見つかった既存の弱点 — URL の `/1` 決め打ち

`buildNewStepUrls`（`src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:171-172`）は
`/movie-seminar/{seminar_access_uid}/1` を固定で書く。`MovieInfo` の PK は `@@id([seminarInfoId, id])` で
id はセミナー内 1 始まりの連番（`seminars.server.ts:414` / `:461`）。

**セミナーの 1 本目の動画を削除すると（id 2 以降だけが残ると）、`/1` は `page.tsx:64-68` の
`notFound()` に落ちる。** `getSeminarInfo` は `movieInfos: { where: { deletedAt: null } }`（`:107`）で
削除済みを除くため、`find((m) => m.movie_id === 1)` が `undefined` になる。
同様に、#2034 で作られた**動画 0 件のセミナー**も `/1` で 404 になる。

**これは本 issue と独立した既存バグ**だが、ステップ単位でセミナーが増えるほど遭遇確率が上がる。
§12-5 で扱いを決める。

### 4-5. 条件1: 未束縛（NULL）行が 2 つ以上あると衝突が残る

行 A・B ともに `jobRouteUrlId` を持つセミナーが無い場合、両方が同じ `fallback` に解決され、
**URL が再び同一になる**。これは現状と同じ挙動なので「悪化はしない」が、「直らない」。

対策: §5-2 の「動画説明会ステップを追加したら、そのステップ用のセミナーを必ず作る」を
UI 側の不変条件として入れる。既存データについては §7 の backfill が 1 行だけ束縛するため、
`movieSeminar × 2` の既存 2 募集（どちらもセミナー 0 件）は**企業が実際に動画を登録するまで未解決のまま**残る。

### 4-6. 条件2: fallback が「他の行に束縛済みのセミナー」を掴んではいけない

行 A がセミナー S に束縛され、行 B が未束縛のとき、B の fallback が S を掴むと衝突する。
**fallback の母集団は `jobRouteUrlId IS NULL` のセミナーに限定する**（§4-2 の 2）。

その結果、行 B は解決できず `null` → `routeControlEnabled: false` になりうる。
これは §9 で扱う。

### 4-7. 条件3: `seminarAccessUid` の生成が id 依存であること

`generateSeminarAccessUid(companyCode, seminarId)`（`company-web/src/libs/seminars.server.ts:248-250`）は
`sha256('00000' + companyCode + seminarId)` の決定的ハッシュ。
**salt が漏れると `companyCode` + 連番 id から算出できる。**

先行設計 §3.1 はこの方式を「踏襲しない」と決めたが、**既存の `seminarAccessUid` の生成方式を
本 issue で変更する提案はしない**（URL を変えないという本設計の前提が崩れるため）。
新規採番方式への移行は別途判断する（§12-4）。

---

## 5. 「1 募集 = 1 セミナー」の不変条件をどうするか

### 5-1. 現状の確認 — 不変条件は「存在しない」

| レイヤ | ガード |
|---|---|
| DB | **なし**（`SeminarInfo.jobId` は `@@index` のみ。`prisma/schema.prisma:847`） |
| API | **なし**（`POST /api/companies/{companyCode}/seminars` → `validateCreateSeminarInfoInput` は `jobId` の型チェックのみ。`src/libs/seminars.server.ts:77-79`） |
| 共有ライブラリ | **なし**（`createSeminarInfoWithMovies` `:372-420` に重複チェックが無い） |
| UI | **なし**（`/movie-seminar/new` `/copy` は job を自由に選べる。`movie-seminar-form.tsx:76`） |
| 実データ | **破れている**（同一 job に 3 件・2 件が実在。§1.5） |

つまり「1 募集 = 1 セミナー」は**取得側の `findFirst` が暗黙に仮定しているだけ**で、
どこにも書かれていない。

### 5-2. 提案: 不変条件を「行単位」へ置き換える

| 旧（暗黙・破れている） | 新（明示・DB で強制） |
|---|---|
| 1 募集 = 1 セミナー | **1 `job_route_urls` 行 = 最大 1 セミナー**（`jobRouteUrlId @member-10`） |
| — | **1 セミナー = 最大 1 行**（同じ unique の裏返し） |
| — | 1 募集のセミナー数に上限は設けない（**明示的に複数許容へ振る**） |

アプリ側の不変条件（DB では強制しない）:

- 動画説明会ステップを追加したら、**そのステップ専用のセミナーを作る**。
  #2034 の「保存時に無ければ作る」導線をそのまま流用し、`jobRouteUrlId` を付けて作る
- `/movie-seminar/new` `/copy` から作るセミナーは `jobRouteUrlId = NULL`（募集単位の代表）

### 5-3. `createSeminarInfoWithMovies` に job 単位の重複ガードは入れない

issue 本文は「共有ライブラリ側で強制するか」を論点に挙げているが、**入れない**ことを提案する。

理由:

- job 単位の重複ガードを入れると、**本 issue が実現したい「1 募集に 2 つの動画説明会ステップ」が
  そのガードで弾かれる**。目的と矛盾する
- 必要なガードは「1 行に 2 つ目のセミナーを束縛しない」であり、それは
  `jobRouteUrlId @member-10` が DB レベルで担う。アプリ側の重複実装にしない
  （`wing-1/CLAUDE.md`「型・ロジック・定数を複数ファイルに重複定義しない」）
- `createSeminarInfoWithMovies` は `/movie-seminar/new` `/copy` と採用フローの
  **3 つの UI 入口から呼ばれる 1 つの API**（`POST /api/companies/{companyCode}/seminars`）の実体。
  入口ごとに違う不変条件を持たせるより、**引数（`jobRouteUrlId` の有無）で意図を表明させる**ほうが素直

### 5-4. `jobRouteUrlId` を受けるときのテナント突合（**必須**）

`POST /api/companies/[companyCode]/seminars`（`src/app/api/companies/[companyCode]/seminars/route.ts:31-46`）は
現在、**`body.jobId` が `companyCode` の募集であることを検証していない**。
`validateCreateSeminarInfoInput`（`src/libs/seminars.server.ts:34-82`）は `jobId` が非空文字列かを見るだけで、
`findCompanyOrError` の結果と突き合わせていない。

ここに `jobRouteUrlId` を足すと、**他社の行 id を指定して束縛できてしまう**。
したがって作成 API は必ず:

```
1. companyCode → company を解決（既存: :41）
2. body.jobId が company の job であることを検証        ← 現在欠けている
3. body.jobRouteUrlId が指定されていれば、その行が
   (id = jobRouteUrlId AND jobId = body.jobId AND deleted = false) を満たすことを検証
   満たさなければ 400
```

**この 2 は本 issue で新たに見つかった既存の穴**で、`jobRouteUrlId` の追加とは独立に修正する価値がある。
本 issue の PR に含めるか別 issue にするかは §12-3。

### 5-5. 既存の重複データの扱い

| データ | 件数（ローカル） | 扱い |
|---|---|---|
| 募集ごとの「今解決されているセミナー」 | 5 | backfill でその募集の動画説明会行に束縛する（§7） |
| 同一 job の 2 件目以降のセミナー | 3（job `1d27e2e8…` の id 2・3、job `bf9f1b94…` の id 1） | **`NULL` のまま残す。削除も統合もしない。**`/movie-seminar` 一覧からは引き続き見え、編集もできる |
| セミナー 0 件の動画説明会ステップ | 68 募集分 | 何もしない。企業がセミナーを作った時点で束縛される |

**2 件目以降を機械的に削除しない理由**: どれが「本物」かを DB からは判定できない。
job `bf9f1b94…` の id 1（「業務内容の確認」）と id 5（「業務内容のご紹介」）は
どちらも `isOpen = true` で公開期間内であり、名前も内容も別物である。

---

## 6. スキーマ変更案と migration 手順

### 6.1 `prisma/schema.prisma` の差分（wing-frontend が真実源）

```prisma
model SeminarInfo {
  id                          Int       @id @default(autoincrement())
  companyId                   String    @member-12("company_id")
  jobId                       String    @member-12("job_id") @member-11VarChar(191)
  // 採用フローの動画説明会ステップ（job_route_urls の行）との紐付け。
  // NULL は「ステップに紐付かない募集単位のセミナー」（/movie-seminar/new 由来など）を意味し、恒久的に残る。
  // 単一カラム unique により「1 行 : 最大 1 セミナー」を保証する（Postgres は NULL 同士を衝突させない）。
  jobRouteUrlId               BigInt?   @member-10 @member-12("job_route_url_id")   // ← 追加
  seminarAccessUid            String    @member-10 @member-12("seminar_access_uid") @member-11Text
  // ...（他の既存フィールドは変更なし）
  job                         Job          @member-13(fields: [jobId], references: [id])
  jobRouteUrl                 JobRouteUrl? @member-13(fields: [jobRouteUrlId], references: [id])  // ← 追加

  @@index([jobId])
  @@map("seminar_infos")
}

model JobRouteUrl {
  // ...（既存フィールドは変更なし）
  seminarInfo SeminarInfo?   // ← 追加（1 行 : 0..1 セミナー）

  @@unique([jobId, order])
  @@index([jobId])
  @@index([companyId])
  @@map("job_route_urls")
}
```

設計上のポイント:

- **型は `BigInt?`**。`JobRouteUrl.id` は `BigInt @default(autoincrement())`（`prisma/schema.prisma:191`）なので合わせる。
  `SeminarInfo.id` が `Int` であることとは無関係
- **`jobRouteUrlId` は恒久 nullable**（§3.1）。NOT NULL 化のロードマップは持たない
- **撤廃する制約は無い**。`SeminarInfo` には元々 `jobId` の unique が存在しないため、
  #2027 の M3（`@@unique([jobId, flowStepType])` 撤廃）に相当する不可逆な手順が**本件には無い**
- FK の `ON DELETE` は **`SET NULL`** を提案する。`job_route_urls` は論理削除（`deleted` フラグ）が主で
  物理 DELETE は通常発生しないため実質発火しないが、発火したときにセミナーを道連れにしない

### 6.2 wing-frontend 側の migration 発行手順

`prisma/migrations/` の命名規則を実際に確認した結果（2026-07-30 時点）:

- ディレクトリ名 = `<14 桁タイムスタンプ>_<snake_case の説明>` / 中身は `migration.sql` 1 本
- `migration_lock.toml` の provider は `postgresql`
- **`prisma migrate dev` が生成する秒精度のタイムスタンプと、手書きの `HHMM00` 形式が混在**している。
  直近の例: `20260715003101_add_interview_session_scene_type`（自動）/
  `20260720000000_add_entry_movie_question_disqualify_message`（手書き）/
  `20260721170000_add_job_applicant_client_entry_id`（手書き）
- **データ移行を `migration.sql` に直接書く前例がある**:
  `20260721170000_add_job_applicant_client_entry_id`（`ALTER TABLE` → コメント → `UPDATE`）、
  `20260701041950_uemaa_choice_to_selected_choice_ids`（`ADD COLUMN` → backfill → `DROP CONSTRAINT` → `DROP COLUMN`）
- **FK + unique を同時に足す前例**は `20260619110000_allow_multiple_entry_movie_configs_per_job` 等にある

発行する migration は **1 本**:

| | ディレクトリ名（案） | 内容 |
|---|---|---|
| S1 | `<ts>_add_job_route_url_id_to_seminar_infos` | `job_route_url_id` 追加（BIGINT nullable）+ FK + unique index + backfill |

```bash
# wing-frontend で
npx prisma migrate dev --name add_job_route_url_id_to_seminar_infos
#   または .claude/skills/prisma/migrate.sh add_job_route_url_id_to_seminar_infos
```

**生成された `migration.sql` は必ず手で確認し、§7 の backfill `UPDATE` を追記する**
（Prisma は backfill を生成しない）。

`wing-frontend/.claude/skills/prisma/SKILL.md` の「スキーマ変更時の包括チェックリスト」に従い、以下も確認する:

- [ ] `prisma/schema.prisma`
- [ ] `prisma/migrations/`
- [ ] development seed（`prisma/seeds/development/data/*.json`）— **セミナーの seed が `jobRouteUrlId` を必要とするか**は未確認（§13）
- [ ] production seed
- [ ] `prisma/types.ts`（`routeUrls` の型）— 変更不要の見込み（`RouteUrlEntry` を変えないため）
- [ ] `npx prisma generate`
- [ ] wing（company-web）へ schema 同期

### 6.3 company-web への同期手順

`wing-1/.claude/skills/schema-sync/SKILL.md` に準拠。**company-web で `prisma migrate` は使わない。**

```bash
# wing-frontend を main・pull 済みにしてから
cd wing-1/services/company-web
npm run db:setup           # wing-frontend から schema 同期 + prisma generate
git status
git diff services/company-web/prisma/schema.prisma
```

`db:setup` は共有フロントコンポーネント・アセットも同期するため、
**schema 以外の想定外差分が混ざっていないか**を確認してからコミットする。

---

## 7. 既存データ移行

### 7.1 段階

| フェーズ | 内容 | 旧コードでの安全性 |
|---|---|---|
| S1 | `job_route_url_id` 追加（nullable）+ FK + unique + backfill | **安全**（旧コードは新カラムを見ない。取得系は従来どおり `jobId` で引く） |

**URL 書き換えフェーズが存在しない**ため、#2027 の M2（応募者の URL が実際に変わる）に相当する
リスクの高い段階が本件には無い。

### 7.2 どの行にどのセミナーを紐付けるか

**方針: 募集ごとに 1 組だけ束縛する。**

- **行の選び方**: `{seminar_access_uid}` を含む未削除行のうち `(flow_step NULLS LAST, order, id)` で先頭。
  `flow_step_type = 'movieSeminar'` ではなく**プレースホルダーの有無**で判定するのは、
  応募者側の判定（`route-urls-extension.ts:43`）と同形にするため
  （§1.5 のとおり `flow_step_type IS NULL` でプレースホルダーを持つ行が 1 件実在する）
- **セミナーの選び方**: 未削除セミナーのうち `id desc` の先頭。
  これは **company-web が今まさに編集対象にしているセミナー**（`seminars.server.ts:331` の `orderBy: { id: 'desc' }`）
- **2 件目以降のセミナー・2 つ目以降の行は触らない**

### 7.3 backfill SQL

```sql
-- AlterTable
ALTER TABLE "seminar_infos" ADD COLUMN "job_route_url_id" BIGINT;

-- AddForeignKey
ALTER TABLE "seminar_infos"
  ADD CONSTRAINT "seminar_infos_job_route_url_id_fkey"
  FOREIGN KEY ("job_route_url_id") REFERENCES "job_route_urls"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

-- CreateIndex（1 行 : 最大 1 セミナー。NULL は複数許容される）
CREATE UNIQUE INDEX "seminar_infos_job_route_url_id_key"
  ON "seminar_infos"("job_route_url_id");

-- Backfill: 募集ごとに「今 company-web が編集しているセミナー」を
-- 「今その募集で {seminar_access_uid} を解決している先頭の行」へ紐付ける。
-- 2 件目以降のセミナー・2 つ目以降のステップ行は NULL のまま残す。
WITH target_row AS (
  SELECT DISTINCT ON ("job_id") "job_id", "id" AS route_url_id
  FROM "job_route_urls"
  WHERE "deleted" = false AND "url" LIKE '%{seminar_access_uid}%'
  ORDER BY "job_id", "flow_step" NULLS LAST, "order", "id"
),
target_seminar AS (
  SELECT DISTINCT ON ("job_id") "job_id", "id" AS seminar_id
  FROM "seminar_infos"
  WHERE "deleted_at" IS NULL
  ORDER BY "job_id", "id" DESC
)
UPDATE "seminar_infos" s
SET "job_route_url_id" = r.route_url_id
FROM target_row r
JOIN target_seminar t ON t."job_id" = r."job_id"
WHERE s."id" = t.seminar_id;
```

- `DISTINCT ON` により「1 募集につき行 1 件・セミナー 1 件」が保証されるので、unique 制約に違反しない
- 行 id はグローバルに一意なので、別募集の組み合わせ同士でも衝突しない

### 7.4 ローカル DB での dry run 結果（**SELECT のみ実行。書き込みはしていない**）

上記 SQL の `UPDATE` を `SELECT` に読み替えて実行した結果:

| job_id | 束縛する行 | flow_step / type | 束縛するセミナー | is_open |
|---|---|---|---|---|
| `0bee8468…` | 1790 | 2 / movieSeminar | 17 | false |
| `1d27e2e8…` | **12** | – / **NULL** | 4 | true |
| `342fe1ff…` | 2801 | 2 / movieSeminar | 20 | false |
| `90c2e7c1…` | 2771 | 2 / movieSeminar | 19 | false |
| `bf9f1b94…` | 2 | 2 / movieSeminar | 5 | true |

| 確認 | 結果 |
|---|---|
| 束縛される組 | **5 組** |
| `job_route_url_id` の重複 | **0 件**（unique 制約に違反しない） |
| NULL のまま残るセミナー | **3 件**（job `1d27e2e8…` の id 2・3、job `bf9f1b94…` の id 1） |
| プレースホルダー行を持つがセミナーが無い募集 | 68（何も起きない） |
| セミナーはあるがプレースホルダー行が無い募集 | 0 |
| **backfill 前後で応募者の解決結果が変わる募集** | **0**（§1.5 の「編集対象と解決結果の一致」表より） |

`1d27e2e8…` で `flow_step_type IS NULL` の行 12 が選ばれている点に注意。
**`flow_step_type = 'movieSeminar'` を条件にするとこの募集は束縛されず、
応募者側の解決だけがフォールバックに落ちる**ため、プレースホルダー基準にすることが必要。

### 7.5 ロールバック

```sql
ALTER TABLE "seminar_infos" DROP COLUMN "job_route_url_id";  -- FK・index も落ちる
```

S1 は additive なので、**コードを revert しても DB 側は放置して問題ない**
（`wing-1/.claude/skills/release-strategy` の「ロールバック計画」に一致）。

---

## 8. 後方互換

### 8-1. 進行中の応募者

進行中の Route Plan は **sessionStorage にしか無く、企業側の変更に追従しない**
（`wing-frontend/src/app/providers/route-plan-provider.tsx:215`。#2031-2 と同じ根）。

**本設計では URL 文字列が変わらないため、進行中の plan はそのまま有効。**

- 既存の 1 ステップ募集: backfill 後も同じセミナーに解決される（§7.4 の乖離 0 件）
- 応募者側ページ・ルート・middleware が無変更なので、旧 plan の URL がそのまま通る
- **#2027 のような「旧静的ページを 1 か月残す」猶予期間は不要**

唯一の例外は「backfill で束縛したセミナーが、それまで応募者が見ていたセミナーと異なる」ケース。
ローカルでは 0 件だが、**本番では事前に §1.5 の照合クエリで件数を確認する**（§13）。

### 8-2. `getSeminarInfoByJobId` を使っている既存箇所

company-web の非テストコードでの呼び出しは **1 箇所のみ**:

| # | 箇所 | 用途 | 行単位化後 |
|---|---|---|---|
| 1 | `src/app/api/companies/[companyCode]/jobs/[jobCode]/seminars/route.ts:25` | 採用フロー動画説明会ステップの GET | **要変更**（`?jobRouteUrlId=` を透過させる） |

他の取得は `getSeminarInfo(company, seminarId)`（id 直指定。`seminars.server.ts:279`）経由で、
`src/app/api/companies/[companyCode]/seminars/[seminarId]/route.ts:26` と
`src/libs/movie-logs.server.ts:34` の 2 箇所。**いずれも影響なし。**

wing-frontend の `getPublishedSeminarInfoByJobId` の呼び出しも **1 箇所のみ**
（`src/libs/route-urls-extension.ts:46`）。

**#2027 が 9 箇所の呼び出し元を抱えていたのに比べ、影響範囲が桁違いに小さい。**

### 8-3. `/movie-seminar/new` `/copy` `/edit` からの導線

`src/components/features/movie-seminar/form/movie-seminar-form.tsx` は
`jobId` を選択して POST / PUT する（`:76`, `:128-159`）。**`jobRouteUrlId` を送らない → NULL のまま。**
これらの画面は 1 行も変えずに現行どおり動く。

作られたセミナーは「募集単位の代表セミナー」として、
未束縛の動画説明会ステップの fallback に使われる（§4-2）。**これは現状の挙動と同じ。**

### 8-4. ステップ行を削除したときの束縛セミナー

`deleteJobRouteUrl`（`src/libs/job-route-urls.server.ts:509-529`）は行を論理削除するだけなので、
束縛されたセミナーは**削除済みの行を指したまま残る**（#2027 の孤児 config と同型）。

**提案: 何もしない（束縛を残す）。**

- 束縛を外して `NULL` に戻すと、そのセミナーが他の未束縛行の fallback に浮上し、
  §4-6 の衝突を復活させる
- セミナー自体は `/movie-seminar` 一覧（`getSeminarInfos`。`seminars.server.ts:339`。company 単位で
  束縛の有無を見ない）から引き続き見え、編集・削除できる
- 採用フロー画面からは見えなくなるが、それは「そのステップを消した」という操作と整合する

ただし**ステップを消して同じ位置に作り直すと、前のセミナーは戻ってこない**（新しい行 id になるため）。
これを仕様として許容するかは §12-2。

### 8-5. 募集複製

`src/app/api/companies/[companyCode]/jobs/[jobCode]/duplicate/route.ts:106-129` は
`job_route_urls` の行だけをコピーし、**セミナーはコピーしない**（`select` にも `seminarInfo` が無い）。

- **現状**: 複製先は動画説明会ステップがあってセミナーが 0 件 → `routeControlEnabled: false`
- **本設計後**: 同じ。行 id が新規採番されるので束縛も引き継がれない。**悪化しない**

セミナーの複製は `/movie-seminar/copy/[seminarId]` が別途あるが、募集複製とは連動していない。
セミナーごと複製する対応は本 issue のスコープ外（§12-6）。

---

## 9. #2031 との関係

### 9-1. #2031 は本件と独立に残る

`route-urls-extension.ts:84` の
「プレースホルダーが 1 つでも解決できなければ `{ routeControlEnabled: false }`」という設計は、
本設計では**変更しない**。#2031 のスコープ。

### 9-2. ただし failure mode は変わる — 悪化しうる

| | 現状 | 行単位化後（対策なし） | 行単位化後（§4-2 の fallback あり） |
|---|---|---|---|
| セミナー 0 件の募集 | 全体無効 | 全体無効 | 全体無効（変わらず） |
| 1 ステップ + 公開セミナー 1 件 | 正常 | 正常 | 正常 |
| **2 ステップ + 公開セミナー 1 件（1 つだけ束縛済み）** | **正常**（両方が同じ uid に解決。ただし 2 つ目に到達できない） | **全体無効**（未束縛行が解決できない） | **正常**（未束縛行が fallback に解決。衝突は残るが「今より悪くならない」） |
| 2 ステップ + 束縛済みセミナー 2 件（片方が非公開） | — | 全体無効 | 全体無効 |

**行単位化は #2031 の発火条件を増やしうる。**
これを避けるため、**§4-2 の「未束縛行は job 単位 fallback に落とす」は必須**であり、
オプションではない。

### 9-3. 本件で入れるべき最小の #2031 対応

`routeControlEnabled: false` の挙動そのものは変えないが、
**どの行が解決できなかったかを warn ログに出す**ようにする。

現状（`:48-51`）は `jobId` しか出さない:

```
[getRouteUrlsExtension] {seminar_access_uid} を解決できませんでした。jobId=${jobId}。
```

行単位化後は `jobRouteUrlId` / `order` / `stepTitle` を含める。
これは **#2031 が「解決できないステップだけスキップして残りで plan を組む」に進む際の前提**になる
（どの行を落とすかを識別できる必要がある）。

### 9-4. ローカルで観測した #2031 の実際の影響範囲

`{seminar_access_uid}` を含む行を持つ 73 募集のうち、**68 募集がセミナー 0 件**（§1.5）。
つまりローカル環境では **93% の該当募集でフロー制御が丸ごと無効**になっている。

これは #2031 の優先度を判断する材料になる。**本番の比率は未確認**（§13）。

---

## 10. #2027 / #2038 との依存関係

### 10-1. #2038（AI 面接ステップの複数化）— **完全に独立**

| 観点 | 重なり |
|---|---|
| テーブル | `JobInterviewConfig` / `JobInterviewSection` ↔ `SeminarInfo` / `MovieInfo`。**重複なし** |
| URL | `/interview-setup/*` `/v2/interview/*` ↔ `/movie-seminar/*`。**重複なし** |
| middleware | #2038 は `src/middleware.ts:103`, `:113` に影響。本件は `:118` を**変えない** |
| 共通ファイル | `use-recruitment-flow-step.hook.ts` の `buildNewStepUrls`（`:167-181`）。**本件はここを変えない**ので衝突しない |

**どちらを先にやってもよい。並行して進められる。**

### 10-2. #2027（chat / form / personalInfo / entryMovie のステップ同一性）— **部分的に依存**

重なるのは 2 箇所。

**(a) `wing-frontend/src/libs/route-urls-extension.ts` — テキストコンフリクトが確実に起きる**

| | #2027 PR 3 | 本件 |
|---|---|---|
| `:68-81` の `select` | `stepAccessUid` を追加 | `id` を追加 |
| `resolveServerSidePlaceholders`（`:39-58`） | `{step_access_uid}` の置換を**別関数として**追加し、`:43-44` の早期 return を見直す | `{seminar_access_uid}` の解決を行単位に作り替える |

**同一関数を両方が書き換える。**先にマージされたほうに合わせて後発が解決する。
方針が矛盾しているわけではない（どちらも「行ごとに解決する」方向）ので、
**先行設計 §7-5 の「`{step_access_uid}` の解決は `null` を返し得ない別関数にする」を守る限り両立する。**

`{seminar_access_uid}` の解決は `null` を返し得る（セミナーが無い）ので、
`{step_access_uid}` の解決とは**構造的に分離しておく**必要がある。これは #2027 側の設計判断と一致する。

**(b) company-web の右カラムへの `jobRouteUrlId` の配管 — #2027 PR 7 に依存する**

`MovieSeminarContent` に `jobRouteUrlId` を渡すには、以下が前提になる:

| 前提 | 現状 | 誰が直すか |
|---|---|---|
| ステップ id が `job_route_urls` の行 id である | `step-${flowStep}` の合成値。`recruitment-flow.server.ts:34-35` の `select` に `id` すら無い（`:51-57`） | **#2027 PR 7** |
| `RecruitmentFlowContent` が行 id を受け取る | props は `type` / `title` / `header` のみ（`recruitment-flow-content.tsx:10-19`） | **#2027 PR 8**（chat / form / personalInfo 用の配管。movieSeminar も同じ配管に乗る） |

**したがって本件の「企業側 UI を行単位にする PR」は #2027 PR 7 の後にしか着手できない。**

一方、**DB・backfill・応募者側の解決・company-web の API 層は #2027 に依存しない**。
行 id はサーバー側では既に取得できているため。

### 10-3. #2034（採用フローからのセミナー新規作成）— **base ブランチの制約**

PR #2034 は **`release/20260804` にのみマージ済み**（merge commit `316a97af`）で、
**`main` には入っていない**（`git branch -r --contains 316a97af` で確認）。

現在の `main` の `movie-seminar-content.tsx` は:

- `:224` `if (!seminar || isUpdating || pendingResync) return;`
- `:259` `isSaving={isUpdating || pendingResync || !seminar}`

つまり**セミナー未作成時の作成分岐がまだ無い**。

本件の「ステップ単位でセミナーを作る」PR は #2034 の作成分岐を拡張する形になるため、
**#2034 が main に backmerge されるまで着手できない**（または `release/20260804` を base にする）。
release 基点の PR は `Closes` が自動発火しない点にも注意。

### 10-4. 依存関係まとめ

```
                            ┌─ 本件 PR 1（schema + backfill）      … 独立・今すぐ可
                            ├─ 本件 PR 2（schema 同期）            … PR 1 の後
                            ├─ 本件 PR 3（応募者側の行単位解決）    … PR 1 の後。#2027 PR 3 とコンフリクト
                            ├─ 本件 PR 4（company-web API）        … PR 2 の後・独立
                            └─ 本件 PR 5（作成 API + テナント突合） … PR 4 の後・独立

#2027 PR 7（ステップ id を行 id へ）
   └─ #2027 PR 8（編集 UI を行単位へ）
        └─ 本件 PR 6（動画説明会 UI を行単位へ）  ← ここだけ #2027 に依存
             ※ #2034 が base に入っていることも前提

#2038 …………………………………………………………………… 完全に独立
```

**結論: 本件は #2027 / #2038 の完了を待つ必要はない。**
PR 1〜5 は今すぐ着手でき、PR 6 だけが #2027 PR 7・8 と #2034 の後になる。

---

## 11. PR 分割案

`wing-1/.claude/skills/release-strategy` の「安全な追加を先にマージし、既存変更は検証後」に従う。
リスクレベル: **低 = DB の additive 変更・新規ファイル / 中 = 既存コード変更 / 高 = 既存ロジック変更**。

| PR | リポジトリ | 内容 | リスク | 依存 |
|---|---|---|---|---|
| **1** | wing-frontend | **S1 migration**（`seminar_infos.job_route_url_id` 追加 + FK + unique index + backfill）+ `schema.prisma`（`SeminarInfo.jobRouteUrlId` / `JobRouteUrl.seminarInfo`） | 低 | — |
| **2** | wing | **schema 同期**（`npm run db:setup` の差分コミット） | 低 | 1 |
| **3** | wing-frontend | **`{seminar_access_uid}` の行単位解決**（`route-urls-extension.ts` の `select` に `id` 追加・`resolveServerSidePlaceholders` を Map + fallback 方式へ・warn ログに行情報を追加）+ `getPublishedSeminarInfoByJobId` に `id` タイブレーク + テスト | 中 | 1 |
| **4** | wing | **`getSeminarInfoByJobId` に `jobRouteUrlId` オプション**（`seminars.server.ts:325-337`）+ GET `?jobRouteUrlId=`（`jobs/[jobCode]/seminars/route.ts:25`）+ フォールバックの決定的順序 | 中 | 2 |
| **5** | wing | **作成 API が `jobRouteUrlId` を受ける**（`CreateSeminarInput` / `validateCreateSeminarInfoInput` / `createSeminarInfoWithMovies`）+ **`body.jobId` と `jobRouteUrlId` のテナント突合**（§5-4） | 中 | 4 |
| **6** | wing | **採用フロー UI を行単位へ**（`RecruitmentFlowContent` → `MovieSeminarContent` に `jobRouteUrlId` を渡す・`use-seminar.hook.ts` の query key を行単位化・GET/POST に反映） | **高** | 5 + **#2027 PR 7/8** + **#2034 が base にあること** |
| **7** | wing | **E2E**（`src/e2e/specs/pages/recruitment-flow/movie-seminar-content.spec.ts` に「動画説明会ステップを 2 つ作り、片方を編集してもう片方が変わらない」を追加） | 中 | 6 |

マージ順序: `1 → 2 → 3 → 4 → 5 → 6 → 7`。
**3 は 1 の後であれば 2・4・5 と並行可**（別リポジトリ・別レイヤ）。

### 検証方法

| PR | 検証 |
|---|---|
| 1 | ローカル DB で backfill 結果が §7.4 の 5 組と一致すること。`SELECT count(*) FROM seminar_infos WHERE job_route_url_id IS NOT NULL;` = 5。unique 違反が出ないこと。**本番相当のデータでも dry run**（§13） |
| 3 | `route-urls-extension` の unit test に「束縛済み行 / 未束縛行 / 両方が混在 / 公開セミナー 0 件」のケースを追加。**2 行が別々の uid に解決されること**が本 issue の核心なので必須。既存の「セミナー 0 件で `routeControlEnabled: false`」も回帰させないこと |
| 4 | `?jobRouteUrlId=` 指定時に束縛セミナーが返り、未束縛行では `200 / null` が返ること（#2034 の作成分岐が動く前提） |
| 5 | 他社の `jobRouteUrlId` / 他社の `jobId` を渡して 400 になること（§5-4） |
| 6, 7 | 動画説明会ステップを 2 つ作り、片方に動画 A・もう片方に動画 B を登録して**相互に影響しない**こと。応募者として 1 つ目 → 2 つ目 → リロード → ブラウザバックを確認 |

**注意**: company-web の CI 実効ゲートは lint / format:check のみで、tsc・vitest は main 時点で既存 failure がある。
PR 6 のような広範な変更は**ローカルで tsc / vitest を回し、既存 failure との差分**を確認する。

---

## 12. 未決事項（人間の判断が要る論点）

1. **同一募集内で「1 つのセミナーを 2 つのステップから参照する」ユースケースを認めるか。**
   本設計は `jobRouteUrlId @member-10` でこれを禁じる。
   「同じ動画をフローの前半と後半で 2 回見せたい」という要求があるなら、
   セミナーを 2 つ作って同じ動画を登録してもらう運用になる（GCS 上のファイルも 2 重になる）。
   **要求の有無を確認してから unique を確定させたい。**

2. **ステップを削除して同じ位置に作り直したとき、前のセミナーを引き継ぐか。**
   §8-4 の提案は「引き継がない」（新しい行 id なので束縛が切れる）。
   企業から見ると「ステップを消して作り直したら動画が消えた」に見える。
   引き継ぐなら「削除された行に束縛されたセミナーを、同じ `flow_step` の新しい行へ移す」ような
   復元ロジックが要り、複雑さに見合うかの判断が要る。

3. **`POST /api/companies/{companyCode}/seminars` の `body.jobId` テナント突合（§5-4）を本 issue に含めるか。**
   本 issue とは独立した既存の穴だが、`jobRouteUrlId` を足すなら同時に塞がないと危険度が上がる。
   **PR 5 に含めることを提案する**が、セキュリティ修正を機能 PR に混ぜたくないなら別 issue に切る。

4. **`seminarAccessUid` の生成方式（`sha256(salt + companyCode + id)`）を将来変えるか。**
   決定的ハッシュのため salt が漏れれば `companyCode` + 連番 id から算出できる。
   先行設計 §3.1 は `JobRouteUrl.stepAccessUid` でこの方式を「踏襲しない」と決めたが、
   既存の `seminarAccessUid` をどうするかは未決。**本 issue では変えない**（URL 不変の前提が崩れる）。

5. **URL の `/1` 決め打ち（§4-4）を本 issue で直すか。**
   1 本目の動画を削除したセミナー、および動画 0 件のセミナーで `notFound()` になる既存バグ。
   直すなら `job_route_urls.url` を `/movie-seminar/{seminar_access_uid}` にして
   ページ側で先頭動画へフォールバックする形になり、**URL 形式の変更を伴う**ため本設計の前提と衝突する。
   別 issue を提案する。

6. **募集複製時にセミナーも複製するか（§8-5）。**
   現状は複製されず、複製先のフローは応募者側で無効になる。
   #2027 の「複製で config がコピーされない」（先行設計 §1.2 の #9）と同根なので、
   **まとめて 1 つの issue にするのが自然。**

7. **既存の「同一 job の 2 件目以降のセミナー」3 件（§5-5）を運用としてどうするか。**
   本設計は放置する。企業に「使っていないセミナーを削除してもらう」運用を促すか、
   管理画面に「どのステップにも紐付いていないセミナー」を可視化するかは仕様判断。

---

## 13. 未確認事項

本書を書く過程で**確認できなかった**もの。実装前に埋める必要がある。

- **本番・staging の実データ。** §1.5・§7.4 はすべてローカル DB（`localhost:5432/wing`）の観測結果。
  本番で以下を確認してから migration を確定する:
  - 同一 job に複数セミナーを持つ募集の件数と、`movieSeminar × 2` の募集の件数
  - **§1.5 の「企業側の編集対象（`id desc`）と応募者側の解決結果（公開中・`createdAt desc`）の乖離」件数。**
    ローカルは 0 件だが、乖離があると backfill で応募者に見えるセミナーが変わる（§8-1）
  - `{seminar_access_uid}` を含む `job_route_url_masters` 行の有無（ローカルは 0 件。あると §4-2 の master 経路が問題になる）
  - `{seminar_access_uid}` を含むが `flow_step_type` が `movieSeminar` でない行の件数（ローカルは 1 件）
- **`MovieLogsSeminarSummary` / `MovieLogsMovieSummary` の集計が「1 募集 = 1 セミナー」を前提にしていないか。**
  `SeminarInfo` に relation がある（`prisma/schema.prisma:844-845`）が、集計処理の実体は未読。
  1 募集に複数セミナーが正式に存在するようになると、レポートの粒度が変わる可能性がある。
- **`wing-ai-backend` が `seminar_infos` を参照しているか。** 本書では wing / wing-frontend の 2 リポジトリのみ確認した。
- **seed が `SeminarInfo` を作っているか、作っているなら `jobRouteUrlId` が必要か。**
  `prisma/seeds/**` の seminar 関連を未確認（§6.2 のチェックリスト）。
- **`/movie-seminar/copy/[seminarId]` の実装。** `POST /api/companies/{companyCode}/seminars` を使うと推測しているが、
  ページの実体（`src/app/(entry)/movie-seminar/copy/[seminarId]/page.tsx`）は未読。
  `jobRouteUrlId` を送らない前提が正しいかを確認する。
- **#2034 が main に backmerge される時期。** PR 6 の着手可否がこれに依存する（§10-3）。
- **`ON DELETE SET NULL` が実際に発火する経路があるか。**
  `job_route_urls` は論理削除が主だが、物理 DELETE を行うコードが無いことは未確認。
- **Prisma が `BigInt?` の FK（`seminar_infos.job_route_url_id BIGINT` → `job_route_urls.id BIGINT`）を
  migration SQL にどう出力するか。** 生成された `migration.sql` を手で確認する。
- **`route-urls-extension.ts` の既存テストの有無と網羅範囲。** PR 3 の回帰リスクの見積もりに要る。
- **動画 0 件のセミナー（#2034 で作成直後の状態）で `/movie-seminar/{uid}/1` が実際に 404 になること。**
  コード上はそう読める（`page.tsx:64-68`）が、実機未確認（§4-4）。
