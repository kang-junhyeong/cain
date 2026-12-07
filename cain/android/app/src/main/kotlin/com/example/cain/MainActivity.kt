// ===== [구조] MainActivity.kt =====
// 역할: 안드로이드 앱의 시작 Activity. FlutterActivity를 그대로 물려받아 Flutter 엔진을 띄우고 lib/main.dart의 main()을 실행한다
// 계층: 안드로이드 플랫폼 진입점 (Kotlin, flutter create가 만든 기본 파일 그대로)
// 누가 나를 쓰나: 안드로이드 시스템 — AndroidManifest.xml의 <activity android:name=".MainActivity">(LAUNCHER)가 앱 아이콘을 누르면 연다
// 내가 쓰는 것: io.flutter.embedding.android.FlutterActivity
// 관련 흐름: [흐름:앱시작 1] 바로 앞 단계 (이 Activity가 뜬 뒤 Dart의 main()이 시작된다)
// 수업 개념: [강의 밖] (Kotlin 안드로이드 코드. 수업은 Dart·Flutter만 다룬다)
package com.example.cain

import io.flutter.embedding.android.FlutterActivity

// 빈 클래스: 플랫폼 채널 같은 안드로이드 쪽 추가 코드가 없다 (패키지 플러그인은 GeneratedPluginRegistrant가 자동 등록)
class MainActivity : FlutterActivity()
