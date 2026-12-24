package xyz.losslessmusic.app

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Test
import kotlin.coroutines.ContinuationInterceptor

class DownloadServiceCommandsTest {
    @Test fun batchesAreTakenOnceByToken() {
        val batches = PendingDownloadBatches()
        val first = batches.put("first")
        val second = batches.put("second")
        assertEquals("second", batches.take(second))
        assertEquals(null, batches.take(second))
        assertEquals("first", batches.take(first))
    }

    @Test fun laterCommandsWaitForStartupAndStoppedSnapshot() = runBlocking {
        val dispatcher = coroutineContext[ContinuationInterceptor] as CoroutineDispatcher
        val commands = DownloadServiceCommands(this, dispatcher)
        val starting = CompletableDeferred<Unit>()
        val parsed = CompletableDeferred<Unit>()
        val stopping = CompletableDeferred<Unit>()
        val stoppedSnapshot = CompletableDeferred<Unit>()
        val restarted = CompletableDeferred<Unit>()
        val events = mutableListOf<String>()
        try {
            commands.submit {
                starting.complete(Unit)
                parsed.await()
                events.add("start")
            }
            commands.submit { events.add("pause") }
            commands.submit { events.add("cancel") }
            commands.submit {
                events.add("stop")
                stopping.complete(Unit)
                stoppedSnapshot.await()
            }
            commands.submit {
                events.add("restart")
                restarted.complete(Unit)
            }
            withTimeout(2000) {
                starting.await()
                assertEquals(emptyList<String>(), events)
                parsed.complete(Unit)
                stopping.await()
                assertEquals(listOf("start", "pause", "cancel", "stop"), events)
                stoppedSnapshot.complete(Unit)
                restarted.await()
                assertEquals(listOf("start", "pause", "cancel", "stop", "restart"), events)
            }
        } finally {
            commands.close()
        }
    }

    @Test fun failingCommandDoesNotStopLaterCommands() = runBlocking {
        val dispatcher = coroutineContext[ContinuationInterceptor] as CoroutineDispatcher
        val commands = DownloadServiceCommands(this, dispatcher)
        val ran = CompletableDeferred<Unit>()
        try {
            commands.submit { error("cancel failed") }
            commands.submit { ran.complete(Unit) }
            withTimeout(2000) { ran.await() }
        } finally {
            commands.close()
        }
    }
}
