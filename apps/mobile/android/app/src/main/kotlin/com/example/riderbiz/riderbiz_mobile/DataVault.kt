package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * ADR-003 §15 y §26.1 (05-12-2026): los datos de la jornada se guardan
 * cifrados. Una clave AES-256 no exportable vive en el Android Keystore; con
 * ella se cifran las preferencias de la jornada y se envuelve la clave
 * aleatoria de las bases de datos (SQLite3 Multiple Ciphers). Nada de esto
 * sale del móvil ni va a la copia de seguridad (data_extraction_rules).
 * Los diagnósticos llevan solo el resultado, nunca claves ni datos.
 */
class DataVault(context: Context, messenger: BinaryMessenger) {
    private val prefs = context.getSharedPreferences("riderbiz_vault", Context.MODE_PRIVATE)

    init {
        MethodChannel(messenger, "riderbiz/vault").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "databaseKey" -> result.success(databaseKey())
                    "seal" -> result.success(seal(call.argument<String>("text").orEmpty()))
                    "open" -> result.success(open(call.argument<String>("text").orEmpty()))
                    else -> result.notImplemented()
                }
            } catch (exception: Exception) {
                result.error("vault", exception.javaClass.simpleName, null)
            }
        }
    }

    private fun keystoreKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getEntry(ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return generator.generateKey()
    }

    private fun encrypt(plain: ByteArray): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, keystoreKey())
        val sealed = cipher.iv + cipher.doFinal(plain)
        return Base64.encodeToString(sealed, Base64.NO_WRAP)
    }

    private fun decrypt(text: String): ByteArray {
        val sealed = Base64.decode(text, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, keystoreKey(), GCMParameterSpec(128, sealed, 0, 12))
        return cipher.doFinal(sealed, 12, sealed.size - 12)
    }

    /** Hex of the 32-byte database key, created once and kept wrapped. */
    @Synchronized
    private fun databaseKey(): String {
        val wrapped = prefs.getString("databaseKey", null)
        val key = if (wrapped != null) {
            decrypt(wrapped)
        } else {
            ByteArray(32).also { SecureRandom().nextBytes(it) }.also {
                prefs.edit().putString("databaseKey", encrypt(it)).commit()
            }
        }
        return key.joinToString("") { "%02x".format(it) }
    }

    private fun seal(text: String) = PREFIX + encrypt(text.toByteArray(Charsets.UTF_8))

    private fun open(text: String): String {
        require(text.startsWith(PREFIX))
        return String(decrypt(text.removePrefix(PREFIX)), Charsets.UTF_8)
    }

    companion object {
        private const val ALIAS = "riderbiz_vault_v1"
        private const val PREFIX = "rbv1:"
    }
}
