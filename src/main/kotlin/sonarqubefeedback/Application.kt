package sonarqubefeedback

import io.ktor.server.application.Application
import io.ktor.server.engine.embeddedServer
import io.ktor.server.netty.Netty
import io.ktor.server.response.respondText
import io.ktor.server.routing.get
import io.ktor.server.routing.routing

private const val DEFAULT_PORT = "8080"

internal val server =
    embeddedServer(
        Netty,
        port = System.getenv().getOrDefault("PORT", DEFAULT_PORT).toInt(),
        module = Application::module,
    )

fun main() {
    server.start(wait = true)
}

fun Application.module() {
    routing {
        get("/") { call.respondText("Hello, World!") }
    }
}
