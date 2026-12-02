plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val diaryId = rootProject.file("../tool/android/application-id.txt").readText().trim()

android {
    namespace = diaryId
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
        applicationId = diaryId
        minSdk = 23
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    val signingPath = System.getenv("CM_KEYSTORE_PATH")
    if (!signingPath.isNullOrBlank()) {
        val releaseKeystore = file(signingPath)
        require(releaseKeystore.isFile) { "Codemagic Android keystore is missing." }
        val releaseSigning = signingConfigs.create("release") {
            storeFile = releaseKeystore
            storePassword = providers.environmentVariable("CM_KEYSTORE_PASSWORD").get()
            keyAlias = providers.environmentVariable("CM_KEY_ALIAS").get()
            keyPassword = providers.environmentVariable("CM_KEY_PASSWORD").get()
        }
        buildTypes.getByName("release").signingConfig = releaseSigning
    }
}

flutter {
    source = "../.."
}
