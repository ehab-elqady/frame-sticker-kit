import java.io.FileInputStream
import java.util.Properties

// مفتاح التوقيع برّه الريبو: /workspace/keys/key.properties (أو متغيّر بيئة).
val keyPropsFile = File(System.getenv("LAQTA_KEY_PROPERTIES") ?: "/workspace/keys/key.properties")
val keyProps = Properties().apply {
    if (keyPropsFile.exists()) FileInputStream(keyPropsFile).use { load(it) }
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.otlbx.laqta"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.otlbx.laqta"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        // Google Play: from 2026-08-31 every new app must target Android 16 (API 36)
        // or higher to be submitted. 35 would be rejected.
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildToolsVersion = "35.0.0"

    signingConfigs {
        if (keyPropsFile.exists()) {
            create("release") {
                storeFile = File(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
                // Android 15 prefers v3; v2 stays on for older devices.
                enableV2Signing = true
                enableV3Signing = true
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keyPropsFile.exists())
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
            // 2026-12-24: نسخة ١.٠.١٨ كراشت قبل السبلاش. التصغير (R8) بيشيل كلاسات
            // بتحتاجها البلجنات بالـreflection، والفشل بيحصل عند التحميل قبل أي واجهة.
            // التطبيق أصلاً ٦٥ م.ب، فالتصغير مش بيفرق — والأمان أهم.
            isMinifyEnabled = false
            isShrinkResources = false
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
