package com.pvnetwork.vpn

import android.app.Activity
import android.content.pm.PackageManager
import android.net.Ikev2VpnProfile
import android.net.VpnManager
import android.net.VpnProfileState
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Android 13 is the first version exposing the profile session ID and state.
// Do not claim a session on platforms that cannot report its lifecycle.
object PVIkev2 {
    const val REQUEST = 4713
    private var waiting: MethodChannel.Result? = null
    private var session: String? = null
    private var reserved = false

    @android.annotation.TargetApi(33)
    fun profile(server: String, user: String, password: String): Ikev2VpnProfile =
        Ikev2VpnProfile.Builder(server, user)
            .setAuthUsernamePassword(user, password, null)
            .setBypassable(false).setMaxMtu(1400).build()

    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "com.pvnetwork.vpn/ikev2").setMethodCallHandler { call, result ->
            val supported = Build.VERSION.SDK_INT >= 33 &&
                activity.packageManager.hasSystemFeature(PackageManager.FEATURE_IPSEC_TUNNELS)
            if (call.method == "available") {
                result.success(supported)
                return@setMethodCallHandler
            }
            if (!supported || Build.VERSION.SDK_INT < 33) {
                result.error("engine-unavailable", null, null)
                return@setMethodCallHandler
            }
            try {
                val manager = activity.getSystemService(VpnManager::class.java) ?: error("No VPN manager")
                when (call.method) {
                    "connect" -> {
                        val server = call.argument<String>("server") ?: error("Missing server")
                        val user = call.argument<String>("username") ?: error("Missing user")
                        val password = call.argument<String>("password") ?: error("Missing password")
                        val current = manager.provisionedVpnProfileState
                        if (reserved || waiting != null || (current != null &&
                                current.state != VpnProfileState.STATE_DISCONNECTED &&
                                current.state != VpnProfileState.STATE_FAILED)) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val profile = profile(server, user, password)
                        val prompt = manager.provisionVpnProfile(profile)
                        reserved = true
                        if (prompt != null) {
                            waiting = result
                            activity.startActivityForResult(prompt, REQUEST)
                        } else {
                            session = manager.startProvisionedVpnProfileSession()
                            result.success(true)
                        }
                    }
                    "stage" -> {
                        val state = manager.provisionedVpnProfileState
                        val value = when {
                            state == null -> "disconnected"
                            session != null && state.sessionId != null && session != state.sessionId -> "failed"
                            state.state == VpnProfileState.STATE_CONNECTED -> "connected"
                            state.state == VpnProfileState.STATE_CONNECTING -> "connecting"
                            state.state == VpnProfileState.STATE_FAILED -> "failed"
                            else -> "disconnected"
                        }
                        result.success(value)
                    }
                    "disconnect" -> {
                        val pending = waiting
                        waiting = null
                        pending?.success(false)
                        if (reserved) {
                            val current = manager.provisionedVpnProfileState
                            if (current != null && current.sessionId != null && session != current.sessionId) {
                                result.error("busy", null, null)
                                return@setMethodCallHandler
                            }
                            if (current != null) {
                                manager.stopProvisionedVpnProfile()
                                manager.deleteProvisionedVpnProfile()
                            }
                            reserved = false
                            session = null
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                if (waiting === result) waiting = null
                result.error("ikev2-failed", null, null)
            }
        }
    }

    fun permission(activity: Activity, granted: Boolean) {
        val result = waiting ?: return
        waiting = null
        if (!granted || !reserved || Build.VERSION.SDK_INT < 33) {
            result.error("vpn-permission", null, null)
            return
        }
        try {
            val manager = activity.getSystemService(VpnManager::class.java) ?: error("No VPN manager")
            session = manager.startProvisionedVpnProfileSession()
            result.success(true)
        } catch (_: Exception) {
            result.error("start-failed", null, null)
        }
    }
}
