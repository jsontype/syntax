# AlloyDB 必須メンテナンス（1 秒未満の瞬断）に対するアプリの耐性調査

作成日: 2026-12-06
最終更新: 2026-12-06
ステータス: 調査完了

## 概要

- AlloyDB の必須メンテナンスで、DB が 1 秒未満止まり、その時点の接続が切れる。
- アプリ側で次の 3 点を確認した。
  1. 接続プールが、切れた接続を捨てて作り直すか
  2. 切断エラーのとき処理をやり直すか（特に夜間のバッチ・ジョブ）
  3. やり直すと困る処理がないか（二重登録など）

### 調査対象と参照ブランチ

読んだのはコードだけで、実際に DB を切断して試してはいない。

| リポジトリ | 参照 |
|---|---|
| ilink-frontend | `origin/main`（456374f59） |
| ilink-ai-backend | `origin/main`（ebcc4b24f） |
| ilink（company-web / external-api） | `origin/main`（7a3c1f62e） |

## 結論

### 接続プールが、切れた接続を捨てて作り直すか

**作り直す。**

- Prisma（ilink-frontend、company-web）は、既定の動作で次のクエリから張り直す。
- SQLAlchemy（ilink-ai-backend、external-api）は `pool_pre_ping=True` を設定済み。
- 失敗するのは、切断の瞬間に DB を使っていた処理だけ（詳細は①）。

### 切断エラーのときに、処理をやり直すか

**アプリ側ではやり直さない。**

- DB エラーをリトライする実装は、どのリポジトリにもない。
- API はエラーを返して終わる。やり直すかどうかは、利用者の再操作か、呼び出し元の再送次第。
- バッチはジョブの中ではやり直さない。
  - 自動提出は、セッションごとの失敗をログに出して次へ進み、ジョブは正常終了する。
  - それ以外のバッチは、例外が出たタスクで残りを飛ばして異常終了する。
- 定期実行のバッチは、次の回で未処理分を拾い直す作りになっている（詳細は②）。

### やり直すと困る処理がないか

**DB の二重登録は、ほぼ起きない作りになっている。** 重複を確認する処理か一意制約で防いでいる。

**ATS への webhook は二重に送られうる。** 該当するのは次の 3 か所（詳細は③）。

- 自動提出バッチ
- 結果画面の「提出」ボタン
- ai-backend から Sonar への送信

webhook を送ったあと「提出済み」を DB に書く前に切断されると、次の実行や押し直しで同じ webhook がもう一度送られる。

**応募者への案内の SMS・メールが届かないままになりうる。** external-api で応募者を登録した直後に切断されると、登録だけが残って案内は送られない。再登録しても「既存」と判定され、案内は送られないまま（詳細は③）。

### そのほか

- **今回のメンテナンスのために必須のアプリ対応はない。** 上の webhook の二重送信は、瞬断がちょうど送信と DB 更新のあいだに入った場合だけ起きる。
- ai-backend の要約・フィードバック作成は、LLM を待つあいだも DB 接続を持ち続ける。そこで切れると保存に失敗し、作り直しになる（LLM の費用が無駄になるだけで、二重保存にはならない）。
- ilink-frontend には、`new PrismaClient()` を個別に作る箇所が多い。瞬断とは関係ないが、接続数の面では別のリスクになる。

## ① 接続プールは切れた接続を捨てて作り直すか → OK

| サービス | クライアント | 設定 | 判定 |
|---|---|---|---|
| ilink-frontend | Prisma 6.2.1 | `prisma/schema.prisma:7-10` は `url = env("DATABASE_URL")` だけ。`src/libs/prisma.ts:3-15` はシングルトン | OK（Prisma の既定の動作） |
| company-web | Prisma 6.19.3 | `src/libs/prisma.ts:3-5` の `new PrismaClient()`（設定なし） | OK（Prisma の既定の動作） |
| ilink-ai-backend | SQLAlchemy（同期）+ psycopg2 | `app/core/database.py:19-23` の `pool_pre_ping=True, pool_recycle=3600` | OK |
| external-api | SQLAlchemy（同期） | `app/core/database.py:19-23`。設定は ai-backend と同じ | OK |

- Prisma のクエリエンジンは、切れた接続を次のクエリで張り直す。実行中だったクエリだけが P1017 / P1001 で失敗する（ライブラリの挙動からの推測）。
- SQLAlchemy は切断エラーで接続を無効にし、プールを捨てる。次に接続を借りるときは pre_ping で確認する。
- ilink-frontend には、`new PrismaClient()` を個別に作る箇所が別にある。
  - ATS ルート: `src/app/(ats)/{aol,rpm,sonar,sonar/v2}/route.ts:6-7`（モジュールの読み込み時に作る）
  - ATS webhook: `src/services/ats/{aol,iweb,kanrikun,rpm,sonar}/webhook.ts`（呼ぶたびに作る）
  - Sonar の PDF アップロード: `src/services/ats/sonar/file-upload.ts:104, 394`
  - 自動提出: `src/services/batch/auto-submission.ts:68`、`src/services/batch/auto-submission-days.ts:37`
  - バッチの入口: `scripts/batch/minutely/{entry-movie-analysis-recovery,interview-post-process}.ts:15`、`scripts/batch/monthly/import-postal-code.ts:293`
  - 瞬断への耐性には影響しないが、接続数の面では別のリスクになる。

## ② 切断エラーのとき処理をやり直すか → アプリ側のリトライはない

- DB エラー（P1001 / P1017 / ECONNRESET / 57P01 / OperationalError）をリトライする実装は、どのリポジトリにもない。
  - **ilink-frontend**: `$extends`、p-retry、これらのエラーコードの捕捉はない。API は catch して 500 を返すだけ（例: `src/app/api/user-form-responses/route.ts:163-166`）。
  - **ilink-ai-backend / external-api**: tenacity や backoff はなく、`OperationalError` も捕捉していない。リトライがあるのは次の 2 つだけ。
    - LLM の呼び出し（`app/utils/llm_invoke.py`）
    - 招待コードの衝突（external-api `app/services/job_applicants/main.py:242`）
  - **company-web**: ブラウザ側の react-query は、クエリ（GET）だけを 3 回まで再試行する（`src/app/providers.tsx:47-50`）。mutation は再試行しない。
- ilink-frontend のバッチ（`scripts/batch/main.ts:78-93`）はタスクを順に実行する。例外が 1 つでも出ると残りを飛ばして `process.exit(1)` で終わる。ジョブの中でのリトライはない。
  - ただし自動提出（`src/services/batch/auto-submission.ts:164-184`）は、セッションごとの失敗を catch して次のセッションへ進む。失敗はログに出るだけで、ジョブは正常終了する。
  - 自動提出が異常終了するのは、対象を探すクエリなど、セッションのループの外で失敗したときだけ。

### ilink-frontend のバッチ一覧（`scripts/batch/main.ts:8-50`）

| バッチ | 本体 | 途中で切れて再実行したとき |
|---|---|---|
| minutely / daily `auto-submission` | `src/services/batch/auto-submission.ts` | **リスクあり**（③-1） |
| minutely `entry-movie-analysis-recovery` | `src/services/batch/entry-movie-analysis-recovery.ts` | OK。ai-backend の recover へ投げ直すだけで、二重実行の判定は ai-backend 側にある（:2-6） |
| minutely `interview-post-process` | `src/services/batch/interview-post-process.ts` | OK。足りない成果物だけを呼び（:243-249）、試行回数に上限がある（:104-117, 159） |
| monthly `import-postal-code` | `scripts/batch/monthly/import-postal-code.ts` | OK。全件の洗い替えを 1 トランザクションで行う（:276-284）ので、切れたらロールバックされる |

## ③ やり直すと困る処理

### リスクあり

1. **自動提出バッチによる ATS への webhook 二重送信**（ilink-frontend `src/services/batch/auto-submission.ts:495-530`）
   - 処理の順番:
     1. planned の件数を数える
     2. ATS へ webhook・PDF を送る（トランザクションの外）
     3. `updateMany` で planned を submitted にする
   - 2 と 3 のあいだで切断されると planned のまま残り、次の回で同じ webhook をもう一度送る。
   - 分次の設定（`scripts/batch/minutely/auto-submission.ts:12-110`）は 8 件すべて RPM（ソラスト）。RPM への送信は応募者情報を更新する API（`src/services/ats/rpm/webhook.ts:47-`）なので、同じ内容が上書きされるだけで済む可能性がある。受け側の挙動は未確認。
   - 日次は管理画面の設定と config（`scripts/batch/config/auto-submission.ts`。RPM と AOL）から対象を決める。管理画面の設定次第で、ほかの ATS も対象になる。
   - Sonar の PDF は `atsFileSyncStatus==='success'` で重複を避けている（:580-588）。webhook 本体には重複を防ぐ仕組みがない。
   - `updateMany` のあとの `completeAwaitingFlowSessionOnSubmission`（:527）が失敗した場合、次の回は plannedReports=0 で早く return する。そのためフローが awaiting のまま残る（推測）。
2. **結果画面の「提出」ボタン**（ilink-frontend `src/components/contents/interview-results/recruitment-flow/hooks/use-interview-submission.hook.ts:130-147`）
   - webhook を送ってから `saveReportSubmissionState('submitted')` を呼ぶ。後者が 500 になるとボタンが押せる状態に戻り、押し直すと webhook がもう一度送られる。
   - custom-result 系も同じ順番（`result-with-submission.tsx:250`、`solasto_v2/result.tsx:232` など）。
3. **ai-backend から Sonar への webhook**（ilink-ai-backend `app/api/v1/interview_summary.py:128-136`）
   - `summarize_interview` は、要約が保存済みのときも、その report ID を返す（`app/services/interview_summary/main.py:549-556`）。
   - そのため、要約の作成がもう一度呼ばれると `enable_webhook` なら webhook をもう一度送る。送信済みの記録はない。
   - `enable_webhook: true` で呼ぶのは、面接画面で受験上限が 1 回の募集のときだけ（ilink-frontend `src/components/contents/interview-screen/hooks/use-request-feedback-analytics.hook.ts:157-165`、mobile 版も同じ）。バッチ（`interview-post-process.ts:399`）と company-web の再解析は `false` で呼ぶ。
   - つまり再送が起きるのは、ブラウザが作成依頼をもう一度出したときに限られる。DB の瞬断とのつながりは弱い。
   - `app/services/ats/sonar/webhook.py:199-` は、タイムアウトでも最大 MAX_RETRIES 回送り直す。先方が受け取っていても重複しうる。
4. **応募者への案内の SMS・メールが届かないままになる**（external-api `app/services/job_candidate_csv/main.py:333-343`）
   - 応募者の登録は `app/services/job_applicants/main.py:187` で commit され、案内の送信はそのあとに行う。
   - 案内は新規作成のときだけ送る（`job_candidate_csv/main.py:343` の `job_candidate.created`）。
   - commit の直後に切断されると、登録だけが残って案内は送られない。ATS が再登録しても既存と判定される（`job_applicants/main.py:120-122`）ので、案内は送られないまま。
   - 二重送信と違い、応募者に案内が届かない側に倒れる。commit 後に DB を読み直すところで失敗する点は SQLAlchemy の既定動作からの推測で、動かしては確かめていない。

### 影響が小さい

- **ai-backend の要約・フィードバック作成が、LLM を待つあいだも DB 接続を持ち続ける**
  - `POST /interview_summary/`（`app/api/v1/interview_summary.py:93-`）は次の流れで動く。
    1. DB を読む（:106 の `has_enough_answered_turns`、`main.py:549`）
    2. 数十秒以上 LLM を呼ぶ
    3. 最後に `main.py:606` で commit する
  - feedback_report も同じ形（`feedback_report/main.py:234-` で読み、433 で commit）。
  - この間に切断されると commit が失敗し、生成し直しになる。二重保存にはならず、LLM の費用が無駄になるだけ。
- **external-api の募集終了メール**
  - `notification_logs.has_sent`（external-api `app/services/job_candidate_csv/main.py:397`）で重複を防いでいる。
  - 送信直後、記録を書く前に切断された場合だけ、二重に送られうる（推測）。

### 問題なし

- **回答の保存**（ilink-frontend `src/app/api/user-form-responses/route.ts:127-160`）
  - findFirst のあと create し、重複なら 409 を返す。
  - DB の一意制約はない（`UserFormResponse` は `@@index` だけ）。それでも瞬断だけなら 409 か 1 行に収まる。
- **提出状態の更新**（`src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts:61-91, 145-186`）
  - トランザクションの中で、既存があれば update、なければ create する。`InterviewReport.sessionId` は `@unique`。
- **要約の保存**（ilink-ai-backend `app/services/interview_summary/main.py:549-556, 587-597`）
  - 保存済みなら生成をスキップし、保存の直前にも既存を確認する。
  - report 行は `with_for_update` でロックして使い回す（:1481-1494）。[#2430](https://github.com/jsontyper/ilink-ai-backend/pull/2430) で直っている。
- **1 トランザクションで commit が 1 回のもの**: 要約の作り直し `PUT /update/`（`main.py:625-`）、フィードバック（`feedback_report/main.py:384-433`）、評価指標（`evaluation_metric/pipeline.py:394-405`）。
- **応募動画の解析**（`app/api/v1/entry_movie/analysis.py:117-201`）
  - 状態・試行回数・`STALE_THRESHOLD` で受け付けるかを判定する。
  - 文字起こしと要約は、完了済みならスキップする（`app/services/entry_movie/transcription_service.py:122`、`app/services/entry_movie/summary_service.py:168`）。
- **応募者登録の重複**（external-api `app/services/job_applicants/main.py:95-140`）
  - 部分 unique index と IntegrityError の処理で、既存を返す。応募者が二重に登録されることはない（案内の送信は③-4）。
- **メール送信**（ilink-frontend）
  - SES 送信は `src/app/api/auth/signup/route.ts:6`（既存ユーザー向けの案内）だけ。二重に届いても実害は小さい。

## TODO管理

### アプリ（任意・別起票）
- [ ] ATS webhook の二重送信を防ぐ。送信の前に送信中として記録するか、送信済みを記録する。対象は自動提出バッチ・提出ボタン・ai-backend の Sonar webhook
- [ ] external-api の応募者登録で、案内を送れなかった応募者を拾い直せるようにする（送信の記録が無い新規登録を再送の対象にする等）
- [ ] ai-backend の要約・フィードバック作成で、LLM を呼んでいるあいだは DB 接続を返す
