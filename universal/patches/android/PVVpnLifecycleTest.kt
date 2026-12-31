package com.pvnetwork.vpn

import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import java.net.InetAddress
import java.net.ServerSocket
import java.util.UUID
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Emulator-only native VPN/TUN start-stop acceptance gate.
 *
 * Runs against the same patched Kotlin service and native pvxray AAR as
 * PVNetwork. The CI emulator pregrants ACTIVATE_VPN and is not a user device.
 * This does NOT establish actual external proxy, DNS, IPv6 or no-leak proof.
 */
@RunWith(AndroidJUnit4::class)
class PVVpnLifecycleTest {
    private val app get() = InstrumentationRegistry.getInstrumentation().targetContext

    private fun fixture(port: Int) = """
        {
          "log": {"loglevel":"warning"},
          "inbounds": [
            {"tag":"tun-in","protocol":"tun","settings":{"name":"pvnetwork0","mtu":1500,"userLevel":0}}
          ],
          "outbounds": [
            {"tag":"drop","protocol":"blackhole","settings":{}},
            {"tag":"proof","protocol":"freedom",
             "settings":{"redirect":"127.0.0.1:$port","finalRules":[{"action":"allow","ip":["127.0.0.1/32"]}]}}
          ],
          "routing":{"domainStrategy":"AsIs","rules":[
            {"type":"field","inboundTag":["tun-in"],"network":"tcp","ip":["192.0.2.1/32"],
             "port":18443,"outboundTag":"proof"}
          ]}
        }
    """.trimIndent()

    private fun waitFor(timeoutMs: Long, condition: () -> Boolean): Boolean {
        val limit = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < limit) {
            if (condition()) return true
            Thread.sleep(100L)
        }
        return condition()
    }

    /**
     * The app UID is deliberately excluded from VpnService. The probe must
     * originate in a different UID and must NOT dial the listener directly.
     * Only the emulator TUN can deliver the challenge to loopback. All other
     * traffic is dropped in this synthetic fixture. No Internet host is used.
     */
    private fun provePacketFlow(server: ServerSocket) {
        check(Build.VERSION.SDK_INT >= 31) { "Run the packet proof on the API 35 CI emulator" }
        val shell = InstrumentationRegistry.getInstrumentation().uiAutomation
        val challenge = UUID.randomUUID().toString()
        val answer = UUID.randomUUID().toString()
        // -w bounds connect time. The future also bounds a stalled reply.
        val pipes = shell.executeShellCommandRw("toybox nc -w 10 192.0.2.1 18443")
        ParcelFileDescriptor.AutoCloseInputStream(pipes[0]).bufferedReader().use { stdout ->
            ParcelFileDescriptor.AutoCloseOutputStream(pipes[1]).use { stdin ->
                stdin.write("$challenge\n".toByteArray())
                stdin.flush()
                server.soTimeout = 11500
                server.accept().use { socket ->
                    check(socket.inetAddress.isLoopbackAddress)
                    socket.soTimeout = 3000
                    check(socket.getInputStream().bufferedReader().readLine() == challenge) {
                        "TUN did not deliver the expected request"
                    }
                    socket.getOutputStream().write("$answer\n".toByteArray())
                    socket.getOutputStream().flush()
                }
                val result = FutureTask<String?> { stdout.readLine() }
                Thread(result, "pvnetwork-ci-reply").apply { isDaemon = true }.start()
                check(result.get(5, TimeUnit.SECONDS) == answer) {
                    "TUN did not deliver the expected response"
                }
            }
        }
        android.util.Log.i("PVNetworkTest", "Local TCP round trip through the Android TUN succeeded")
    }

    @Test
    fun actualNativeTunCanStartStopAndRestartWithoutStaleState() {
        if (Build.VERSION.SDK_INT >= 33) {
            val profile = PVIkev2.profile("vpn.example.invalid", "test@example.invalid", "synthetic")
            assertTrue(profile.serverAddr == "vpn.example.invalid" && !profile.isBypassable && profile.maxMtu == 1400)
            android.util.Log.i("PVNetworkTest", "Built system IKEv2 profile without provisioning")
        }
        ServerSocket(0, 1, InetAddress.getByName("127.0.0.1")).use { listener ->
            exerciseTunnel(listener)
        }
    }

    private fun exerciseTunnel(listener: ServerSocket) {
        val config = fixture(listener.localPort)
        assertTrue("native pvxray was not linked", PvxrayBridge.available)
        assertTrue("native version missing", PvxrayBridge.version().isNotBlank())
        PvxrayBridge.initEnvironment(app.filesDir.absolutePath, app.filesDir.absolutePath)
        // The only inputs here are the fixed synthetic literals above.
        // Compare with the old unnamed configuration to isolate a parser
        // failure from an Android VpnService or TUN failure.
        val unnamed = config.replace("\"name\":\"pvnetwork0\",", "")
        val legacyError = runCatching { PvxrayBridge.validate(unnamed) }.exceptionOrNull()
        if (legacyError?.message?.contains("fail to get system interface information") == true) {
            android.util.Log.i("PVNetworkTest", "Unnamed TUN rejected during interface enumeration")
        }
        PvxrayBridge.validate(config)
        assertNull(
            "VPN permission missing; grant ACTIVATE_VPN only on the disposable emulator",
            VpnService.prepare(app),
        )
        val launch = app.packageManager.getLaunchIntentForPackage(app.packageName)
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            app.startActivity(launch)
        }
        Thread.sleep(600L)

        for (cycle in 1..3) {
            val intent = Intent(app, PVVpnService::class.java)
                .setAction(PVVpnService.ACTION_START)
                .putExtra(PVVpnService.EXTRA_CONFIG, config)

            try {
                if (Build.VERSION.SDK_INT >= 26) {
                    app.startForegroundService(intent)
                } else {
                    app.startService(intent)
                }
                assertTrue(
                    "cycle $cycle: native TUN did not start within 12 seconds",
                    waitFor(12_000L) { PvxrayBridge.isRunning() },
                )
                // Native startup and Android routing are separate. A SYN sent
                // before ConnectivityService applies the VPN to the shell UID
                // is pinned to the previous network for its entire lifetime.
                InstrumentationRegistry.getInstrumentation().waitForIdleSync()
                Thread.sleep(1000L)
                assertTrue("cycle $cycle: lost TUN ownership", PVVpnService.hasNativeOwner())
                android.util.Log.i("PVNetworkTest", "Cycle $cycle: checking shell UID packet delivery")
                provePacketFlow(listener)
            } finally {
                val stop = Intent(app, PVVpnService::class.java)
                    .setAction(PVVpnService.ACTION_STOP)
                app.startService(stop)
                assertTrue(
                    "cycle $cycle: native Xray did not stop within 12 seconds",
                    waitFor(12_000L) { !PvxrayBridge.isRunning() && !PVVpnService.hasNativeOwner() },
                )
                assertFalse(
                    "cycle $cycle: Xray remained active after stop",
                    PvxrayBridge.isRunning(),
                )
            }
            InstrumentationRegistry.getInstrumentation().waitForIdleSync()
            Thread.sleep(750L)
        }
    }
}
