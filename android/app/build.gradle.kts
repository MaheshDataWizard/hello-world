plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.test.helloworld"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.test.helloworld"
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

// Custom task configuration to copy APKs to build/app/outputs/my-apks/ and clean up .sha1 files
val flutterApkDir = layout.buildDirectory.dir("outputs/flutter-apk")
val customApkDir = layout.buildDirectory.dir("outputs/my-apks")

val copyApksToCustomFolder = tasks.register<Copy>("copyApksToCustomFolder") {
    description = "Copies .apk files to build/app/outputs/my-apks/ excluding .sha1 files."
    from(flutterApkDir) {
        include("*.apk")
        exclude("*.sha1")
    }
    into(customApkDir)
}

val cleanUpSha1Files = tasks.register<Delete>("cleanUpSha1Files") {
    description = "Deletes *.sha1 files from build/app/outputs/flutter-apk/."
    delete(fileTree(flutterApkDir) {
        include("*.sha1")
    })
}

tasks.matching { it.name == "assembleDebug" || it.name == "assembleRelease" }.configureEach {
    finalizedBy(copyApksToCustomFolder)
}

copyApksToCustomFolder.configure {
    finalizedBy(cleanUpSha1Files)
}


