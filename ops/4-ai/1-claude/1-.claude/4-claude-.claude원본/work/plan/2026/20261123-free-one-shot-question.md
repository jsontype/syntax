# 一問一答を管理画面で作成する 実装計画

作成日: 2026-11-23
最終更新: 2026-11-26
ステータス: 実装中

## このファイルの役割

採用フローの AI面接ステップで、企業が見出しと質問文を入力して一問一答を追加できるようにする対応の設計・PR 構成・TODO を置く。UI 案は artifact（https://claude.ai/artifact/CxeD5rwepd4KDHzfhLrtbb）。挨拶の編集（[20261023-greeting-text-edit](./20261023-greeting-text-edit.md)）の形式に合わせる。

## 決定事項

| 論点 | 決定 |
|---|---|
| 見出し | 企業が入力する。`job_interview_sections.title` に保存する。50 文字まで（画面と API の 400） |
| 変数 | `{応募者氏名}` だけ置き換える。氏名が無いときは変数と直後の「さん」「様」を消す |
| 使える企業 | 全企業（access_code の条件なし） |
| TTS の版 | 制限しない。v1 で録音済みの音声を流すのは開始の挨拶だけで、途中の質問は全版で文から音声を作る（ilink-frontend `use-create-animation-request.hook.ts` の `prepareGeneratedSpeech`） |
| 深掘り | しない。深掘り設定・生成AIのバージョンは出さない。送られた深掘りの値は無視する。質問数は深掘りなしの枠で数える |
| 面接での動き | 入力した文をそのまま話す（MANUAL・LLM を呼ばない）。回答後は評価せず `ing` に進まず次の質問へ。次も一問一答ならまたそのまま話す |
| section YAML | 作らない。進み方（`start` 1 つで次へ）はコードに持たせる |
| フィードバックレポート・評価 | 対象外（feedback YAML の `sections` に載せない・evaluation_metric にも含めない） |
| 企業向けサマリー（申し送り） | 含める。見出しは `title` を使う |
| マスターの追加 | company-web の seed CSV（`interview-section-masters.csv`）に足す。promptVersion は世代でなく `free_one_shot`。company-web は code だけで引く（`findFreeOneShotSectionMaster`） |
| リリース | 3 リポジトリとも release/20261209 |
| 見出しの重複 | 同じ募集の中でも許す（拒否しない）。見出しは企業が決めるもので、プロダクトでは制限しない。同じ見出しの一問一答はレポートのタブが 1 つにまとまり、面談ログのサマリーは両方に 1 件目のサマリーが出る |
| 企業レポートの「追加見極め内容」 | ilink [#2473](https://github.com/jsontyper/ilink/pull/2473) で一問一答の種類すべてに対応し、一問一答（`free_one_shot`）の判別もそこで足す |

## 設計

### DB（ilink-frontend が正本）

- `job_interview_sections.title`（text, null 可）を足す。一問一答の行だけ値を持つ
- 質問の種類のマスター `free_one_shot`（名前「一問一答」・promptVersion `free_one_shot`・既定の質問文なし・深掘りなし）を seed CSV に足す

### ilink-ai-backend

- モデル `JobInterviewSection` に `title` を足す
- `InterviewConfigResolver`: `free_one_shot` の行は `initial_question`・`title` を残し、行ごとに一意の名前 `free_one_shot_<行のid>` を付ける（同じ code の行は `name` で衝突する: `_find_section` が 1 件目を返す・`asked_questions` で 2 件目の weight が 0 になり `No valid options`）
- `SectionTransitionManager`: 一問一答は `app/yaml/sections/{name}/config.*.yaml` を読まず、`start` 1 つの status_list をコードで持つ。`get_silence_response_prompt_key`・`has_filler_only_as_thinking_time` も YAML を読まない
- `ResponseStrategy._run_response_turn`: 一問一答の `start` は `initial_question` の `{応募者氏名}` だけを置き換えてそのまま話す（氏名が無いときは変数と直後の「さん」「様」を消す）。`START_STATUS_LIST` には入れない（入れるとサマリーの対象から外れる）
- サマリー: 見出しを `title` から引く。`INTERVIEW_SECTIONS[state]["name"]` に無い名前だとサマリー全体の保存が失敗するため、一問一答は `title` を使う。state には 191 文字に切った `title` を入れる
- 一問一答の発話は `section_text` に `title`（無ければ「一問一答」）を持つ。文字起こしの区切り・面談ログのサマリー・レポートのタブの並びがこれで揃う
- evaluation_metric から一問一答を外す
- `interview_question_guides`: `display_name` に `title` を使う

### company-web

- スキーマ同期（`title`）と seed CSV に `free_one_shot`
- sections API（POST/PUT/GET）で `title` を受け取り・返す。`free_one_shot` のときは見出し（50 文字まで）・質問文を必須にし、深掘りの値は無視する
- 一括の PUT /interview-config は `free_one_shot` を 400 で拒否する
- 「質問を追加」に「一問一答を作成」。入力カードは `GreetingEditor` に見出しの入力を足した形（変数は応募者氏名だけ・改行なし）
- 保存後は通常の質問カード（見出しは `title`、タグ「深掘りなし」）。鉛筆で入力カードに戻る

## 出す順番

DB の列（ilink-frontend）→ ai-backend → company-web。company-web が先に出ると、ai-backend の対応前に一問一答を追加でき、その募集の面接が始まらない。

## PR

| リポジトリ | PR | 内容 | base |
|---|---|---|---|
| ilink-frontend | F1 [#6409](https://github.com/jsontyper/ilink-frontend/pull/6409) | `job_interview_sections.title` の migration | release/20261209 |
| ilink-ai-backend | A1 [#2639](https://github.com/jsontyper/ilink-ai-backend/pull/2639) | モデルの `title`・resolver で一問一答の行に一意の名前と `initial_question`・`title` を残す | release/20261209 |
| ilink-ai-backend | A2 [#2640](https://github.com/jsontyper/ilink-ai-backend/pull/2640) | 一問一答の進み方をコードに持たせ、YAML を読まない | release/20261209 |
| ilink-ai-backend | A3 [#2641](https://github.com/jsontyper/ilink-ai-backend/pull/2641) | 一問一答の `start` で入力した文をそのまま話す | release/20261209 |
| ilink-ai-backend | A4 [#2642](https://github.com/jsontyper/ilink-ai-backend/pull/2642) | サマリー・`interview_question_guides` の見出しに `title` を使う | release/20261209 |
| ilink | C1 [#3839](https://github.com/jsontyper/ilink/pull/3839) | スキーマ同期と seed CSV に `free_one_shot` | release/20261209 |
| ilink | C2 [#3840](https://github.com/jsontyper/ilink/pull/3840) | sections API で `title` を扱う | release/20261209 |
| ilink | C3 [#3841](https://github.com/jsontyper/ilink/pull/3841) | 「一問一答を作成」と入力カード | release/20261209 |
| ilink | C4 [#3842](https://github.com/jsontyper/ilink/pull/3842) | 保存・一覧表示・再編集 | release/20261209 |

## TODO

- [x] F1 [#6409](https://github.com/jsontyper/ilink-frontend/pull/6409)
- [x] A1 [#2639](https://github.com/jsontyper/ilink-ai-backend/pull/2639)
- [x] A2 [#2640](https://github.com/jsontyper/ilink-ai-backend/pull/2640)
- [x] A3 [#2641](https://github.com/jsontyper/ilink-ai-backend/pull/2641)
- [x] A4 [#2642](https://github.com/jsontyper/ilink-ai-backend/pull/2642)
- [x] C1 [#3839](https://github.com/jsontyper/ilink/pull/3839)
- [x] C2 [#3840](https://github.com/jsontyper/ilink/pull/3840)
- [x] C3 [#3841](https://github.com/jsontyper/ilink/pull/3841)
- [x] C4 [#3842](https://github.com/jsontyper/ilink/pull/3842)
- [ ] dev で、一問一答を 2 件続けて置いた募集の面接が、入力した文をそのまま話して次へ進むこと
- [ ] dev で、企業向けサマリー・レポートのタブに一問一答が入力した見出しで出ること
- [ ] QA 環境の DB に `free_one_shot` のマスター行があること
- [ ] ilink [#2473](https://github.com/jsontyper/ilink/pull/2473) を進めるときに一問一答（`free_one_shot`）の判別も足す
