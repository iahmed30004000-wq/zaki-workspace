plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.zakiai.workspace"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26 // the same floor as the Kotlin app
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // the app name below is a resource value, and the current Android Gradle plugin keeps those off unless asked
    buildFeatures {
        resValues = true
    }

    // Two builds side by side until the owner switches (F7): «زاكي — تجريبي» under its own id, and the real id the Kotlin app still holds.
    flavorDimensions += "env"
    productFlavors {
        create("prod") {
            dimension = "env"
            applicationId = "io.zakiai.workspace"
            resValue("string", "app_name", "Zaki Team")
        }
        create("next") {
            dimension = "env"
            applicationId = "io.zakiai.workspace.next"
            resValue("string", "app_name", "Zaki Team — تجريبي")
        }
    }

    // The signing key is a repository secret, never a file in git (the same key as the Kotlin app, so the new app installs over the old one at F7).
    // CI passes it as environment variables; without them only debug-signed test builds are made.
    val keystorePath = System.getenv("ZAKI_KEYSTORE_FILE")
    val signedForRelease = !keystorePath.isNullOrBlank() && file(keystorePath).exists()
    signingConfigs {
        if (signedForRelease) {
            create("zaki") {
                storeFile = file(keystorePath!!)
                storeType = "pkcs12"
                storePassword = System.getenv("ZAKI_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ZAKI_KEY_ALIAS")
                keyPassword = System.getenv("ZAKI_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (signedForRelease) signingConfigs.getByName("zaki") else signingConfigs.getByName("debug")
        }
    }

    // The real id is never shipped debug-signed: a release of `prod` without the key stops here.
    tasks.matching { it.name == "assembleProdRelease" || it.name == "bundleProdRelease" }.configureEach {
        doFirst {
            if (!signedForRelease) throw GradleException("prod release needs ZAKI_KEYSTORE_FILE (+ _PASSWORD, ZAKI_KEY_ALIAS, ZAKI_KEY_PASSWORD): it is never debug-signed")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // THE PUSH THAT WAKES A CLOSED APP (PushService.kt). The project's values (app id, sender id, key) are written into `src/<flavor>/res/values/firebase.xml` by the
    // release workflow from the owner's google-services.json (`scripts/firebase-resources.mjs`); without them (every test build) Firebase stays off and the app
    // works as before, with the live line only.
    implementation(platform("com.google.firebase:firebase-bom:34.0.0"))
    implementation("com.google.firebase:firebase-messaging")
}

flutter {
    source = "../.."
}
