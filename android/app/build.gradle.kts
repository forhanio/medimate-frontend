import groovy.json.JsonSlurper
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
val releaseSigningPresent = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !medimateSigningProperties.getProperty(it).isNullOrBlank() }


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
            if (releaseSigningPresent) {
                storeFile = file(medimateSigningProperties.getProperty("storeFile"))
                storePassword = medimateSigningProperties.getProperty("storePassword")
                keyAlias = medimateSigningProperties.getProperty("keyAlias")
                keyPassword = medimateSigningProperties.getProperty("keyPassword")
            }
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

tasks.matching { it.name == "preStagingReleaseBuild" || it.name == "preProductionReleaseBuild" }.configureEach {
    doFirst {
        check(releaseSigningPresent) { "Android release signing requires android/key.properties" }
    }
}

tasks.matching {
    it.name == "processProductionReleaseGoogleServices" ||
        it.name == "processProductionProfileGoogleServices"
}.configureEach {
    doFirst {
        val productionConfig = file("src/production/google-services.json")
        check(productionConfig.isFile) { "Production requires android/app/src/production/google-services.json" }
        fun projectId(config: File): String? {
            val data = JsonSlurper().parse(config) as? Map<*, *>
            return (data?.get("project_info") as? Map<*, *>)?.get("project_id") as? String
        }
        val productionProject = projectId(productionConfig)
        val nonProductionProjects = listOf(file("google-services.json"), file("src/staging/google-services.json"))
            .filter { it.isFile }.map { projectId(it) }
        check(!productionProject.isNullOrBlank() && productionProject !in nonProductionProjects) {
            "Production must use its own Firebase project"
        }
    }
}
