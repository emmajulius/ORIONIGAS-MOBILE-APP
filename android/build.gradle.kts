allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

// Keep Kotlin + maps-utils on a 2.1-compatible set so plugin modules compile.
subprojects {
    configurations.configureEach {
        resolutionStrategy {
            force("org.jetbrains.kotlin:kotlin-stdlib:2.1.10")
            force("org.jetbrains.kotlin:kotlin-stdlib-jdk7:2.1.10")
            force("org.jetbrains.kotlin:kotlin-stdlib-jdk8:2.1.10")
            force("org.jetbrains.kotlin:kotlin-stdlib-common:2.1.10")
            force("com.google.maps.android:android-maps-utils:3.19.0")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
