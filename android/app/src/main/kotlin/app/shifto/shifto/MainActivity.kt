package app.shifto.shifto

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.AlarmClock
import android.provider.CalendarContract
import android.provider.OpenableColumns
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private val CHANNEL = "app.shifto/native"
    private val REQ_READ_CALENDAR = 4012
    private var pendingCalendarResult: MethodChannel.Result? = null
    private var nativeChannel: MethodChannel? = null
    private var pendingFilePayload: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            }
            else -> null
        }
        if (uri == null) return
        try {
            var displayName = "archivo.shifto"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getString(0)
                    if (!n.isNullOrBlank()) displayName = n.take(80)
                }
            }
            val baos = ByteArrayOutputStream()
            contentResolver.openInputStream(uri)?.use { input ->
                val buf = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buf)
                    if (read <= 0) break
                    total += read
                    if (total > 600000) return
                    baos.write(buf, 0, read)
                }
            }
            val text = baos.toString("UTF-8").trim()
            if (!text.startsWith("SHIFTO1:") && !text.startsWith("SHIFTOBK1:")) return
            val payload = mapOf("name" to displayName, "content" to text)
            val ch = nativeChannel
            if (ch != null) {
                runOnUiThread { ch.invokeMethod("onIncomingFile", payload) }
            } else {
                pendingFilePayload = payload
            }
        } catch (_: Exception) {}
    }

    private fun hasCalendarPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED
    }

    private fun queryDeviceCalendars(): List<Any> {
        val list = mutableListOf<Any>()
        if (!hasCalendarPermission()) return list
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.CALENDAR_COLOR
        )
        try {
            val cursor = contentResolver.query(
                CalendarContract.Calendars.CONTENT_URI,
                projection,
                null,
                null,
                "${CalendarContract.Calendars.CALENDAR_DISPLAY_NAME} ASC"
            )
            cursor?.use { c ->
                while (c.moveToNext() && list.size < 50) {
                    val id = c.getLong(0)
                    val name = c.getString(1)?.trim()?.take(60) ?: "Calendario"
                    val account = c.getString(2)?.trim()?.take(60) ?: ""
                    val color = c.getInt(3)
                    list.add(mapOf("id" to id, "name" to name, "account" to account, "color" to color))
                }
            }
        } catch (_: Exception) {}
        return list
    }

    private fun queryCalendarEvents(calendarId: Long, year: Int): List<Any> {
        val list = mutableListOf<Any>()
        if (!hasCalendarPermission()) return list
        val startCal = Calendar.getInstance().apply {
            set(year, Calendar.JANUARY, 1, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val endCal = Calendar.getInstance().apply {
            set(year, Calendar.DECEMBER, 31, 23, 59, 59)
            set(Calendar.MILLISECOND, 999)
        }
        val uriBuilder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(uriBuilder, startCal.timeInMillis)
        ContentUris.appendId(uriBuilder, endCal.timeInMillis)

        val projection = arrayOf(
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY
        )
        val selection = "${CalendarContract.Instances.CALENDAR_ID} = ?"
        val args = arrayOf(calendarId.toString())

        try {
            val cursor = contentResolver.query(
                uriBuilder.build(),
                projection,
                selection,
                args,
                "${CalendarContract.Instances.BEGIN} ASC"
            )
            cursor?.use { c ->
                val utcCal = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
                val localCal = Calendar.getInstance()
                while (c.moveToNext() && list.size < 2500) {
                    val rawTitle = c.getString(0)?.trim() ?: continue
                    if (rawTitle.isEmpty()) continue
                    val title = rawTitle.take(80)
                    val beginMs = c.getLong(1)
                    val endMs = c.getLong(2)
                    val allDay = c.getInt(3) == 1

                    if (allDay) {
                        utcCal.timeInMillis = beginMs
                        val sy = utcCal.get(Calendar.YEAR)
                        val sm = utcCal.get(Calendar.MONTH)
                        val sd = utcCal.get(Calendar.DAY_OF_MONTH)
                        val spanDays = (((endMs - beginMs) / 86400000L).toInt()).coerceIn(1, 31)
                        val iter = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
                            set(sy, sm, sd, 12, 0, 0)
                        }
                        for (i in 0 until spanDays) {
                            if (iter.get(Calendar.YEAR) == year) {
                                val dk = String.format(
                                    Locale.US,
                                    "%04d-%02d-%02d",
                                    iter.get(Calendar.YEAR),
                                    iter.get(Calendar.MONTH) + 1,
                                    iter.get(Calendar.DAY_OF_MONTH)
                                )
                                list.add(mapOf("dateKey" to dk, "title" to title))
                            }
                            iter.add(Calendar.DAY_OF_MONTH, 1)
                        }
                    } else {
                        localCal.timeInMillis = beginMs
                        if (localCal.get(Calendar.YEAR) == year) {
                            val dk = String.format(
                                Locale.US,
                                "%04d-%02d-%02d",
                                localCal.get(Calendar.YEAR),
                                localCal.get(Calendar.MONTH) + 1,
                                localCal.get(Calendar.DAY_OF_MONTH)
                            )
                            list.add(mapOf("dateKey" to dk, "title" to title))
                        }
                    }
                }
            }
        } catch (_: Exception) {}
        return list
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_READ_CALENDAR) {
            val res = pendingCalendarResult
            pendingCalendarResult = null
            if (res != null) {
                if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                    res.success(queryDeviceCalendars())
                } else {
                    res.error("PERMISSION_DENIED", "Permiso denegado", null)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        nativeChannel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncData" -> {
                    val payload = call.argument<String>("payload") ?: "{}"
                    getSharedPreferences(ShiftoWidgetRenderer.PREFS, Context.MODE_PRIVATE)
                        .edit()
                        .putString(ShiftoWidgetRenderer.KEY_PAYLOAD, payload)
                        .apply()
                    ShiftoWidgetRenderer.updateAllWidgets(this)
                    try {
                        val req = PutDataMapRequest.create("/shifto/sync").apply {
                            dataMap.putString("payload", payload)
                            dataMap.putLong("ts", System.currentTimeMillis())
                        }.asPutDataRequest().setUrgent()
                        Wearable.getDataClient(this).putDataItem(req)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "setAlarm" -> {
                    val hour = (call.argument<Int>("hour") ?: 7).coerceIn(0, 23)
                    val minute = (call.argument<Int>("minute") ?: 0).coerceIn(0, 59)
                    val message = (call.argument<String>("message") ?: "Shifto").take(60)
                    try {
                        val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
                            putExtra(AlarmClock.EXTRA_HOUR, hour)
                            putExtra(AlarmClock.EXTRA_MINUTES, minute)
                            putExtra(AlarmClock.EXTRA_MESSAGE, message)
                            putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "consumePendingFile" -> {
                    val p = pendingFilePayload
                    pendingFilePayload = null
                    result.success(p)
                }
                "listDeviceCalendars" -> {
                    if (hasCalendarPermission()) {
                        result.success(queryDeviceCalendars())
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        pendingCalendarResult = result
                        requestPermissions(arrayOf(Manifest.permission.READ_CALENDAR), REQ_READ_CALENDAR)
                    } else {
                        result.success(emptyList<Any>())
                    }
                }
                "readDeviceCalendarEvents" -> {
                    val calId = call.argument<Number>("calendarId")?.toLong()
                    val year = call.argument<Int>("year") ?: Calendar.getInstance().get(Calendar.YEAR)
                    if (calId == null || !hasCalendarPermission()) {
                        result.success(emptyList<Any>())
                    } else {
                        result.success(queryCalendarEvents(calId, year))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
