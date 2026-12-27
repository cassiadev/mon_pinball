# 작업 규칙

이 저장소에서 작업하는 사람과 AI 에이전트가 따르는 규칙입니다.

## 브랜치

작업 성격에 따라 `feature/`, `redesign/`, `refactor/`, `workflow/` 뒤에 구체적인
작업명을 붙입니다. 예: `feature/add-moonlit-garden-boss`.

## 커밋

- 기존 커밋 제목 형식(`feat:`, `fix:`, `test:`, `docs:`)을 유지합니다.
- 검증한 단계마다 나눠 커밋합니다.
- 본문에는 변경 이유·동작·실제 검증 결과를 남깁니다.

## 병합과 푸시

병합과 푸시는 명시적인 요청이 있을 때만 진행합니다.

## 작업 기록

작업 계획과 피드백 기록은 `docs/superpowers/`에 둡니다. 이 폴더는 Git에서
제외되어 저장소에 올라가지 않습니다.

- PR 초안은 `docs/superpowers/pr/`에 둡니다.
- 검수·PR용 화면 캡처와 임시 갤러리·캡처 스크립트의 출력 경로는
  `docs/superpowers/previews/<작업명>/`으로 통일합니다(`build/qa/` 등으로
  분산하지 않습니다).
