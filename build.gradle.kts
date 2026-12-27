import org.gradle.api.tasks.testing.logging.TestExceptionFormat
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    kotlin("jvm") version "2.4.21"
    application
    jacoco
}

repositories {
    mavenCentral()
}

dependencies {
    implementation("io.ktor:ktor-server-core:3.6.0")
    implementation("io.ktor:ktor-server-netty:3.6.0")
    implementation("ch.qos.logback:logback-classic:1.5.18")
    testImplementation(kotlin("test"))
    testImplementation("io.ktor:ktor-server-test-host:3.6.0")
}

kotlin {
    jvmToolchain(27)
    compilerOptions {
        allWarningsAsErrors.set(true)
        jvmTarget.set(JvmTarget.JVM_26)
    }
}

// Kotlin 2.4 cannot emit Java 27 bytecode yet; Java must match or the build fails.
java {
    targetCompatibility = JavaVersion.VERSION_26
    sourceCompatibility = JavaVersion.VERSION_26
}

tasks.test {
    useJUnitPlatform()
    // Random free port, so tests pass while the app is running on its default port.
    environment("PORT", "0")
    // Print expected/actual values: the Stop hook feeds this output back to the agent.
    testLogging.exceptionFormat = TestExceptionFormat.FULL
}

// XML is the format SonarQube imports; see sonar-project.properties.
tasks.jacocoTestReport {
    dependsOn(tasks.test)
    reports.xml.required = true
}

application {
    mainClass.set("sonarqubefeedback.ApplicationKt")
}
