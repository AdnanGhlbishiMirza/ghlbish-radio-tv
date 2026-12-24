package app.bathmubashir.live_player

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Finds TVs with Google Cast on the network, and tells lib/cast/cast_finder.dart about each one. */
class CastFinder(context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "app.bathmubashir/cast")
    private val nsd = context.applicationContext.getSystemService(Context.NSD_SERVICE) as NsdManager
    private val lock = (context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager)
        .createMulticastLock("cast").apply { setReferenceCounted(false) }
    private val main = Handler(Looper.getMainLooper())
    private var search: Search? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    stop()
                    lock.acquire()
                    search = Search().also { nsd.discoverServices(TYPE, NsdManager.PROTOCOL_DNS_SD, it) }
                    result.success(null)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        stop()
        channel.setMethodCallHandler(null)
    }

    private fun stop() {
        search?.end()
        search = null
        if (lock.isHeld) lock.release()
    }

    /** Android calls back on other threads; everything here moves to the main one. */
    private inner class Search : NsdManager.DiscoveryListener {
        private val waiting = ArrayDeque<NsdServiceInfo>()
        private var resolving = false
        private var started = false
        private var ended = false

        fun end() {
            ended = true
            if (started) runCatching { nsd.stopServiceDiscovery(this) }
        }

        override fun onDiscoveryStarted(type: String) {
            main.post {
                started = true
                if (ended) runCatching { nsd.stopServiceDiscovery(this) }
            }
        }

        override fun onServiceFound(service: NsdServiceInfo) {
            main.post {
                waiting.add(service)
                resolveNext()
            }
        }

        override fun onServiceLost(service: NsdServiceInfo) {
            main.post { if (!ended) channel.invokeMethod("lost", service.serviceName) }
        }

        override fun onDiscoveryStopped(type: String) = Unit
        override fun onStartDiscoveryFailed(type: String, error: Int) = Unit
        override fun onStopDiscoveryFailed(type: String, error: Int) = Unit

        /** Older Androids can only look up the address of one service at a time. */
        @Suppress("DEPRECATION")
        private fun resolveNext(attempt: Int = 1) {
            if (ended || resolving) return
            val service = waiting.firstOrNull() ?: return
            resolving = true
            nsd.resolveService(service, object : NsdManager.ResolveListener {
                override fun onServiceResolved(info: NsdServiceInfo) {
                    main.post {
                        report(service.serviceName, info)
                        next()
                    }
                }

                override fun onResolveFailed(info: NsdServiceInfo, error: Int) {
                    main.postDelayed({ if (attempt < 3) next(attempt + 1) else next() }, 300)
                }
            })
        }

        private fun next(attempt: Int = 1) {
            resolving = false
            if (attempt == 1) waiting.removeFirstOrNull()
            resolveNext(attempt)
        }

        @Suppress("DEPRECATION")
        private fun report(name: String, info: NsdServiceInfo) {
            val host = info.host?.hostAddress ?: return
            if (ended) return
            fun text(key: String) = info.attributes[key]?.toString(Charsets.UTF_8)
            channel.invokeMethod(
                "found",
                mapOf(
                    "service" to name, "id" to text("id"), "name" to text("fn"), "model" to text("md"),
                    "host" to host, "port" to info.port,
                ),
            )
        }
    }

    private companion object {
        const val TYPE = "_googlecast._tcp"
    }
}
