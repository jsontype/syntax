# テスト設計ガイドライン

vitest で書くユニットテストの方針。対象は libs / utils / services の関数、hooks、middleware、provider、コンポーネント。E2E（Playwright、`src/e2e/`）は扱わない。

ilink（company-web）と ilink-frontend は同じ構成のガイドラインを持つ。見出しに **【リポジトリ固有】** と付けた節だけがリポジトリごとに違い、それ以外の本文は両リポジトリで同じ。

## 目次

1. 何をテストするか / しないか
2. 実行環境とテストの置き場【リポジトリ固有】
3. テストの書き方
4. 書かないテスト
5. コードをコピーしたときのテスト
6. いつどのテストを実行するか
7. 実行コマンドと実例【リポジトリ固有】
8. チェックリスト

---

## 1. 何をテストするか / しないか

テストは「壊れたら落ちる」ためにある。実装が壊れても通るテスト、実装を変えていないのに落ちるテストは、どちらも保守のコストだけを生む。

| 対象 | テストする内容 | 手段 |
|---|---|---|
| libs / utils / services の関数 | 入力と出力、分岐、境界値 | 純関数のユニットテスト（node） |
| hooks | state の遷移と副作用（どの API をいつ呼ぶか、結果がどう state に反映されるか） | `renderHook`（DOM が要る） |
| middleware | 通す / 弾く / リダイレクトの判定 | `NextRequest` を作って関数を直接呼ぶ |
| provider | 子に渡す値と、初期化時の副作用 | `renderHook` + wrapper |
| コンポーネント（`*.test.tsx`） | **振る舞いだけ**: 操作したときに呼ばれるコールバックと引数、条件によって要素が出る / 出ない、入力が送信内容にどう載るか | `render` + Testing Library |
| 見た目（レイアウト・色・文言・className・DOM 構造） | テストしない | Storybook |

### hook の中の純粋な計算は関数に切り出す

`renderHook` は DOM 環境を要し、node より起動が遅い。hook の中で引数から値を作るだけの計算（選択肢の生成、並べ替え、バリデーション、payload の組み立て）は、hook の外の関数に切り出して node でテストする。`renderHook` で検証するのは、`useState` / `useEffect` / データ取得が絡む **state の遷移と副作用** だけにする。

```typescript
// ❌ 計算しかしていない hook を renderHook で検証する
const { result } = renderHook(() => useGraduationYearOptions({ dbGraduationYear: 2025 }));
expect(result.current).toEqual(EXPECTED_OPTIONS);

// ✅ 計算を関数にして node で検証し、hook は useMemo で呼ぶだけにする
expect(buildGraduationYearOptions({ dbGraduationYear: 2025, currentYear: 2026 })).toEqual(EXPECTED_OPTIONS);
```

現在時刻のような暗黙の入力は引数で受け取る形にすると、`vi.useFakeTimers()` なしで境界値を並べられる。

### テストしやすい設計

テストが書きにくいと感じたら、テストではなく実装の設計を見直す。

| 特徴 | 理由 |
|---|---|
| 単一責任 | 1 つの関数 / hook が 1 つの機能だけを持つと、テストの焦点が定まる |
| 依存の注入 | API・認証・現在時刻を外から渡せると、モックが最小で済む |
| 状態の公開 | `isLoading` / `isReady` のような内部状態が戻り値に出ていると検証できる |
| 副作用の分離 | `useEffect` の中身が関数に切り出されていると、タイミングに依存せず検証できる |

モックの設定が長くなる、複数の責務を 1 本のテストで確かめている、内部状態を覗くために実装を export している、はいずれも設計を見直す兆候。

---

## 2. 実行環境とテストの置き場【リポジトリ固有】

### 実行環境

company-web の vitest は **既定の環境が node**。DOM が要るテスト（`renderHook`・`render`、`document` / `window` / `localStorage` を触るテスト）だけ、ファイルの先頭で happy-dom を指定する。

```typescript
// @vitest-environment happy-dom
import { renderHook, waitFor } from '@testing-library/react';
```

- 指定を忘れると `document is not defined` / `window is not defined` で落ちる。
- DOM が要らないテストには付けない。環境の生成に時間がかかり、テスト全体が遅くなる。
- setup ファイルは無い。`next/navigation` や `next-auth/react` が要るテストは、そのファイルで `vi.mock` する。
- `server-only` を import するモジュールをテストするときは `vi.mock('server-only', () => ({}))` を置く。
- `@prisma/client` の実行時クラス（`Prisma.PrismaClientKnownRequestError` など）を使うテストは、Prisma Client が生成済みでないと落ちる。CI は `prisma generate` してから実行する。

### テストの置き場

| 対象 | 置き場 |
|---|---|
| hook | 同じ `hooks/` に `use-<name>.hook.test.ts` |
| コンポーネント | 同じディレクトリに `<name>.test.tsx` |
| libs | `src/libs/__tests__/` に、`resources/` / `composites/` の構成をなぞって置く |
| utils | `src/utils/__tests__/` |
| middleware | `src/middleware/__tests__/` |
| types に置いた純関数 | 同じ階層の `<name>.test.ts` |

---

## 3. テストの書き方

### 3.1 MECE に分解し、input と expected を列挙する

テストを書く前に、テスト対象の振る舞いを **漏れなく重複なく** 分解し、ファイル先頭のコメントに書く。分解は「正常系 / 異常系」と、その中のシナリオ（初期化時 / 操作時 など）で切る。

```typescript
/**
 * canEditJob のテスト
 *
 * ## 正常系
 * - 自社の募集: 管理者と担当者は編集できる
 *
 * ## 異常系
 * - 自社の募集: 閲覧者は編集できない
 * - 他社の募集: ロールに関係なく編集できない
 * - 削除済みの募集: 編集できない
 */
```

各シナリオの中では、ケースを **input と expected の組の配列** として列挙し、1 つのテスト本体で回す。ケースの追加が 1 要素で済み、抜けている組み合わせが一覧で見える。

```typescript
interface TestCase {
  description: string;
  role: Role; // input は意味が分かる名前にする（input / value にしない）
  isOwnCompany: boolean;
  isDeleted: boolean;
  expected: boolean;
}

const TEST_CASES: TestCase[] = [
  { description: '自社の募集を管理者が編集する', role: 'ADMIN', isOwnCompany: true, isDeleted: false, expected: true },
  { description: '自社の募集を閲覧者が編集する', role: 'VIEWER', isOwnCompany: true, isDeleted: false, expected: false },
  { description: '他社の募集を管理者が編集する', role: 'ADMIN', isOwnCompany: false, isDeleted: false, expected: false },
  // ケースはここに足す
];

describe('canEditJob', () => {
  TEST_CASES.forEach(({ description, role, isOwnCompany, isDeleted, expected }) => {
    it(description, () => {
      // ロール・所属・削除状態の組み合わせで編集可否が決まる
      expect(canEditJob({ role, isOwnCompany, isDeleted })).toBe(expected);
    });
  });
});
```

- **テストの本体が同じなら 1 つの配列にまとめる。** 型を分けて配列を複数作らない。区別は `description` で付ける。
- **テストの本体が違うなら describe を分ける**（初期化時 / 手動実行時 など）。同じケースを複数のシナリオで使うなら、配列を共有する。
- 型を広げるときは `extends` と `TestCase['expected'] & {...}` で継承し、全部を書き直さない。

### 3.2 境界値は基準点からの相対で選ぶ

日付・年度・件数の上限など、ロジックが切り替わる点がある処理は、基準点を決めて **切り替わりの直前・ちょうど・直後** を並べる。中途半端な値（なぜその値なのか説明できない値）を選ばない。

```typescript
// 基準: 現在年 = 2026、選択肢は現在年から +3 年まで
const TEST_CASES: TestCase[] = [
  { description: '現在年-1（過去年を含める境界）', graduationYear: 2025, expected: { ... } },
  { description: '現在年（境界）', graduationYear: 2026, expected: { ... } },
  { description: '現在年+3（範囲の上限）', graduationYear: 2029, expected: { ... } },
  { description: '現在年+4（範囲外）', graduationYear: 2030, expected: { ... } },
  { description: '未設定（null）', graduationYear: null, expected: { ... } },
];
```

0 件・1 件・上限・空文字・`null` / `undefined` も境界値として同じ配列に入れる。

### 3.3 assertion

- **同じセットアップで確かめることは 1 つの `it` にまとめる。** セットアップを繰り返す `it` を何本も並べない。
- **各 `expect` の直前に、何を確かめているかを 1 行で書く。** `it` の名前だけでは、複数の `expect` のどれが何を担保しているか読めない。
- `waitFor` は最後に成り立つ条件 1 つにまとめる。前段の状態は、後段が成り立った時点で成り立っている。
- 戻り値は部分ではなく **全体を `toEqual`** で比べる。部分だけ見ると、余計なプロパティが増えても気付けない。

```typescript
it('マウント時にセッションを初期化し、既存の回答を読み込む', async () => {
  const { result } = renderHook(() => useFormManager(QUESTION_GROUP_ID));

  await waitFor(() => {
    // 既存の回答が state に入る（この時点で初期化は終わっている）
    expect(result.current.values).toEqual({ name: SAVED_NAME });
  });
  // 初期化は制限時間つきで 1 回だけ呼ぶ
  expect(mockInitializeSession).toHaveBeenCalledExactlyOnceWith(TIME_LIMIT);
});
```

### 3.4 モックと expected

- **定義済みの定数・型・純関数をモックで再定義しない。** 実際のモジュールを import する。モックに写した値は、本物の定義が変わっても追従せず、テストだけが古い前提で通り続ける。モックするのは、ネットワーク・DB・認証・時刻のような外部との境界だけ。
- **expected はハードコードする。** テスト対象の定数や関数から expected を組み立てると、実装が壊れたときに expected も一緒に壊れて、テストが通ってしまう。
- テストで使う ID や値は、ファイルの先頭（`describe` の外）に定数で置く。同じ値を複数の箇所に書かない。
- `beforeEach` で `vi.clearAllMocks()` する。`vi.restoreAllMocks()` は `vi.spyOn` で作ったモックしか戻さず、モジュールの先頭で作った `vi.fn()` の呼び出し履歴は残る。

```typescript
// ❌ expected をテスト対象の定数から組み立てる（定数が壊れても通る）
expected: { urls: [MODEL_URL[MODEL_ID], ANIMATION_URL] }

// ✅ expected はリテラルで書く（定数が壊れたら落ちる）
expected: { urls: ['/vrm/female-n1.vrm', '/vrma/pause.vrma'] }
```

### 3.5 hook のテスト

```typescript
// state の変化を待つ
const { result } = renderHook(() => useFeature(), { wrapper });
await waitFor(() => {
  // 取得が終わると一覧が入る
  expect(result.current.items).toEqual(EXPECTED_ITEMS);
});

// state を変える操作は act で包む
await act(async () => {
  await result.current.handleSubmit();
});
// 送信後は入力がクリアされる
expect(result.current.values).toEqual({});
```

API の応答は `mockResolvedValue` / `mockRejectedValue` で成功と失敗を作り、失敗時の state（エラー表示・ローディングの解除）も異常系で確かめる。

---

## 4. 書かないテスト

次のテストは、壊れても落ちない、または実装を変えるたびに落ちるだけで、何も守らない。新しく書かない。見つけたら消すか、振る舞いを確かめる形に直す。

| 書かないもの | 理由 | 代わりに |
|---|---|---|
| `describe.skip` / `it.skip` のまま残したテスト | 実行されず、壊れたまま放置される | 直して有効にするか、消す |
| 中身が空、または `expect` が無いテスト | 何も確かめずに成功する | 消す |
| `if (process.env.X) return;` で本体を飛ばすテスト | その環境変数がある CI では何も確かめずに成功し、件数だけが増える | 実 API / 実 DB に依存するテストは置かない。どうしても置くなら `describe.skipIf(...)` で skipped として数える |
| `expect(typeof x).toBe('function')` / `toBeDefined()` だけのテスト | export されていることしか確かめていない。型チェックで分かる | 呼んだ結果を確かめる |
| 定数・文言・className・DOM の深さを写すテスト | 実装を書き写しただけで、変更のたびに両方を直すことになる | 見た目は Storybook。不変条件（下記）だけテストする |
| テストからしか呼ばれない export 関数のテスト | 本番で使われていないコードを守っている | 関数ごと消す。本番の経路から呼ばれる関数をテストする |
| 計算しかしていない hook の `renderHook` テスト | DOM 環境が要り遅い | 関数に切り出して node でテストする（1 章） |

**不変条件のテストは価値がある。** 「全 scene が一覧に載っている」「key が一意」「全テンプレートの項目にマスターが対応している」のように、定数を足したときに崩れうる関係を確かめるテストは、定数を写すテストとは違う。足し忘れを、値を写さずに検出できる。

```typescript
it('すべての面接シーンが選択肢に載っている', () => {
  // シーンを足したときに選択肢への追加漏れを検出する
  expect(SCENE_OPTIONS.map((option) => option.value).sort()).toEqual([...INTERVIEW_SCENES].sort());
});

it('選択肢の key は一意', () => {
  // 重複すると React の key が衝突し、選択状態が混ざる
  expect(new Set(SCENE_OPTIONS.map((option) => option.key)).size).toBe(SCENE_OPTIONS.length);
});
```

---

## 5. コードをコピーしたときのテスト

hook や関数をコピーして別の画面用に作るときは、**先に共通化し、テストは 1 本にする**。

- コピーした実装と一緒にテストもコピーすると、同じ振る舞いを確かめるテストが複数でき、実行時間と保守のコストだけが倍になる。片方を直したときに、もう片方のテストが古い前提のまま残る。
- 差分が引数や設定で表せるなら、共通の関数 / hook に切り出し、差分を引数で渡す。テストは共通側に 1 本書き、差分の分岐だけをケースとして足す。
- 差分が大きく共通化できない場合でも、共通部分（純粋な計算など）だけは関数に切り出して 1 か所でテストする。コピー先のテストは、コピー元と違う振る舞いだけを確かめる。

---

## 6. いつどのテストを実行するか

### 手元: 変更したファイルに関係するテストだけを実行する

```bash
vitest related <変更したファイル...> --run
```

`related` は import をたどって、渡したファイルに依存するテストを選ぶ。テストファイル自体を渡すと、そのテストも実行する。`--run` を付けないとウォッチモードになり、TTY の無いバックグラウンド実行では終わらない。

### CI

| イベント | 実行範囲 |
|---|---|
| PR（Draft 以外） | `vitest run --changed HEAD^1 --passWithNoTests`。PR の差分から import をたどれるテストだけを実行する |
| PR で `forceRerunTriggers` のファイルを変えたとき | 全件 |
| push（`main` / `release/**`） | 全件 |

- PR の checkout はマージコミットなので、第 1 親（`HEAD^1`）が base の先端になる。
- Draft の PR ではテストの job が動かない。Draft のうちは手元で実行した結果が唯一の確認になる。
- CI は `TZ=Asia/Tokyo` で実行する。日付を扱うテストは、手元でも同じタイムゾーンで確かめる。

### forceRerunTriggers に足すもの

`--changed` は import の依存しかたどらない。**import に現れないのに、テスト全体の結果を変えうるファイル**は vitest 設定の `forceRerunTriggers` に足し、変更したときに全件を実行させる。

- 依存の定義（`package.json`、lockfile、workspace の設定）
- 実行環境（`.node-version`）
- vitest の設定ファイルと setup ファイル
- テストの workflow（`.github/workflows/test.yaml`）
- 生成物の元（Prisma の schema など）

既定値の `**/{vitest,vite}.config.*/**` は設定ファイルのパスに一致しないので、設定ファイルはファイル名で足す。

### `--changed` が拾えないもの

テストが `fs` で読む fixture（CSV・JSON など）と生成物は import のグラフに現れないため、変えても PR の CI では該当テストが動かない。**これらを変えたら、手元で該当テストを `vitest run <テストファイル>` で明示的に実行する。** 取りこぼしは push 後の全件で検出される。

---

## 7. 実行コマンドと実例【リポジトリ固有】

### 実行コマンド

vitest は `services/company-web` で実行する。worktree では `pnpm run` を使わず、`node_modules/.bin/vitest` を直接呼ぶ（pnpm の依存検証が install を走らせ、symlink 先の node_modules を張り替えることがある）。

```bash
cd services/company-web

# 変更したファイルに関係するテスト
./node_modules/.bin/vitest related src/libs/resources/jobs/jobs.server.ts --run

# 1 ファイル（fs で読む fixture を変えたときなど）
./node_modules/.bin/vitest run src/utils/__tests__/applicant-document-sheet/read-sheet.test.ts

# 全件（CI の push と同じ）
TZ=Asia/Tokyo ./node_modules/.bin/vitest run
```

`forceRerunTriggers` は `services/company-web/vitest.config.mts` に置く。

### 実例

| 内容 | ファイル |
|---|---|
| MECE 分解のコメントと input / expected の配列 | `src/middleware/__tests__/csrf-guard.test.ts` |
| 定数から不変条件を確かめる（全テンプレートの項目にマスターがある） | `src/components/features/agenda/recruitment-flow-contents/ai-interview-content/hooks/use-interview-config.hook.test.ts` |

---

## 8. チェックリスト

### 書く前

- [ ] テスト対象はロジック（関数・hook の state と副作用・middleware・provider）か。コンポーネントなら振る舞いだけを確かめているか
- [ ] hook の中の純粋な計算は関数に切り出したか
- [ ] コピーした実装のテストを複製していないか（先に共通化する）
- [ ] 振る舞いを MECE に分解し、ファイル先頭のコメントに書いたか

### 書くとき

- [ ] 各シナリオのケースを input / expected の配列で列挙したか。本体が同じケースは 1 つの配列にまとめたか
- [ ] 境界値を基準点からの相対で選んだか（0 件・上限・`null` を含む）
- [ ] 各 `expect` に意図のコメントを書いたか
- [ ] expected はハードコードしたか。定義済みの定数をモックで再定義していないか
- [ ] 4 章の「書かないテスト」に当たっていないか
- [ ] 実行環境の指定（2 章）は合っているか

### 書いたあと

- [ ] `vitest related <変更ファイル> --run` が通るか
- [ ] fs で読む fixture を変えたなら、該当テストを明示的に実行したか
- [ ] テスト全体の結果を変えうるファイルを足したなら、`forceRerunTriggers` に足したか
