# Figma에서 구현할 때의 바꿔 읽기

Figma MCP(권장)의 출력이나 Dev Mode의 코드로 구현할 때 company1-component의 클래스와 props로 바꿔 읽기 위한 가이드다. 값은 app1-frontend가 쓰는 `@company1-inc/component-ui` 1.23.1 기준이다.

Figma MCP의 출력(`get_design_context`의 코드)은 참고용 코드다. 그대로 붙여 넣지 말고 이 가이드의 표로 바꿔 읽는다.

> **전제: Tailwind CSS v3와 company1-component v1 계열용이다.** Tailwind CSS v4 프로젝트(company1-component v2)에 복사해서 쓰지 않는다. 둥근 모서리 등의 클래스명이 v3와 v4에서 다르므로, 이 가이드대로 쓰면 화면이 어긋난다.

## 기본 방침

- **Figma를 기준으로 한다.** 다만 company1-component의 공개된 props나 부품 조합으로 낼 수 없는 모양은 **구현(company1-component의 표준)을 기준으로 한다**. `className`으로 덮어쓰거나 부품을 쓰지 않는 우회는 하지 않는다
- **Figma MCP의 출력이나 Dev Mode에 나오는 px·색 값을 그대로 쓰지 않는다.** 먼저 스타일 이름과 변수명을 보고 아래 표에서 클래스로 바꿔 읽는다. px는 바꿔 읽은 결과가 맞는지 확인하는 데 쓴다
- Figma 컴포넌트에 대응하는 부품이 있으면 반드시 그 부품을 사용한다([lessons-learned.md](lessons-learned.md)「company1-component를 우선한다」)

## 바꿔 읽는 절차

1. Figma의 컴포넌트 이름으로 사용할 부품을 정한다
   - company1 라이브러리(`company1_Component`)의 부품은 Figma와 코드에서 이름이 같다(`Button`, `Tab`, `PasswordInput` 등)
   - 사용 중인 버전에 그 부품이 있는지는 타입 정의 `node_modules/@company1-inc/component-ui/dist/index.d.ts` 끝의 `export { ... }`로 확인한다. 없으면 직접 만들기 전에 확인을 받는다
   - 이름이 `_`로 시작하는 부품은 프로덕트 쪽에서 조립한 부품인 경우가 많다. company1 부품이 아니므로 먼저 `src/components/`의 기존 구현을 찾는다
2. 글자는 텍스트 스타일 이름을 `typography-*`로 바꿔 읽는다(→ 글자)
3. 색은 변수명을 컬러 토큰 클래스로 바꿔 읽는다(→ 색)
4. 여백은 px를 4로 나눠 Tailwind 값으로 만든다(→ 여백). 둥근 모서리는 변수명을 그대로 클래스로 쓴다(→ 둥근 모서리)
5. 아래 「Figma 값을 그대로 쓰지 않는 곳」에 해당하지 않는지 확인한다

## 글자

Figma MCP의 출력이나 Dev Mode에서는 텍스트의 스타일 이름(예: `Body/Body16_Regular`)을 확인할 수 있다. 스타일 이름을 소문자로 바꿔 이어 붙이고 `typography-`를 붙인다.

| Figma 텍스트 스타일 | 클래스 | 크기 / 굵기 / 줄 간격 |
| --- | --- | --- |
| `Heading/H1` 〜 `Heading/H5` | `typography-h1` 〜 `typography-h5` | 32 / 24 / 20 / 16 / 14px、Bold |
| `Body/Body16_Regular`, `Body/Body16_Bold` | `typography-body16regular`, `typography-body16bold` | 16px, 줄 간격 180% |
| `Body/Body14_Regular`, `Body/Body14_Bold` | `typography-body14regular`, `typography-body14bold` | 14px, 줄 간격 171% |
| `Body/Body13_Regular`, `Body/Body13_Bold` | `typography-body13regular`, `typography-body13bold` | 13px, 줄 간격 153% |
| `Body/Body12_Regular`, `Body/Body12_Bold` | `typography-body12regular`, `typography-body12bold` | 12px, 줄 간격 133% |
| `Label/Label16_Regular` ~ `Label/Label11_Bold` | `typography-label16regular` ~ `typography-label11bold` | 16 / 14 / 13 / 12 / 11px, 줄 간격 100% |

- 스타일 이름에 `_`가 있든 없든(`Body16_Regular` / `Body16Regular`) 같은 클래스가 된다
- **스타일 이름만으로 굵기를 정하지 않는다.** 스타일 이름이 `Regular`여도 굵기만 변수로 Bold로 지정한 경우가 있다. Figma의 굵기(`font-weight`)가 700이면 `bold` 클래스를 쓴다
- `text-sm`, `text-[13px]`, `font-bold`, `leading-[1.71]` 같은 순수 Tailwind로 조립하지 않는다

## 색

Figma MCP의 출력이나 Dev Mode에서는 색의 변수명(예: `Tokens/Text/Text01`)을 확인할 수 있다. 변수명의 마지막 부분을 camelCase로 바꾸고 용도 접두사를 붙인다.

| Figma 변수 | 클래스 |
| --- | --- |
| `Tokens/Text/Text01` | `text-text01` |
| `Tokens/Background/UiBackground01` | `bg-uiBackground01` |
| `Tokens/Border/UiBorder01` | `border-uiBorder01` |
| `Tokens/Interactive/Interactive01` | 글자는 `text-interactive01`, 배경은 `bg-interactive01` |
| `Tokens/Icon/Icon01` | `fill-icon01`(`Icon`을 쓸 때는 `color="icon01"`) |
| `Tokens/Selected/SelectedUi` | `bg-selectedUi` |

- 접두사는 용도에 따라 고른다: 글자 `text-`, 배경 `bg-`, 테두리 `border-`, 아이콘 `fill-`
- hover·active 변수(`Tokens/Hover/*`, `Tokens/Active/*`)는 `hover:` / `active:`를 붙여 사용한다(예: `hover:bg-hover02`)
- `Primitive/Colors/Blue/Blue50` 같은 primitive 변수는 `bg-blue-blue50`이 되지만, 같은 색의 시맨틱 토큰(`Tokens/*`)이 있으면 그것을 쓴다
- **색을 HEX로 쓰지 않는다**(`text-[#1f2121]` ✗ → `text-text01` ○). 값만 나와 있을 때는 [component-guidelines.md](component-guidelines.md)의 컬러 시스템(주요 색만)이나 공식 `color-specification.md`(아래 「헤맬 때 보는 자료」)에서 같은 값의 토큰을 찾는다

## 여백

Tailwind의 여백은 4px가 1단위다. **Figma의 px를 그대로 숫자로 쓰지 않는다.**

| Figma | 클래스 | 흔한 실수 |
| --- | --- | --- |
| 4px | `p-1` / `gap-1` | `p-4`(16px가 된다) |
| 8px | `p-2` / `gap-2` | `p-8`(32px가 된다) |
| 12px | `p-3` / `gap-3` | |
| 16px | `p-4` / `gap-4` | |
| 24px | `p-6` / `gap-6` | |
| 32px | `p-8` / `gap-8` | |
| 40px | `p-10` / `gap-10` | |

- Auto Layout의 간격(`gap`)은 `gap-*`, padding은 `p-*` / `px-*` / `py-*` 등으로 쓴다
- 여백에 `spacing/2` 같은 변수가 붙어 있으면 `/` 뒤의 숫자가 그대로 클래스의 숫자가 된다(`spacing/2`는 8px로 `p-2` / `gap-2`)
- `p-[12px]` 같은 임의의 값은 쓰지 않는다

## 둥근 모서리

Figma의 둥근 모서리 변수는 Tailwind CSS v3의 이름과 값으로 되어 있다. app1-frontend는 Tailwind CSS v3이므로 **변수명의 `radius/` 뒷부분을 그대로 클래스명으로 쓴다.**

| Figma 변수 | 값 | 클래스(v3) |
| --- | --- | --- |
| `radius/rounded-none` | 0px | `rounded-none` |
| `radius/rounded-sm` | 2px | `rounded-sm` |
| `radius/rounded` | 4px | `rounded` |
| `radius/rounded-lg` | 8px | `rounded-lg` |

- Tailwind CSS v4에서는 작은 쪽 클래스명이 1단계씩 밀린다(v4의 `rounded-sm`은 4px). v4 프로젝트의 코드나 자료를 보고 작성할 때는 주의한다

## 아이콘

`Icon`과 `IconButton`을 사용한다. SVG를 직접 쓰지 않는다.

| 부품 | size | 크기 |
| --- | --- | --- |
| `Icon` | `x-small` / `small` / `medium` / `large` / `x-large` | 12 / 16 / 24 / 32 / 40px |
| `IconButton` | `small` / `medium` / `large` | 버튼 24 / 32 / 40px(안의 아이콘은 16 / 24 / 24px) |

- Figma의 `IconButton`은 바깥 크기(24 / 32 / 40px)로 `size`를 정한다
- 아이콘 종류도 Figma의 부품 이름을 보고 맞춘다(예: 정렬이 `arrow-up` / `arrow-down`인지 `angle-up` / `angle-down`인지)

## Figma 값을 그대로 쓰지 않는 곳

Figma의 값(Figma MCP의 출력이나 Dev Mode에 나오는 값)과 company1-component의 부품이나 클래스 값이 다를 때가 있다. 다음 곳은 **Figma 값에 맞춰 덮어쓰지 않는다**.

| 위치 | Figma | 구현 | 이유 |
| --- | --- | --- | --- |
| `Tag`(medium)의 높이 | 18px | 20px | 부품의 치수를 기준으로 한다 |
| `Select`의 좌우 여백 | 9px 등 | 16px(부품 표준) | 부품 표준을 기준으로 한다. 그만큼 폭이 넓게 나오지만 덮어쓰지 않는다 |
| 펼침·정렬의 꺾쇠 아이콘 | `angle-small-down` / `angle-small-up` | `angle-down` / `angle-up` | `angle-small-*`는 앞으로 쓰지 않는 방침이기 때문 |

그 밖에도 부품의 치수·여백·색이 Figma와 다르고 props만으로는 맞출 수 없는 것은 위와 마찬가지로 구현을 기준으로 한다.

## 헤맬 때 보는 자료

이 파일로 판단할 수 있을 때는 다른 자료를 읽지 않는다. 다음 상황에 해당할 때만 표의 순서(위일수록 가볍고, 사용 중인 버전과 확실히 일치한다)대로 본다.

| 상황 | 볼 것 |
| --- | --- |
| props나 variant의 이름·타입을 모르겠다 | 로컬의 타입 정의 `node_modules/@company1-inc/component-ui/dist/index.d.ts`(`declare function Select`나 `declare const Button`처럼 부품 이름으로 찾고, 인자의 타입(`Props$a` 등) 정의를 따라간다) |
| Figma의 모양을 props로 낼 수 있는지 애매하다. 부품의 용도 구분이나 상태 처리를 모르겠다 | 공식 사양서 `docs/component/<부품명>-specification.md`(아래 「공식 자료」) |
| 글자나 색의 정의 자체를 확인하고 싶다 | 공식 사양서 `typography-specification.md`, `color-specification.md` |
| 부품의 모양이나 상태를 눈으로 확인하고 싶다(사람이 볼 때) | 공식 Storybook |

### 공식 자료

- 사양서: `https://github.com/company1/company1-component/blob/v<버전>/docs/component/<부품명>-specification.md`
  - `<버전>`은 `pnpm-lock.yaml`에서 해석된 `@company1-inc/component-ui`의 버전(예: `v1.23.1`). `package.json`은 `^`가 붙은 범위이므로 실제 버전은 lockfile로 확인한다. `main`의 사양서는 사용 중인 버전보다 새로울 수 있다
  - 본문만 읽을 때는 `https://raw.githubusercontent.com/company1/company1-component/v<버전>/docs/component/<부품명>-specification.md`
- Storybook: https://storybook.company1.co.jp/
  - v1 계열의 최신판을 표시한다. 사용 중인 버전보다 새로울 수 있으므로 props 확인에는 타입 정의를 쓴다

## Figma를 읽을 때의 주의

- **인스턴스의 바깥 크기는 메인 컴포넌트와 비교한다.** 인스턴스마다 높이나 폭이 덮어써져 있을 수 있다
- **같은 이름의 부품이 여러 개 있을 수 있다.** 전달받은 링크의 노드 자체를 본다
- Figma에 그려져 있지 않은 상태(hover·active·disabled·focus-visible·selected)도 구현한다. company1-component의 부품을 쓰면 상태별 모양은 부품에 들어 있다
