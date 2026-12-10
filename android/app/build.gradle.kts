plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.eleven.nuaa"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.eleven.nuaa"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Flutter 会给 arm64 分包额外加 2000。非分包也用同一偏移，
        // 让 GitHub 通用包能覆盖同架构的旧测试分包（如 v3.0.5 的 32005）。
        val splitByAbi = project.findProperty("split-per-abi")?.toString() == "true"
        val releaseOffset = if (splitByAbi) 0 else 2000
        val vParts = flutter.versionName.split(".")
        versionCode = vParts[0].toInt() * 10000 + vParts[1].toInt() * 100 +
            (vParts.getOrNull(2)?.toIntOrNull() ?: 0) + releaseOffset
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
