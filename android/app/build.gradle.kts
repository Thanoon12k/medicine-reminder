plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.thahabi.dhakkirni"
    // flutter_local_notifications يتطلب compileSdk 36 أو أحدث
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // مطلوب لجدولة الإشعارات على الإصدارات القديمة من أندرويد
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.thahabi.dhakkirni"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val releaseKeystore = System.getenv("ANDROID_KEYSTORE_PATH")
    val releaseStorePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
    val releaseKeyAlias = System.getenv("ANDROID_KEY_ALIAS")
    val releaseKeyPassword = System.getenv("ANDROID_KEY_PASSWORD")
    val hasReleaseSigning = listOf(releaseKeystore, releaseStorePassword, releaseKeyAlias, releaseKeyPassword).all { !it.isNullOrBlank() }
    val requireReleaseSigning = System.getenv("REQUIRE_RELEASE_SIGNING") == "true"
    check(!requireReleaseSigning || hasReleaseSigning) { "Release signing credentials are missing" }
    signingConfigs {
        if (hasReleaseSigning) {
            create("upload") {
                storeFile = file(releaseKeystore!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Debug signing is retained only for local/testing APK builds.
            signingConfig = signingConfigs.getByName(if (hasReleaseSigning) "upload" else "debug")

            // مُقلّص الموارد يحذف نغمة المنبه وأيقونة الإشعار لأنهما
            // مُشار إليهما من كود Dart فقط وليس من XML، فيتعطّل التنبيه كلياً.
            // التوفير لا يتجاوز بضعة كيلوبايت، والموثوقية أهم هنا.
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
