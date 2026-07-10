// Root-level Android build script for Heat Slide.
//
// The subprojects block registers an afterEvaluate hook BEFORE the
// evaluationDependsOn(":app") call, so every Android library module is
// forced up to compileSdk 36. Some transitive plugin dependencies
// (flutter_plugin_android_lifecycle, etc.) require 36 while the plugins
// themselves still declare compileSdk = 34 / 33 — without this override
// Gradle's CheckAarMetadata aborts the build. See
// .cursor/rules/gray_part_pitfalls.md §2 for the diagnosis.
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val relocatedBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(relocatedBuildDir)

subprojects {
    val moduleBuildDir: Directory = relocatedBuildDir.dir(project.name)
    project.layout.buildDirectory.value(moduleBuildDir)

    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
