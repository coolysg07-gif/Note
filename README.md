# LinkNote (임시 이름)

링크를 폰에 저장하고 폴더/태그로 정리해 검색하는 Godot 4.7.2 앱. 기획과 작업 순서는 `PLAN.md` 참고.

## 다른 PC에서 이어서 작업하기
1. Godot **4.7.2** 설치 (버전을 맞출 것)
2. `git clone` 후 Godot에서 `project.godot` 열기 (처음엔 임포트에 시간이 걸린다)
3. 테스트: `Godot --headless --path . --script res://tests/test_storage.gd`
4. 안드로이드 빌드: 에디터 → 프로젝트 → "Android 빌드 템플릿 설치" 후 내보내기 (Android SDK/JDK는 에디터 설정에서 지정)
5. iOS 빌드는 Mac 필요: 내보내기에 iOS 프리셋 추가 후 번들 식별자와 Apple 팀 ID 입력

## 메모
- `run_game.bat`, `run_editor.bat`은 Windows에서 `D:\git\Godot_v4.7.2-stable_win64.exe\` 경로를 쓴다. 다른 PC에서는 경로를 고칠 것.
- 공유 시트로 링크 받기는 안드로이드 전용 (`addons/SharePlugin`, MIT).
