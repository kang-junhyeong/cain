// ===== [구조] android/app/build.gradle.kts (팀이 수정한 플랫폼 파일) =====
// 역할: env.json의 MAPS_API_KEY를 읽어 AndroidManifest의 ${MAPS_API_KEY} 자리에 넣는다(manifestPlaceholders).
// 키 값은 저장소에 없다. Dart 쪽 키(GEMINI_API_KEY, TMAP_APP_KEY)는 --dart-define-from-file=env.json → String.fromEnvironment로 받는다.
// API 키는 cain/env.json에서 읽는다 (Git 제외 파일, env.example.json 참고)
val envJson = rootProject.file("../env.json")
@Suppress("UNCHECKED_CAST")
val envKeys: Map<String, Any?> = if (envJson.exists()) {
    groovy.json.JsonSlurper().parse(envJson) as Map<String, Any?>
} else {
    emptyMap()
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.cain"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.cain"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = envKeys["MAPS_API_KEY"]?.toString() ?: ""
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
