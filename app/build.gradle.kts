plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// CI sets GITHUB_RUN_NUMBER, so every test build gets a higher version.
val buildNumber = (System.getenv("GITHUB_RUN_NUMBER") ?: "1").toInt()

android {
    namespace = "ca.afflu.kan"
    compileSdk = 36

    defaultConfig {
        applicationId = "ca.afflu.kan"
        minSdk = 24          // Android 7: covers the cheap used phones we expect
        targetSdk = 36    // Google Play requires API 36 for new apps from 2026-08-31
        versionCode = buildNumber
        versionName = "0.1.$buildNumber"
        // Published test builds leave out the emulator-only (x86) engines, which add over 100 MB to the download.
        if (System.getenv("KAN_ARM_ONLY") == "true") ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a") }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    // Play upload key. CI fills these from repository secrets; without them only debug builds are made.
    val keystore = System.getenv("KAN_KEYSTORE_PATH")
    signingConfigs {
        // Test builds share one fixed key, so a new one installs over the last one. The key is public on
        // purpose (like Android's debug key), which is why test builds use their own app id, ca.afflu.kan.test:
        // nothing signed with it can ever replace the real app from Google Play.
        getByName("debug") {
            storeFile = file("signing/kan-test.jks")
            storePassword = "android"
            keyAlias = "kan-test"
            keyPassword = "android"
        }
        if (keystore != null) {
            create("upload") {
                storeFile = file(keystore)
                storePassword = System.getenv("KAN_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("KAN_KEY_ALIAS")
                keyPassword = System.getenv("KAN_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".test"
            versionNameSuffix = "-test"
            resValue("string", "app_name", "Kan test")
        }
        release {
            isMinifyEnabled = false
            resValue("string", "app_name", "Kan")
            if (keystore != null) signingConfig = signingConfigs.getByName("upload")
        }
    }
    // On-device tests read the same benchmark pictures as bench/compare.py (bench/testset, bench/photos).
    sourceSets {
        getByName("androidTest") { assets.srcDirs("$rootDir/bench") }
    }
    packaging {
        resources.excludes += setOf("**/*.py", "out/**")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")

    val camerax = "1.3.4"
    implementation("androidx.camera:camera-core:$camerax")
    implementation("androidx.camera:camera-camera2:$camerax")
    implementation("androidx.camera:camera-lifecycle:$camerax")
    implementation("androidx.camera:camera-view:$camerax")

    // Tesseract 5 for Android (Apache 2.0): offline text reading
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0")

    // ML Kit text recognition, Latin script, model bundled in the app (works offline, free).
    // English only: ML Kit has no Sinhala or Tamil, so those stay on Tesseract.
    implementation("com.google.mlkit:text-recognition:16.0.1")

    // sherpa-onnx (Apache-2.0): runs the bundled Dilu Sinhala voice offline. The AAR and the voice are
    // fetched at build time by scripts/fetch-voicepack.sh (too big for git).
    implementation(files("libs/sherpa-onnx.aar"))

    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test:core:1.6.1")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}
