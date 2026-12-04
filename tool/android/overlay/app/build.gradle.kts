plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val diaryId = rootProject.file("../tool/android/application-id.txt").readText().trim()

android {
    namespace = diaryId
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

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
    val productionSigning = providers.environmentVariable("DIARY_PRODUCTION_SIGNING").orNull == "true"
    val releaseSigning = if (productionSigning) {
        val releaseKeystore = file(providers.environmentVariable("CM_KEYSTORE_PATH").get())
        require(releaseKeystore.isFile) { "Codemagic Android keystore is missing." }
        signingConfigs.create("release") {
            storeFile = releaseKeystore
            storeType = "PKCS12"
            storePassword = providers.environmentVariable("CM_KEYSTORE_PASSWORD").get()
            keyAlias = providers.environmentVariable("CM_KEY_ALIAS").get()
            keyPassword = providers.environmentVariable("CM_KEY_PASSWORD").get()
        }
    } else {
        signingConfigs.getByName("debug")
    }
    buildTypes.getByName("release").signingConfig = releaseSigning
}

flutter {
    source = "../.."
}
