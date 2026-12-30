# company1 Component Guidelines

이 문서는 company1 컴포넌트 라이브러리의 사용법과 가이드라인을 설명한다.

## 패키지 구성

company1 컴포넌트 라이브러리는 다음 4개 패키지로 구성된다:

| 패키지                       | 설명                     | 참조 위치                        |
| -------------------------------- | ------------------------ | ----------------------------- |
| `@company1-inc/component-ui`     | 컴포넌트 라이브러리 | `/packages/component-ui/`     |
| `@company1-inc/component-theme`  | 테마 관련 설정         | `/packages/component-theme/`  |
| `@company1-inc/component-config` | Tailwind CSS 설정       | `/packages/component-config/` |
| `@company1-inc/component-icons`  | 아이콘 컴포넌트   | `/packages/component-icons/`  |

## 사용 가능한 컴포넌트

### 폼 컴포넌트

#### Button

**Props:**

- `size?: 'small' | 'medium' | 'large'` (default: 'medium')
- `variant?: 'fill' | 'fillDanger' | 'outline' | 'text'` (default: 'fill')
- `isSelected?: boolean` (default: false)
- `isDisabled?: boolean`
- `width?: CSSProperties['width']`
- `borderRadius?: CSSProperties['borderRadius']`
- `justifyContent?: 'start' | 'center'` (default: 'center')
- `before?: ReactNode` - 버튼 앞에 표시할 요소
- `after?: ReactNode` - 버튼 뒤에 표시할 요소
- `elementAs?: ElementType` - 폴리모픽 요소 지정

**사용 예:**

```tsx
import { Button } from '@company1-inc/component-ui';

<Button variant="fill" size="medium">전송</Button>
<Button elementAs="a" href="/link">링크 버튼</Button>
```

#### TextInput

**Props:**

- `size?: 'medium' | 'large'` (default: 'medium')
- `value: string` - 필수
- `isError?: boolean` (default: false)
- `onClickClearButton?: () => void` - 지우기 버튼 표시·클릭 처리
- `disabled?: boolean` (default: false)
- 그 밖의 HTMLInputElement 속성

**사용 예:**

```tsx
import { TextInput } from '@company1-inc/component-ui';

<TextInput
  value={inputValue}
  onChange={(e) => setInputValue(e.target.value)}
  placeholder="입력해 주세요"
  onClickClearButton={() => setInputValue('')}
/>;
```

#### Select

**Props:**

- `size?: 'x-small' | 'small' | 'medium' | 'large'` (default: 'medium')
- `variant?: 'outline' | 'text'` (default: 'outline')
- `width?: CSSProperties['width']`
- `maxWidth?: CSSProperties['maxWidth']`
- `placeholder?: string`
- `placeholderIcon?: IconName`
- `selectedOption?: SelectOption | null`
- `optionListMaxHeight?: CSSProperties['height']`
- `isDisabled?: boolean` (default: false)
- `onChange?: (option: SelectOption | null) => void`

**사용 예:**

```tsx
import { Select } from '@company1-inc/component-ui';
import type { IconName } from '@company1-inc/component-icons';

const options = [
  { id: '1', label: '선택지 A', value: 'A', icon: 'add' as IconName },
  { id: '2', label: '선택지 B', value: 'B', icon: 'check' as IconName },
];

<Select selectedOption={selectedOption} onChange={setSelectedOption} placeholder="선택해 주세요">
  {options.map((option) => (
    <Select.Option key={option.id} option={option} />
  ))}
</Select>;
```

### 레이아웃 컴포넌트

#### Modal

**Props:**

- `width?: CSSProperties['width']` (default: 480)
- `height?: CSSProperties['height']`
- `isOpen: boolean` - 필수
- `onClose?: () => void`
- `portalTargetRef?: MutableRefObject<HTMLElement | null>`

**자식 컴포넌트:**

- `Modal.Header` - 헤더 부분
- `Modal.Body` - 바디 부분
- `Modal.Footer` - 푸터 부분

**사용 예:**

```tsx
import { Modal } from '@company1-inc/component-ui';

<Modal isOpen={isModalOpen} onClose={() => setIsModalOpen(false)}>
  <Modal.Header>제목</Modal.Header>
  <Modal.Body>콘텐츠</Modal.Body>
  <Modal.Footer>
    <Button onClick={() => setIsModalOpen(false)}>닫기</Button>
  </Modal.Footer>
</Modal>;
```

### 컴포넌트 목록

`@company1-inc/component-ui`에서 사용할 수 있는 전체 컴포넌트:

| 컴포넌트 | 개요 |
| --- | --- |
| **Avatar** | 사용자 아바타 표시. 크기·이름 이니셜 표시 지원 |
| **Breadcrumb** | 브레드크럼 내비게이션. Breadcrumb.Item으로 계층 구성 |
| **Button** | 버튼. fill/outline/text 변형, 폴리모픽 지원 |
| **Checkbox** | 체크박스. indeterminate 상태도 지원 |
| **Dropdown** | 드롭다운 메뉴. DropdownMenu + DropdownItem으로 구성 |
| **EvaluationStar** | 별점 표시. 편집 가능 모드 있음 |
| **Heading** | 제목 컴포넌트. h1~h6 지원 |
| **Icon** | 아이콘 표시. 100종류 이상의 아이콘 제공 |
| **IconButton** | 아이콘만 있는 버튼. text/outline 변형 |
| **Loading** | 로딩 스피너. small/medium/large 크기 |
| **Modal** | 모달 대화상자. Header/Body/Footer로 구성 |
| **NotificationInline** | 인라인 알림. success/error/warning/info 상태 |
| **Pagination** | 페이지네이션. 페이지 번호 클릭으로 이동 |
| **PaginationSelect** | 셀렉트 방식 페이지네이션. 건수 표시·페이지 선택 |
| **Radio** | 라디오 버튼. 단일 선택용 |
| **Search** | 검색 입력 필드. 지우기 버튼 포함 |
| **SegmentedControl** | 세그먼트 컨트롤. 탭 형태의 전환 UI |
| **Select** | 셀렉트 박스. Select.Option으로 옵션 구성 |
| **SelectSort** | 정렬용 셀렉트. SortButton과 조합 |
| **Tab** | 탭 전환. TabItem으로 각 탭 구성 |
| **Table** | 테이블. Table.Row + Table.Cell로 구성 |
| **Tag** | 태그/라벨 표시. 다양한 색상 변형 |
| **TextArea** | 텍스트 영역. autoHeight로 높이 자동 조정 |
| **TextInput** | 텍스트 입력. 지우기 버튼·에러 상태 지원 |
| **Toast** | 토스트 알림. useToast 훅으로 제어 |
| **Toggle** | 토글 스위치. ON/OFF 전환 |
| **Tooltip** | 툴팁. 호버 시 정보 표시 |

### 커스텀 훅

| 훅 | 개요 |
| --- | --- |
| **useToast** | 토스트 알림의 표시·숨김 제어 |
| **useOutsideClick** | 요소 바깥 클릭 감지 |
| **useRovingFocus** | 키보드 내비게이션용 포커스 관리 |

## 아이콘 시스템

### 사용 가능한 아이콘

100종류 이상의 아이콘을 사용할 수 있다. 주요 카테고리:

**내비게이션 계열:**
`add`, `close`, `angle-down`, `angle-up`, `arrow-left`, `arrow-right`, `caret-down`, `caret-right`

**사용자 계열:**
`user`, `user-add`, `user-remove`, `user-group`, `user-multi`, `user-one`, `user-photograph`

**액션 계열:**
`edit`, `delete`, `copy`, `download`, `upload`, `search`, `filter`, `sort`

**미디어 계열:**
`play`, `pause`, `video`, `volume`, `volume-off`, `picture-in-picture`

**알림·상태 계열:**
`success-filled`, `warning`, `attention`, `information`, `check`, `close`

**파일·문서 계열:**
`document`, `documents`, `pdf`, `image`, `download-document`

### 아이콘 사용

```tsx
import { Icon } from '@company1-inc/component-ui';
import type { IconName } from '@company1-inc/component-icons';

<Icon name="add" size="medium" />
<IconButton icon="close" variant="text" />
```

## 디자인 토큰 시스템

### 컬러 시스템

참조 위치: `/packages/component-config/src/tokens/tokens.ts`

#### 텍스트 색

- `text01`: `#1F2121` - 기본 텍스트
- `text02`: `#5C6366` - 보조 텍스트
- `text03`: `#838789` - 3차 텍스트
- `textPlaceholder`: `#A4A5A6` - 플레이스홀더
- `textOnColor`: `#FFFFFF` - 컬러 배경 위의 텍스트

#### 배경색

- `uiBackground01`: `#FFFFFF` - 기본 배경
- `uiBackground02`: `#F3F4F5` - 보조 배경
- `uiBackgroundBlue`: `#F1F7FD` - 블루 배경
- `uiBackgroundSuccess`: `#ECFBF4` - 성공 배경
- `uiBackgroundError`: `#FCEFF3` - 에러 배경
- `uiBackgroundWarning`: `#FFFADC` - 경고 배경

#### 인터랙션 색

- `interactive01`: `#177EE5` - 기본 액션
- `hover01`: `#1366B9` - 호버 상태
- `active01`: `#0E4B87` - 액티브 상태
- `focus`: `#177EE5` - 포커스 상태

#### 보조 색

- `supportSuccess`: `#29B471` - 성공
- `supportError`: `#C6244D` - 에러
- `supportWarning`: `#FCD200` - 경고
- `supportInfo`: `#177EE5` - 정보

### 타이포그래피 시스템

#### 제목

- `h1`: 32px, Bold, 125% line-height
- `h2`: 24px, Bold, 133% line-height
- `h3`: 20px, Bold, 160% line-height
- `h4`: 16px, Bold, 150% line-height
- `h5`: 14px, Bold, 171% line-height

#### 본문 텍스트

- `body16_Regular/Bold`: 16px, 180% line-height
- `body14_Regular/Bold`: 14px, 171% line-height
- `body13_Regular/Bold`: 13px, 153% line-height
- `body12_Regular/Bold`: 12px, 133% line-height

#### 라벨

- `label16_Regular/Bold`: 16px, 100% line-height
- `label14_Regular/Bold`: 14px, 100% line-height
- `label13_Regular/Bold`: 13px, 100% line-height
- `label12_Regular/Bold`: 12px, 100% line-height
- `label11_Regular/Bold`: 11px, 100% line-height

### 타이포그래피 사용

```tsx
// Tailwind CSS 클래스로 사용
<p className="typography-body16regular">본문 텍스트</p>
<h2 className="typography-h2">제목</h2>
<span className="typography-label14bold">라벨</span>
```

Figma의 텍스트 스타일 이름이나 색 변수 이름을 클래스로 바꿔 읽는 법은 [figma-to-code.md](figma-to-code.md)를 참조.

## 구현 패턴

### 폴리모픽 컴포넌트

많은 컴포넌트는 `elementAs` 속성으로 임의의 HTML 요소로 렌더링할 수 있다:

```tsx
// button 요소로
<Button>버튼</Button>

// a 요소로
<Button elementAs="a" href="/link">링크 버튼</Button>

// Next.js의 Link로
<Button elementAs={Link} href="/page">페이지 링크</Button>
```

### 조건부 스타일링

컴포넌트 내부에서는 clsx를 사용한 조건부 스타일링을 채택한다:

```tsx
const classes = clsx('base-classes', {
  'conditional-class': condition,
  'size-small': size === 'small',
  'variant-outline': variant === 'outline',
});
```

## Tailwind CSS 설정

### 프리셋 설정

```javascript
// tailwind.config.js
module.exports = {
  content: ['./src/**/*.{js,ts,jsx,tsx}', './node_modules/@company1-inc/**/*.{js,ts,tsx}'],
  presets: [require('@company1-inc/component-config')],
};
```

### 커스텀 유틸리티

컴포넌트 라이브러리에서 다음 커스텀 유틸리티를 사용할 수 있다:

- `typography-*`: 타이포그래피 클래스
- 컬러 토큰 기반의 색 클래스
- 컴포넌트 고유의 스타일링 클래스

### 디자인 토큰 클래스명 사용

디자인 토큰은 클래스명으로 바로 사용할 수 있다:

```tsx
// 배경색 사용 예
<div className="bg-uiBackground01">기본 배경</div>
<div className="bg-uiBackground02">보조 배경</div>

// 텍스트 색 사용 예
<p className="text-text01">기본 텍스트</p>
<p className="text-text02">보조 텍스트</p>

// 테두리 색 사용 예
<div className="border border-uiBorder01">테두리가 있는 컨테이너</div>
```

**주의**: 이전에 사용하던 `bg-Tokens-Background-UiBackground01` 같은 Tokens 접두사 클래스명은 폐지되었다. 대신 `bg-uiBackground01` 같은 축약형을 사용한다.

## 개발 가이드라인

### 컴포넌트 선택 지침

1. **Button vs IconButton**: 텍스트가 필요하면 Button, 아이콘만 필요하면 IconButton
2. **Select vs Dropdown**: 폼 용도는 Select, 메뉴 용도는 Dropdown
3. **Modal vs Toast**: 중요한 정보나 조작 확인은 Modal, 가벼운 알림은 Toast

### 접근성

- 적절한 ARIA 속성 사용
- 키보드 내비게이션 지원
- 색에만 의존하지 않는 정보 전달
- 적절한 대비 확보

### 성능

- 필요한 컴포넌트만 import
- 무거운 컴포넌트는 지연 로딩 검토
- 아이콘은 사전 최적화 완료

## 참고 링크

- [컴포넌트 라이브러리 리포지토리](https://github.com/company1/company1-component)
- [Storybook](https://storybook.company1.co.jp/) - 컴포넌트 확인
- 헤맬 때 어떤 자료를 볼지는 [figma-to-code.md](figma-to-code.md)의 「헤맬 때 보는 자료」를 참조
- [프로젝트 구조 문서](/docs/project-structure.md)
- [컴포넌트 구현 패턴](/docs/component-patterns.md)
- [테마 시스템](/docs/theme-system.md)
