plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// TODO: put the real AdMob App ID here (looks like
// ca-app-pub-4732316755316205~XXXXXXXXXX, with a "~").
val releaseAdmobAppId = "ca-app-pub-3940256099942544~3347511713"
val sampleAdmobAppId = "ca-app-pub-3940256099942544~3347511713"

// Refuse to build a release that would ship Google's sample App ID: the
// real ad units would never serve with it.
gradle.taskGraph.whenReady {
    val releasing = allTasks.any { it.project == project && it.name.contains("Release") }
    if (releasing && releaseAdmobAppId == sampleAdmobAppId) {
        throw GradleException(
            "Set releaseAdmobAppId in android/app/build.gradle.kts to the real " +
                "AdMob App ID before building a release.",
        )
    }
}

android {
    namespace = "com.example.parcel"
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.parcel"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // AdMob App ID. Debug/profile builds use Google's sample app id,
        // which pairs with the test ad units in lib/ads.dart.
        manifestPlaceholders["admobAppId"] = "ca-app-pub-3940256099942544~3347511713"
    }

    buildTypes {
        release {
            // Real AdMob App ID (AdMob > Apps > App settings). Pairs with the
            // real ad units lib/ads.dart uses in release builds.
            manifestPlaceholders["admobAppId"] = releaseAdmobAppId
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
