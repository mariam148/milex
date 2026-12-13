package com.example.milex

import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.exceptions.ClearCredentialException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val credentialExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "milex/google_credentials")
            .setMethodCallHandler { call, result ->
                val manager = CredentialManager.create(this)
                when (call.method) {
                    "signIn" -> {
                        val clientId = call.argument<String>("clientId")
                        val nonce = call.argument<String>("nonce")
                        if (clientId.isNullOrBlank() || nonce.isNullOrBlank()) {
                            result.error("configuration", "Google client ID and nonce are required.", null)
                            return@setMethodCallHandler
                        }
                        val option = GetSignInWithGoogleOption.Builder(clientId).setNonce(nonce).build()
                        val request = GetCredentialRequest.Builder().addCredentialOption(option).build()
                        manager.getCredentialAsync(this, request, null, credentialExecutor,
                            object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                                override fun onResult(response: GetCredentialResponse) {
                                    val credential = response.credential
                                    runOnUiThread {
                                        try {
                                            if (credential !is CustomCredential || credential.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                                                result.error("credential", "Google returned an unexpected credential.", null)
                                            } else {
                                                result.success(GoogleIdTokenCredential.createFrom(credential.data).idToken)
                                            }
                                        } catch (e: Exception) {
                                            result.error("credential", "Could not read Google credential.", null)
                                        }
                                    }
                                }
                                override fun onError(error: GetCredentialException) {
                                    runOnUiThread {
                                        val code = if (error is GetCredentialCancellationException) "canceled" else "google_error"
                                        result.error(code, "Google sign-in could not finish.", null)
                                    }
                                }
                            })
                    }
                    "signOut" -> manager.clearCredentialStateAsync(ClearCredentialStateRequest(), null, credentialExecutor,
                        object : CredentialManagerCallback<Void?, ClearCredentialException> {
                            override fun onResult(response: Void?) { runOnUiThread { result.success(null) } }
                            override fun onError(error: ClearCredentialException) { runOnUiThread { result.error("signout", "Could not clear credential state.", null) } }
                        })
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        credentialExecutor.shutdown()
        super.onDestroy()
    }
}
