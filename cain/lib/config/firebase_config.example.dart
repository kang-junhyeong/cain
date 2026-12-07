// ignore_for_file: file_names
// Firebase 연결 설정값 예시 (10장 14쪽 lab10 형식)
//
// 사용법: 이 파일을 같은 폴더에 firebase_config.dart로 복사한 뒤 값을 채운다.
// 진짜 firebase_config.dart는 .gitignore에 있어 GitHub에 올라가지 않는다. 이 예시 파일만 커밋한다.
// 값은 Firebase 콘솔 → 프로젝트 설정 → 일반 → 내 앱(Android)에서 확인할 수 있다.
// main.dart는 firebase_config.dart만 import한다 (이 예시 파일은 앱에서 쓰지 않는다).
import 'package:firebase_core/firebase_core.dart';

const firebaseOptions = FirebaseOptions(
  apiKey: 'YOUR_ANDROID_API_KEY',
  appId: 'YOUR_ANDROID_APP_ID',
  messagingSenderId: 'YOUR_SENDER_ID',
  projectId: 'YOUR_PROJECT_ID',
  storageBucket: 'YOUR_PROJECT_ID.firebasestorage.app',
);
