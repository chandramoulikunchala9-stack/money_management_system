import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

dependencies {
    implementation("com.google.android.gms:play-services-auth:21.1.0")
    implementation("com.tom-roush:pdfbox-android:2.0.27.0")
}

val releaseSigning = Properties()
val releaseSigningFile = rootProject.file("key.properties")
val flutterTarget = providers.gradleProperty("target").getOrElse("")
val previewBuild = providers.gradleProperty("moneyMattersPreview").orNull == "true"
val isolatedIntegrationBuild =
    providers.gradleProperty("moneyMattersIntegration").orNull == "true" ||
        flutterTarget.replace('\\', '/').split('/').any { segment ->
            segment == "integration_test" || segment.startsWith("flutter_test_listener.")
        }
if (releaseSigningFile.isFile) {
    releaseSigningFile.inputStream().use(releaseSigning::load)
}

android {
    namespace = "com.moneymatters.money_matters"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.moneymatters.money_matters"
        manifestPlaceholders["appLabel"] = "Money Matters"
        manifestPlaceholders["alertLabel"] = "Money Matters payment alerts"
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
    }

    signingConfigs {
        if (releaseSigningFile.isFile) {
            create("release") {
                storeFile = rootProject.file(requireNotNull(releaseSigning.getProperty("storeFile")))
                storePassword = requireNotNull(releaseSigning.getProperty("storePassword"))
                keyAlias = requireNotNull(releaseSigning.getProperty("keyAlias"))
                keyPassword = requireNotNull(releaseSigning.getProperty("keyPassword"))
            }
        }
    }
    buildTypes {
        debug {
            if (isolatedIntegrationBuild) {
                applicationIdSuffix = ".integration"
            } else if (previewBuild) {
                applicationIdSuffix = ".preview"
                manifestPlaceholders["appLabel"] = "Money Matters Preview"
                manifestPlaceholders["alertLabel"] = "Money Matters Preview payment alerts"
            }
        }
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
