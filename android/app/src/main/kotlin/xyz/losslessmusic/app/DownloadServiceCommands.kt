package xyz.losslessmusic.app

import android.util.Log
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.launch

/** Keeps later commands behind a start while its disk work is suspended. */
internal class DownloadServiceCommands(scope: CoroutineScope, dispatcher: CoroutineDispatcher) {
    private val pending = Channel<suspend () -> Unit>(Channel.UNLIMITED)
    private val consumer = scope.launch(dispatcher) {
        for (command in pending) {
            // One failing command must not stop pause/stop/cancel behind it.
            try {
                command()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                runCatching { Log.w("DownloadService", "command failed", e) }
            }
        }
    }

    fun submit(command: suspend () -> Unit) {
        pending.trySend(command)
    }

    fun close() {
        pending.cancel()
        consumer.cancel()
    }
}
