import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signing.
//  * Sideloaded APKs always use the shared beta keystore in this folder, so
//    every APK has the same signature and installs as an update.
//  * Play Store App Bundles use the private upload key: set GOTTAGO_SIGNING=play
//    plus GOTTAGO_KEYSTORE_PATH / _PASSWORD / GOTTAGO_KEY_ALIAS / _PASSWORD (CI
//    does this from secrets), or put them in android/key.properties locally.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun signingValue(prop: String, env: String): String? =
    keyProps.getProperty(prop) ?: System.getenv(env)?.takeIf { it.isNotBlank() }

android {
    namespace = "com.abstrusenetworks.gotta_go"
    // Google Play requires new apps and updates to target Android 16 (API 36).
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.abstrusenetworks.gotta_go"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = maxOf(flutter.targetSdkVersion, 36)
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("beta") {
            storeFile = file("gottago-beta.jks")
            storePassword = "gottago-beta"
            keyAlias = "gottago-beta"
            keyPassword = "gottago-beta"
        }
        val storePath = signingValue("storeFile", "GOTTAGO_KEYSTORE_PATH")
        if (storePath != null) {
            create("release") {
                storeFile = file(storePath)
                storePassword = signingValue("storePassword", "GOTTAGO_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "GOTTAGO_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "GOTTAGO_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            val playKey = System.getenv("GOTTAGO_SIGNING") == "play" || keyProps.getProperty("storeFile") != null
            signingConfig = if (playKey) {
                signingConfigs.findByName("release")
                    ?: throw GradleException("GOTTAGO_SIGNING=play but no upload keystore is configured")
            } else {
                signingConfigs.getByName("beta")
            }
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
