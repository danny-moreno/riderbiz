import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// RB-SIM-003 (Danny, 05-12-2026): the simulated GPS (Maps and Waze follow the
// simulated workday) only exists in test builds built with
// --dart-define=SIM_GPS=true. The Google Play build never declares it.
val simulatedGps = (project.findProperty("dart-defines")?.toString() ?: "").split(",").any { define ->
    try {
        String(Base64.getDecoder().decode(define)) == "SIM_GPS=true"
    } catch (_: IllegalArgumentException) {
        false
    }
}

android {
    if (simulatedGps) {
        sourceSets.getByName("release").manifest.srcFile("src/simgps/AndroidManifest.xml")
    }
    namespace = "com.example.riderbiz.riderbiz_mobile"
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Requerido por flutter_local_notifications (aviso de llegada).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.riderbiz.riderbiz_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            // R8 needs this: the ML Kit text plugin references optional language models
            // (Chinese, Devanagari, Japanese, Korean) that this app does not bundle.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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

// RIDERBIZ_DOCUMENT_SCANNER_BEGIN
dependencies {
    implementation("com.google.android.gms:play-services-mlkit-document-scanner:16.0.0")
}
// RIDERBIZ_DOCUMENT_SCANNER_END

dependencies {
    implementation("com.google.zxing:core:3.5.3")
    // Requerido por flutter_local_notifications (aviso de llegada).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
