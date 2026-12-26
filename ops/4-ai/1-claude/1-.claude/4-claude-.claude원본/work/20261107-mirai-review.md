# ミライ就活 対応状況レビュー

作成日: 2026-11-07
最終更新: 2026-11-07
ステータス: 対応中

## TODO

| # | 分類 | 画面 | Figma | レビュー | 対応状況 | メモ |
|---|---|---|---|---|---|---|
| 1 | - | マイページ_top | [3952-14259](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=3952-14259&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | お知らせは今回不要、履歴の最大10行は実装が正で、どちらも対応なし。詳細は下記 #1-3 |
| 2 | アカウント情報 | ボタンOFF | [3826-14415](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=3826-14415&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 就活プロフィール4項目（ilink-frontend [#6219](https://github.com/jsontyper/ilink-frontend/pull/6219)・[#6220](https://github.com/jsontyper/ilink-frontend/pull/6220)・[#6221](https://github.com/jsontyper/ilink-frontend/pull/6221)・[#6222](https://github.com/jsontyper/ilink-frontend/pull/6222)）、開いた直後のボタンOFF（[#6223](https://github.com/jsontyper/ilink-frontend/pull/6223)）、白枠の余白（[#6225](https://github.com/jsontyper/ilink-frontend/pull/6225)）、項目順（[#6227](https://github.com/jsontyper/ilink-frontend/pull/6227)）、パンくず末尾（[#6228](https://github.com/jsontyper/ilink-frontend/pull/6228)）、説明文の文字サイズ（[#6229](https://github.com/jsontyper/ilink-frontend/pull/6229)）。フリガナはカタカナが正（AI 面接と共通の統一方針）で対応なし。詳細は下記 #1-3 |
| 3 | アカウント情報 | ボタンON | [3826-14498](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=3826-14498&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 就活プロフィールの選択でもボタンONになる（ilink-frontend [#6222](https://github.com/jsontyper/ilink-frontend/pull/6222)・[#6223](https://github.com/jsontyper/ilink-frontend/pull/6223)）。詳細は下記 #1-3 |
| 4 | チャット画面 / AIと練習する | （模擬面接）質問4問ver（リクルーター、役員面接） | [8689-30355](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-30355&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 先輩やプロの導線（ilink-frontend [#6205](https://github.com/jsontyper/ilink-frontend/pull/6205)）、吹き出しの所要時間（[#6216](https://github.com/jsontyper/ilink-frontend/pull/6216)）、ユーザー吹き出しの角丸（[#6217](https://github.com/jsontyper/ilink-frontend/pull/6217)）。回答済み選択肢の非表示は実装が正。詳細は下記 #4-6 |
| 5 | チャット画面 / AIと練習する | （模擬面接）質問5問ver（現場面接） | [8689-30031](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-30031&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 業界質問の文言・並び順を Figma に合わせた（ilink-frontend [#6204](https://github.com/jsontyper/ilink-frontend/pull/6204)）。詳細は下記 #4-6 |
| 6 | チャット画面 / AIと練習する | （ピンポイント練習）質問2問ver | [3630-12941](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=3630-12941&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 1・2問目の文言（ilink-frontend [#6209](https://github.com/jsontyper/ilink-frontend/pull/6209)・[#6211](https://github.com/jsontyper/ilink-frontend/pull/6211)）、補足文の折り返し（[#6214](https://github.com/jsontyper/ilink-frontend/pull/6214)）。絞り込みの段階は実装が正で対応なし。詳細は下記 #4-6 |
| 7 | - | 先輩やプロに相談する（BEYOND CAFE） | [8689-30835](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-30835&t=zU7Wweo6ueRr9S6l-4) | 未実装 | ✅ | 相談の流れと外部リンク（ilink-frontend [#6205](https://github.com/jsontyper/ilink-frontend/pull/6205)・[#6208](https://github.com/jsontyper/ilink-frontend/pull/6208)）、強調を質問の行だけに（[#6210](https://github.com/jsontyper/ilink-frontend/pull/6210)）、最初の質問文（[#6209](https://github.com/jsontyper/ilink-frontend/pull/6209)）。詳細は下記 #7 |
| 8 | 面接練習終了後 | フィードバックレポート | [8689-17180](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-17180&t=zU7Wweo6ueRr9S6l-4) | 差分あり | 対応中 | 説明文（ilink-frontend [#6213](https://github.com/jsontyper/ilink-frontend/pull/6213)）とパンくず（[#6212](https://github.com/jsontyper/ilink-frontend/pull/6212)）は対応済み。「URLを共有」は設計済み（[#6218](https://github.com/jsontyper/ilink-frontend/pull/6218)）で、認可の PR 群（[#5681](https://github.com/jsontyper/ilink-frontend/pull/5681)〜[#5690](https://github.com/jsontyper/ilink-frontend/pull/5690)）のマージ後に実装。詳細は下記 8〜10 |
| 9 | 面接練習終了後 | Thanksページ | [8689-17153](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-17153&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | 見出し・アンケート・再挑戦ボタンの文言（ilink-frontend [#6215](https://github.com/jsontyper/ilink-frontend/pull/6215)）。ブンナビのバナー・ヘッダー・ボタンの塗りは実装が正で対応なし。詳細は下記 8〜10 |
| 10 | 面接練習終了後 | ダウンロード完了 | [8689-17397](https://www.figma.com/design/cG4yiBqamHufl2mF7tfQSF/ミライ就活?node-id=8689-17397&t=zU7Wweo6ueRr9S6l-4) | 差分あり | ✅ | BEYOND CAFE バナーを追加（ilink-frontend [#6206](https://github.com/jsontyper/ilink-frontend/pull/6206)）。詳細は下記 8〜10 |


## 優先対応（2026-11-07 決定）

先に対応するもの。それ以外の差分は対応要否を後で決める。

### #7 先輩やプロに相談する（BEYOND CAFE）— ✅ ilink-frontend [#6205](https://github.com/jsontyper/ilink-frontend/pull/6205)・[#6208](https://github.com/jsontyper/ilink-frontend/pull/6208)

詳細は下記「確認結果 #7」。チャット最初の選択肢「先輩やプロに相談する」→「どなたに相談したいですか？」→ BEYOND CAFE の LINE への外部リンク2つ（内定者の先輩に相談する／キャリアデザイナーに相談する）を実装する。

### #10 ダウンロード完了 — ✅ ilink-frontend [#6206](https://github.com/jsontyper/ilink-frontend/pull/6206)

詳細は下記「確認結果 #8〜#10」。PDF ダウンロード完了モーダルの見出しの下に BEYOND CAFE バナー（「[ミライ就活 提携] … 内定者の先輩に相談してみる ↗」）を出す。

### #5 模擬面接 5問（現場）— ✅ ilink-frontend [#6204](https://github.com/jsontyper/ilink-frontend/pull/6204)

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 「「基礎レベル」ですね。／どの **業界** にしますか？」 | 「最後に、**志望する業界** を教えてください。」（config:99-100, 113-114） |
| 中 | 業界の順序 一般／金融／IT／製造（2列） | 一般／IT／金融／製造（config:102-105, 116-119） |

### #6 ピンポイント練習 2問

| 重要度 | Figma | 実装 |
|---|---|---|
| 対応なし | 2問（進め方→形式）でピンポイント練習を選ぶとすぐ開始 | 4問。質問内容の絞り込み→カテゴリー／業界→具体的な質問 を経て focused URL へ。「全質問一覧」は `/mypage/questions` へ（config:154-202、hook:61-63）。実装が正のため対応なし（2026-11-07 決定） |
| 高 | 1問目「練習内容を決めるため、2〜4つ質問します。…ご希望の **面接相手** を選択してください。」 | 「あなたに合った面接対策をご案内するため、2〜5つ質問します。／…ご希望の **対策の進め方** を教えてください。」（config:42-46） |
| 中 | 2問目「ご希望の **面接形式** を教えてください。」 | 「どちらの **面接形式** で練習しますか？」（config:52） |

## 確認結果

確認対象: ilink-frontend `origin/release/20261112`（`9cb472b9c`）。20261215 との差はレポートのタブ部品の差し替えのみで、差分結果は同じ

### #1 マイページ_top — 差分あり

描画: `app/(mirai)/mypage/page.tsx` → `components/contents/mirai/top/top.tsx`

| 重要度 | Figma | 実装 |
|---|---|---|
| 対応なし | 「お知らせ」セクション（日付＋件名5件、「お知らせ一覧はこちら」）が面接対策／就活相談と実施履歴の間にある | 無い（`top.tsx:81-136`）。今回不要のため対応なし（2026-11-07 決定） |
| 対応なし | 実施履歴は5行 | `<MiraiHistory />` に limit 未指定で既定10行（`top.tsx:124`、`features/mirai/history/history.tsx:12`）。Figma は実施5回の例のため実装が正（2026-11-07 決定） |
| 対応なし | なし | 期間限定の `SurveyCampaignBanner` を先頭に表示（`top.tsx:78-80`）。キャンペーンのため今回の対応とは関係なし |
| 対応なし | 「レポートURL」ボタンは文字のみ | external-link アイコン付き（`shared/mirai/history-row/history-row.tsx:89`）。外部で開くため実装が正 |

一致: パンくず、見出し、面接対策・就活相談カードの文言とボタン、実施履歴の列見出し、アカウント設定カード、ログアウト、ヘッダーのポップアップ、フッター。

### #2 アカウント情報（ボタンOFF）— 差分あり

描画: `app/(mirai)/mypage/account/page.tsx` → `components/contents/mirai/account/account.tsx` → `features/mirai/name-form/name-form.tsx`

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 「就活の進み具合」チップ4つ（まだ初めていない／情報収集中／選考を受けている／内定がある） | 無い |
| 高 | 「志望企業」チップ3つ（決まっている／候補がいくつかある／まだない） | 無い |
| 高 | 「興味のある企業のタイプ」5段階（大手企業タイプ〜ベンチャー企業タイプ） | 無い |
| 高 | 「興味のある業界（複数選択可）」チップ11個 | 無い。保存 API の body も氏名・学校名・卒業年度のみ（`name-form/hooks/use-update-user-name.hook.ts:36`）。DB 列も無し |
| 中 | 項目順: 氏名（漢字）→よみがな→メール→学校名→卒業年度 | 漢字→フリガナ→学校名→卒業年度→メール（`name-form.tsx:209-214`） |
| 対応なし | 「氏名（よみがな）」、値はひらがな | 「氏名（フリガナ）」、カタカナ表示・カタカナ以外は検証エラー（`configs/enter-name/name-fields.config.ts:16`、`account.tsx:20`）。AI 面接と共通のカタカナ統一（ilink-frontend [#5593](https://github.com/jsontyper/ilink-frontend/pull/5593) 等、`.claude/work/discussion/2026/20260913-name-kana-katakana-normalization.md`）に合わせ実装が正（2026-11-07 決定） |
| 中 | パンくず末尾「アカウント設定」 | 「アカウント情報」（`account.tsx:41`） |
| 低 | 説明文「アカウント情報をの入力欄から…」14px | 「アカウント情報を入力欄から…」16px（`account.tsx:56`） |

一致: 見出し「Account／アカウント設定」、「変更を保存する」と無効色、「マイページに戻る」、メールは表示のみ。

### #3 アカウント情報（ボタンON）— 差分あり

活性条件（`name-form.tsx:135-141, 220`）: 氏名（漢字）・フリガナ・学校名・卒業年度のいずれかが初期値から変わり、検証エラーが無く、保存中でない。保存後は session を取り直してOFFに戻る。変更でONになる点はデザインと一致。

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | チップ・5段階の選択でもONになる | 4項目が未実装なので起きない |
| 中 | 開いた直後はOFF | 卒業年度未登録ユーザーは開いた時点でON。初期値 null に対し画面状態は `?? currentYear` で今年が入るため（`account.tsx:22`、`name-form.tsx:58-60, 139`） |

#1〜#3 要確認:
- 質問4項目は段階リリースで意図的に外したのか（保存先・API が無い）。お知らせ枠は今回不要で対応なし
- よみがな／フリガナ: 実装はカタカナ統一方針。Figma が古い可能性
- パンくず末尾: Figma 内でも見出し「アカウント設定」とポップアップ「アカウント情報」が混在
- 卒業年度未登録時の初期ON: 今年を入れて保存を促す意図ならこのまま、OFF 始まりなら修正
- SP フレーム未照合。見出しアイコンの図柄は未確認

### #4〜#6 チャット画面（AIと練習する）— 差分あり

Figma は 3 ノードとも PC（1440px）のみ。SP フレームは見つからず未比較。

共通差分:

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 最初の選択肢に「先輩やプロに相談する」がある | 無い（#7 と同じ） |
| 対応なし | 回答後も選択肢が残り、選んだものだけ #F5FBFF | 回答すると選択肢を非表示（`chat.tsx:161-162`）。実装が正のため対応なし（2026-11-07 決定） |
| 中 | 形式選択後のユーザー吹き出しは「模擬面接」「ピンポイント練習」 | option.text のまま「模擬面接　15~20分」「ピンポイント練習　5分」（`chat-conversations.config.ts:55-56`、`use-chat-conversation.hook.tsx:76`） |
| 低 | ユーザー吹き出しは四隅とも角丸 15px | `rounded-lg rounded-tr-none`（`chat-bubble.tsx:90`） |

一致: 最終メッセージ「回答ありがとうございました。／それでは面接練習を始めましょう。」、「面接練習を始める」「マイページに戻る」ボタン。

#4 模擬面接 4問（リクルーター／役員）: 上記の共通差分のみ。各ステップの文言・選択肢の順序・遷移先（`trial_recruiter_{basic,advanced}` / `trial_executive_advanced`）は一致
- 要確認: 役員面接は実装では「実践レベル」1択（config:129）。Figma はリクルーターの例のみで役員の表現は確認できない

#5 模擬面接 5問（現場）:

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 「「基礎レベル」ですね。／どの **業界** にしますか？」 | 「最後に、**志望する業界** を教えてください。」（config:99-100, 113-114） |
| 中 | 業界の順序 一般／金融／IT／製造（2列） | 一般／IT／金融／製造（config:102-105, 116-119） |

- 完了: Figma は現場面接を選んだ後の難易度メッセージが「「リクルーター面談」ですね。」（node 8689:30105）。実装の「「現場面接」ですね。」が正で、Figma にコメント済み（2026-11-07）
- 要確認: 業界の並び順の差が 2 列配置の都合か意図か

#6 ピンポイント練習 2問:

| 重要度 | Figma | 実装 |
|---|---|---|
| 対応なし | 2問（進め方→形式）でピンポイント練習を選ぶとすぐ開始 | 4問。質問内容の絞り込み→カテゴリー／業界→具体的な質問 を経て focused URL へ。「全質問一覧」は `/mypage/questions` へ（config:154-202、hook:61-63）。実装が正のため対応なし（2026-11-07 決定） |
| 高 | 1問目「練習内容を決めるため、2〜4つ質問します。…ご希望の **面接相手** を選択してください。」 | 「あなたに合った面接対策をご案内するため、2〜5つ質問します。／…ご希望の **対策の進め方** を教えてください。」（config:42-46） |
| 中 | 2問目「ご希望の **面接形式** を教えてください。」 | 「どちらの **面接形式** で練習しますか？」（config:52） |


### #7 先輩やプロに相談する（BEYOND CAFE）— 未実装（レビュー時点。対応後は上記「優先対応」）

- チャット最初の選択肢は「AIと練習する」のみ（`src/configs/mirai/configs/chat-conversations.config.ts:39-48`）。`先輩やプロ` / `BEYOND` は git 履歴上も一度も実装されていない
- 選択肢の型 `ChatOptionConfig`（`src/configs/mirai/types.ts:63-68`）と `MiraiSelectButton` に外部リンク・アイコンの仕組みが無い
- BEYOND CAFE への導線はマイページトップの「就活相談をする」（`src/components/contents/mirai/top/top.tsx:23,112`、`https://service.beyond-cafe.com/coaching_zen/`）のみ

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 最初の選択肢が「AIと練習する」「先輩やプロに相談する」の2つ | 「AIと練習する」のみ |
| 高 | 次の質問「「先輩やプロに相談する」ですね。どなたに相談したいですか？」 | ステップ無し |
| 高 | 外部リンク選択肢2つ「内定者の先輩に相談する」「キャリアデザイナーに相談する」（補足「BEYOND CAFE の LINE に移動します」、新規タブアイコン付き） | 無し |
| 中 | 遷移先は BEYOND CAFE の LINE | LINE の URL はコードに無い |

要確認:
- 2つのボタンのリンク先 URL（Figma に未設定。同じ LINE か別か）
- 最初の質問文・パンくず末尾は Figma（「2〜4つ質問します」「面接練習をする」）と実装（「2〜5つ」「面接対策をはじめる」）で違うが、実装は 10/31 に Figma 準拠で意図的に変更済み（d4e581f78）。このフレームが古い可能性
- SP フレームは見つからず PC のみ

### #8〜#10 面接練習終了後 — 差分あり

ミライで出る経路: 面接終了 → `/interview/thank-you/<sessionId>`（`src/components/contents/thank-you/thank-you.tsx`）。レポートは `FeedbackReportMirai`（`src/components/contents/mirai/feedback-report/feedback-report-mirai.tsx`）、PDF 成功時に `MiraiReportDownloadedModal`。お試し `/try` は Thanks を経由せず `/try/feedback-report/<id>` へ直行。

#8 フィードバックレポート:

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | タイトル右に「URLを共有」ボタン | 無い。`action` は `PdfDownloadButton` のみ（`feedback-report-mirai.tsx:210-215`） |
| 中 | 改善アドバイス説明文「…提案します。（改行）以下の **例文** を…」 | 「以下の **改善例** を…」、改行無し（`src/configs/mirai/configs/feedback-report-section.config.ts`） |
| 低 | パンくず「実施履歴」 | 「実施履歴一覧」（`feedback-report-mirai.tsx:200`、履歴画面も同じ） |

一致: ヘッダー、診断結果の見出しとメタ情報、タブ、総合評価・行動特性スコア、改善例・もっと見る、フッター、「PDFをダウンロード」。

#9 Thanksページ:

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | ボタン「アンケートに答える」 | 「アンケートはこちら」（`thank-you.tsx:106`）。遷移先は一致。対応中（「アンケートに答える」に変更） |
| 中 | 見出し「**自己PR練習**、お疲れ様でした！」 | 「**模擬面接**、お疲れ様でした！」固定（`thank-you.tsx:78`）。対応中（汎用の「面接練習、お疲れ様でした！」に変更） |
| 中 | 「もう一度**自己PR練習**をする」 | 「もう一度模擬面接をする」→ `/interview-setup/camera-check`（`thank-you.tsx:37,116`）。対応中（「もう一度面接練習をする」に変更） |
| 中 | なし | 「新卒向け就活支援サイトはこちら」＋ Bunnabi バナー（`thank-you.tsx:119-128`）。対応なし（実装が正） |
| 中 | ロゴのみ中央のヘッダー | `InterviewHeader`（ロゴ左寄せ＋ホーム・ヘルプボタン）（`interview-header.tsx:99-118`）。対応なし（実装が正） |
| 低 | 3ボタンとも outline | 「レポートを見る」だけ primary。対応なし（実装が正） |

一致: 本文4行、「レポートを見る」が `/v2/feedback-report/<id>` を新規タブで開く。

#10 ダウンロード完了:

| 重要度 | Figma | 実装 |
|---|---|---|
| 高 | 見出し下に BEYOND CAFE バナー（「[ミライ就活 提携] … 内定者の先輩に相談してみる ↗」） | 無い。モーダルは children を受け取れるが呼び出し側が渡していない（`feedback-report-mirai.tsx:289`） |

一致: モーダル（幅480・×・見出し「面接診断結果をダウンロードしました」）、PDF 成功時に開きオーバーレイで閉じる。

#8〜#10 要確認:
- Thanks の「自己PR練習」: 模擬面接／ピンポイント練習で出し分けるのか共通文言か。自己PR お試しは Thanks を経由しないので Figma の文言で出る経路が無い
- 「URLを共有」と「PDF」の並び順が Figma 内で食い違う（レポート: 共有→PDF、ダウンロード完了: PDF→共有）
- BEYOND CAFE バナーのリンク先 URL（Figma から読めない）
- 「もう一度〇〇をする」の遷移先が `/interview-setup/camera-check` で正しいか（マイページのチャットに戻すべきか）
- SP フレーム未照合
