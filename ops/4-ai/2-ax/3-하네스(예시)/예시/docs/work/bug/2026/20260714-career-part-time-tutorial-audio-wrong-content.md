# career/part-time 계열 튜토리얼 인사 음성의 내용이 통상 인사와 동일(잘못된 음성)

## 0. 사실 정리

- **보고 내용(원문)**: 튜토리얼 화면의 문구는
  > 처음 뵙겠습니다. 면접관 다카하시 켄입니다. 오늘 시간 내 주셔서 감사합니다. 이 시스템의 사용법을 간단히 설명드리겠습니다. 제 목소리가 들리십니까? 들리시면 「들립니다」라고 대답해 주십시오.
  로 되어 있는데, 실제로 재생되는 음성은 통상 면접 첫머리의 인사
  > 안녕하세요. 오늘 면접을 담당하는 다카하시 켄입니다. 긴장하지 마시고 편안하게 말씀해 주시면 좋겠습니다. 잘 부탁드립니다. 그럼 먼저 성함과 소속 기업을 말씀해 주시겠습니까?
  로 되어 버렸다.
- 관련 PR: [#4813](https://github.com/company1/app1-frontend/pull/4813)(`female-part-time`/`male-part-time`의 `greeting-tutorial.wav` 404를 `female-career`/`male-career`의 같은 이름 파일을 복사해 해소한 PR). 이전 조사: `docs/work/bug/2026/20260708-company1-part-time-tutorial-audio-stt-version.md`

## 1. 결론

`female-career`·`male-career` 아래의 `greeting-tutorial.wav`는 이름상으로는 튜토리얼용 파일이지만 **실체는 통상 인사 `greeting.wav`와 완전히 같은 파일**(후술하는 대로 바이트 단위로 일치)이었다. PR #4813은 이 깨진 파일을 그대로 `female-part-time`/`male-part-time`에 복사했기 때문에, 404는 해소됐지만 잘못된 음성 내용이 그대로 part-time 계열에도 전파됐다.

## 2. 근본 원인

`src/types/interviewers.ts`의 `TUTORIAL_GREETING_TEXT`는 장면 공통의 상수 하나이며 `{name}` 부분만 면접관 이름으로 치환된다. `INTERVIEWERS` 정의를 보면, 같은 성우(`voiceName`)·같은 이름을 가진 면접관이 여러 장면에 걸쳐 존재한다.

| index | 장면 | audioPath | name | v1 voiceName |
|---|---|---|---|---|
| 1 | student | `/audios/female` | 스즈키 하나 | `ja-JP-NanamiNeural` |
| 4 | career | `/audios/female-career` | 스즈키 하나 | `ja-JP-NanamiNeural` |
| 8 | part_time | `/audios/female-part-time` | 스즈키 하나 | `ja-JP-NanamiNeural` |
| 2 | student | `/audios/male` | 다카하시 켄 | `ja-JP-DaichiNeural` |
| 5 | career | `/audios/male-career` | 다카하시 켄 | `ja-JP-DaichiNeural` |
| 9 | part_time | `/audios/male-part-time` | 다카하시 켄 | `ja-JP-DaichiNeural` |

→ `TUTORIAL_GREETING_TEXT`의 최종 문구는 student/career/part_time에서 완전히 일치하므로 원래 음성 내용도 동일해야 하는데, career 계열만 깨져 있었다.

**실제 파일 비교(수정 전·SHA-256)**:

| 파일 | 해시 | duration |
|---|---|---|
| `female/greeting-tutorial.wav`(정상) | `4241ebdf...` | 20.04s |
| `female/greeting.wav` | `0a4cbeda...` | 18.60s |
| `female-career/greeting-tutorial.wav`(오류) | `8be12d21...` | 18.68s |
| `female-career/greeting.wav` | `8be12d21...`(**위와 동일**) | 18.68s |
| `female-part-time/greeting-tutorial.wav`(오류·career에서 복사) | `8be12d21...`(위와 같음) | 18.68s |
| `male/greeting-tutorial.wav`(정상) | `0fe8de76...` | - |
| `male/greeting.wav` | `e066dd1d...` | - |
| `male-career/greeting-tutorial.wav`(오류) | `337a9ea3...` | - |
| `male-career/greeting.wav` | `337a9ea3...`(**위와 동일**) | - |
| `male-part-time/greeting-tutorial.wav`(오류·career에서 복사) | `337a9ea3...`(위와 같음) | - |

`female`/`male`(student용)의 `greeting-tutorial.wav`는 `greeting.wav`와 명확히 다른 내용·다른 길이(튜토리얼 문구가 더 긴 만큼 재생 시간도 길다)로 정상이다. 반면 career 계열은 `greeting-tutorial.wav`와 `greeting.wav`가 완전히 같은 파일이므로, 튜토리얼용으로 따로 녹음한 적이 없다(등록 시 작업 누락, 또는 실수로 greeting.wav를 복제)고 판단할 수 있다.

## 3. 대응(초판: 파일 복사)

`TUTORIAL_GREETING_TEXT`는 student/career/part_time에서 문구·성우가 동일하므로, 올바른 음성을 가진 `female`/`male`(student 계열)의 `greeting-tutorial.wav`를 career·part-time 계열에 복사해 통일했다.

- `public/audios/female/greeting-tutorial.wav` → `public/audios/female-career/greeting-tutorial.wav`, `public/audios/female-part-time/greeting-tutorial.wav`
- `public/audios/male/greeting-tutorial.wav` → `public/audios/male-career/greeting-tutorial.wav`, `public/audios/male-part-time/greeting-tutorial.wav`

정규 플로(`public/audios/README.md`)에서는 Azure Speech Studio의 Audio Content Creation으로 다시 녹음하는 것이 본래 절차지만, 문구·성우가 완전히 일치하므로 PR #4813과 마찬가지로 기존의 올바른 파일을 재활용하는 편이 더 확실하고 재현성이 높다고 판단했다.

## 4. 추가 대응: 참조 대상을 음성 레벨에서도 공유화(코드 수정)

초판의 파일 복사 방식은 같은 내용의 음성 파일을 여러 디렉터리에 중복 배치하게 되어, 장래에 다시 「한쪽만 교체하고 다른 쪽은 옛것 그대로」가 되는 재발 리스크를 남긴다. `TUTORIAL_GREETING_TEXT`가 장면 공통의 상수 하나인 이상 **참조 대상 자체를 성별마다 하나로 통일하는** 편이 근본적인 해결이 되므로, `getGreetingUrls`(`src/types/interviewers.ts`)의 tutorial 분기를 수정했다.

```ts
// 예외: tutorial → 단일 파일
// TUTORIAL_GREETING_TEXT는 장면 공통 문구({name}만 치환)이므로, 커스텀 기업/영어 면접관을
// 제외하고 성별마다 공통 음원(/audios/female, /audios/male)을 참조한다
if (sceneType === 'tutorial') {
  const usesSharedTutorialAudio = !customConfig && resolveTemplateKey(interviewerId) !== 'en';
  const tutorialBasePath = usesSharedTutorialAudio ? `/audios/${getVoiceKey(interviewerId)}` : basePath;
  return [`${tutorialBasePath}/greeting-tutorial.wav`];
}
```

- **커스텀 기업(`customConfig` 있음, 예: company28)**: 자체 녹음 가능성이 있으므로 종전대로 자신의 `basePath`를 참조(제외)
- **영어 면접관(ID:3)**: `TUTORIAL_GREETING_TEXT_EN`이라는 다른 텍스트·다른 음원이므로 제외(자신의 `/audios/en-female` 유지)
- **위 이외의 표준 일본어 면접관(student/career/public/part_time/selected)**: `getVoiceKey`로 결정되는 `/audios/female` 또는 `/audios/male`의 공유 음원으로 통일

이 변경으로 초판에서 복사한 파일 4개(`female-career`/`male-career`/`female-part-time`/`male-part-time`의 `greeting-tutorial.wav`)는 참조되지 않게 되어 삭제했다. 부수 효과로, 파일 자체가 없어 404였던 `female-public`/`male-public`도 추가 파일 배치 없이 해소된다.

## 5. 대상 외·알려진 잔여 과제

- 영어 면접관(ID:3)의 `public/audios/en-female/greeting-tutorial.wav`도 `greeting.wav`와 바이트 단위로 동일(같은 종류의 잘못된 음성 버그)하지만, 대응하는 「올바른 별도 녹음」이 이 저장소 안에 없으므로 이번의 복사/참조 통일로는 고칠 수 없다. 다시 녹음이 필요한 별도 issue.
- 튜토리얼 화면 자체는 `enableTutorial`이 본선 동선에 연결되어 있지 않아, 현재는 특정 URL을 경유해야만 도달한다(`docs/work/bug/2026/20260708-company1-part-time-tutorial-audio-stt-version.md` 참조).

## 6. 관련 파일

- `src/types/interviewers.ts:108-109`(`TUTORIAL_GREETING_TEXT`), `:186-274`(`INTERVIEWERS` 정의), `:463-469`(`getGreetingUrls` tutorial 분기)
- `src/types/__tests__/interviewers.test.ts`(tutorial 분기의 테스트 케이스 추가)
- `public/audios/{female,male}/greeting-tutorial.wav`(유일한 참조 대상으로 남는 올바른 음원)
- `public/audios/README.md`(음성 에셋의 정규 생성 절차)
