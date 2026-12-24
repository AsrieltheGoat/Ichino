package moe.ichino.ichino

import android.app.AlertDialog
import android.nfc.NfcAdapter
import android.nfc.tech.NfcF
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var scanDialog: AlertDialog? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ichino/nfc")
            .setMethodCallHandler { call, result ->
                if (call.method == "scan") scan(result) else result.notImplemented()
            }
    }

    private fun scan(result: MethodChannel.Result) {
        val adapter = NfcAdapter.getDefaultAdapter(this)
        if (adapter == null || !adapter.isEnabled || scanDialog != null) {
            result.error("unavailable", "Check that your phone supports NFC and NFC is enabled.", null)
            return
        }
        val dialog = AlertDialog.Builder(this)
            .setMessage("Hold one card against the back of your phone.")
            .setNegativeButton("Cancel", null)
            .create()
        var response: String? = null
        dialog.setOnDismissListener {
            scanDialog = null
            adapter.disableReaderMode(this)
            result.success(response)
        }
        scanDialog = dialog
        dialog.show()
        val flags = NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_F or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
        adapter.enableReaderMode(this, { tag ->
            runOnUiThread {
                if (dialog.isShowing) {
                    response = when {
                        NfcF.get(tag) != null -> "felica"
                        tag.id?.size == 4 -> tag.id.joinToString("") { "%02X".format(it) }
                        else -> "unsupported"
                    }
                    dialog.dismiss()
                }
            }
        }, flags, null)
    }

    override fun onPause() {
        scanDialog?.dismiss()
        super.onPause()
    }
}
