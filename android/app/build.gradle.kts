import java.util.Properties
plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// MediMate embedded Maps: read a local, untracked API key (never commit it).
val medimateMapsProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.isFile) file.inputStream().use { load(it) }
}
val medimateMapsApiKey = medimateMapsProperties.getProperty("MEDIMATE_MAPS_API_KEY", "NOT_CONFIGURED")

val medimateSigningProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.isFile) {
        file.inputStream().use { load(it) }
    }
}


android {
    namespace = "com.forhan.medimate_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        manifestPlaceholders["MEDIMATE_MAPS_API_KEY"] = medimateMapsApiKey

        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.forhan.medimate_app"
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
        create("medimateRelease") {
            val storePath = medimateSigningProperties.getProperty("storeFile")
                ?: error("Missing release signing storeFile")

            storeFile = file(storePath)
            storePassword =
                medimateSigningProperties.getProperty("storePassword")
            keyAlias =
                medimateSigningProperties.getProperty("keyAlias")
            keyPassword =
                medimateSigningProperties.getProperty("keyPassword")
        }
    }


    flavorDimensions += "environment"

    productFlavors {
        create("production") {
            dimension = "environment"
        }

        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            versionNameSuffix = "-staging"
        }
    }

    buildTypes {
        release {
            // Release builds require the local signing properties and keystore.
            signingConfig = signingConfigs.getByName("medimateRelease")
        }
    }

    testOptions {
        unitTests.isIncludeAndroidResources = true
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
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.18.1")
}

tasks.matching { it.name == "packageStagingDebugUnitTestForUnitTest" }.configureEach {
    dependsOn("copyFlutterAssetsStagingDebug")
}
