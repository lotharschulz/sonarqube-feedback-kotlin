package sonarqubefeedback

import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import io.ktor.server.application.Application
import io.ktor.server.testing.testApplication
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import java.net.URI
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration.Companion.seconds

class ApplicationTest {
    @Test
    fun `root path returns greeting`() =
        testApplication {
            application(Application::module)

            assertEquals("Hello, World!", client.get("/").bodyAsText())
        }

    @Test
    fun `main serves requests over http until server is stopped`() {
        val mainThread = thread(isDaemon = true) { main() }
        try {
            val port =
                runBlocking {
                    withTimeout(10.seconds) {
                        server.engine
                            .resolvedConnectors()
                            .single()
                            .port
                    }
                }

            assertEquals("Hello, World!", URI("http://localhost:$port/").toURL().readText())
        } finally {
            server.stop(gracePeriodMillis = 0, timeoutMillis = 1_000)
            mainThread.join(5_000)
        }
    }
}
