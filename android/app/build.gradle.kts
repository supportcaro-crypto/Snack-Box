import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val signingFile = rootProject.file("key.properties")
if (signingFile.isFile) {
    signingFile.inputStream().use(signingProperties::load)
}

// Mirror the notebook's Dart build settings for native FCM startup.
val dartDefines = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",")
    .filter(String::isNotBlank)
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8).split("=", limit = 2) }
    .filter { it.size == 2 }
    .associate { (key, value) -> key to value }
val firebaseResources = mapOf(
    "google_app_id" to "FIREBASE_APP_ID",
    "google_api_key" to "FIREBASE_API_KEY",
    "gcm_defaultSenderId" to "FIREBASE_MESSAGING_SENDER_ID",
    "project_id" to "FIREBASE_PROJECT_ID",
).mapValues { (_, key) -> dartDefines[key].orEmpty() }

android {
    namespace = "app.supportcaro.wassel"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.supportcaro.wassel"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        if (firebaseResources.values.all(String::isNotBlank)) {
            firebaseResources.forEach { (resource, value) -> resValue("string", resource, value) }
        }
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "audience"
    productFlavors {
        create("customer") {
            dimension = "audience"
            resValue("string", "wassel_app_name", "Wassel")
        }
        create("restaurant") {
            dimension = "audience"
            applicationIdSuffix = ".restau"
            resValue("string", "wassel_app_name", "Wassel للمتاجر")
        }
        create("driver") {
            dimension = "audience"
            applicationIdSuffix = ".driver"
            resValue("string", "wassel_app_name", "Wassel للتوصيل")
        }
        create("admin") {
            dimension = "audience"
            applicationIdSuffix = ".admin"
            resValue("string", "wassel_app_name", "Wassel للإدارة")
        }
    }

    signingConfigs {
        if (signingFile.isFile) {
            create("release") {
                storeFile = file(signingProperties.getProperty("storeFile"))
                storePassword = signingProperties.getProperty("storePassword")
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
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
