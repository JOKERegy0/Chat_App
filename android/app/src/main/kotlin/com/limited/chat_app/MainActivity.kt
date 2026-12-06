package com.kiura

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.spec.ECGenParameterSpec

class MainActivity : FlutterActivity() {

    private val channelName = "com.kiura.secure/device"
    private val keyAlias = "kiura_device_key_v1"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getPublicKey" -> result.success(getOrCreatePublicKey())
                        "sign" -> {
                            val data = call.argument<String>("data")
                            if (data == null) {
                                result.error("bad_args", "data is required", null)
                            } else {
                                result.success(sign(data))
                            }
                        }
                        "deviceModel" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}")
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("device_key_error", e.message, null)
                }
            }
    }

    private fun keyStore(): KeyStore {
        val store = KeyStore.getInstance("AndroidKeyStore")
        store.load(null)
        return store
    }

    // The private key is created inside the phone's secure hardware and never leaves it.
    private fun createKey(strongBox: Boolean) {
        val generator = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore")
        val builder = KeyGenParameterSpec.Builder(keyAlias, KeyProperties.PURPOSE_SIGN)
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)
        if (strongBox && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            builder.setIsStrongBoxBacked(true)
        }
        generator.initialize(builder.build())
        generator.generateKeyPair()
    }

    private fun getOrCreatePublicKey(): String {
        val store = keyStore()
        if (!store.containsAlias(keyAlias)) {
            try {
                createKey(true) // the dedicated security chip, when the phone has one
            } catch (e: Exception) {
                if (keyStore().containsAlias(keyAlias)) keyStore().deleteEntry(keyAlias)
                createKey(false) // the normal hardware-backed store
            }
        }
        val certificate = keyStore().getCertificate(keyAlias)
            ?: throw IllegalStateException("device key was not created")
        return Base64.encodeToString(certificate.publicKey.encoded, Base64.NO_WRAP)
    }

    private fun sign(data: String): String {
        val key = keyStore().getKey(keyAlias, null) as PrivateKey
        val signature = Signature.getInstance("SHA256withECDSA")
        signature.initSign(key)
        signature.update(data.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(signature.sign(), Base64.NO_WRAP)
    }
}
