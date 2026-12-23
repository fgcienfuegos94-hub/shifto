package app.shifto.shifto

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

object ShiftoWidgetRenderer {
    const val PREFS = "shifto_sync"
    const val KEY_PAYLOAD = "payload"

    private val WEEK_LETTERS = arrayOf("L", "M", "X", "J", "V", "S", "D")

    private fun contrast(color: Int): Int {
        val lum = (0.299 * Color.red(color) + 0.587 * Color.green(color) + 0.114 * Color.blue(color)) / 255.0
        return if (lum > 0.54) Color.parseColor("#161614") else Color.parseColor("#FDFDFB")
    }

    private fun parsePayload(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_PAYLOAD, null)
        return try { if (raw != null) JSONObject(raw) else null } catch (_: Exception) { null }
    }

    private fun dateKey(cal: Calendar): String =
        String.format(Locale.US, "%04d-%02d-%02d", cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))

    fun renderWeekBitmap(context: Context): Bitmap {
        val w = 880
        val h = 230
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val data = parsePayload(context)
        val isDark = data?.optBoolean("isDark", false) ?: false
        val partnerMode = data?.optBoolean("partnerMode", false) ?: false
        val shifts = data?.optJSONObject("shifts")
        val entries = data?.optJSONObject("entries")
        val partner = data?.optJSONObject("partner")

        val bg = if (isDark) Color.parseColor("#161614") else Color.parseColor("#F6F5F0")
        val surface = if (isDark) Color.parseColor("#21211E") else Color.parseColor("#FFFFFF")
        val ink = if (isDark) Color.parseColor("#F6F5F0") else Color.parseColor("#161614")
        val muted = if (isDark) Color.parseColor("#9C9A92") else Color.parseColor("#6E6C65")
        val line = if (isDark) Color.parseColor("#32322D") else Color.parseColor("#DAD7CE")
        val amber = Color.parseColor("#E5A93B")

        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = bg
        c.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), 28f, 28f, p)

        // Cabecera compacta
        val today = Calendar.getInstance()
        val todayKey = dateKey(today)
        val monthStr = SimpleDateFormat("MMMM yyyy", Locale.getDefault()).format(today.time).uppercase(Locale.getDefault())
        p.color = muted
        p.textSize = 22f
        p.typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
        c.drawText("SHIFTO · $monthStr", 24f, 34f, p)

        // Lunes de esta semana
        val cal = Calendar.getInstance()
        val offsetToMon = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7
        cal.add(Calendar.DAY_OF_MONTH, -offsetToMon)

        val padX = 18f
        val gap = 8f
        val cellW = (w - padX * 2 - gap * 6) / 7f
        val topY = 48f
        val botY = h - 18f

        for (i in 0 until 7) {
            val left = padX + i * (cellW + gap)
            val rect = RectF(left, topY, left + cellW, botY)
            val k = dateKey(cal)
            val isToday = k == todayKey
            val entry = entries?.optJSONObject(k)
            val code = entry?.optString("code", "")?.takeIf { it.isNotEmpty() }
            val hasNote = (entry?.optString("note", "") ?: "").isNotEmpty()
            val shObj = if (code != null) shifts?.optJSONObject(code) else null
            val shColor = shObj?.optLong("color", 0xFFE5A93BL)?.toInt()

            p.style = Paint.Style.FILL
            p.color = if (shColor != null) Color.argb(if (isDark) 210 else 235, Color.red(shColor), Color.green(shColor), Color.blue(shColor)) else surface
            c.drawRoundRect(rect, 12f, 12f, p)

            p.style = Paint.Style.STROKE
            p.strokeWidth = if (isToday) 4f else 1.5f
            p.color = if (isToday) (if (isDark) amber else ink) else line
            c.drawRoundRect(rect, 12f, 12f, p)

            val fg = if (shColor != null) contrast(shColor) else ink
            val subFg = if (shColor != null) fg else muted

            p.style = Paint.Style.FILL
            p.textAlign = Paint.Align.CENTER
            p.color = subFg
            p.textSize = 20f
            p.typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            c.drawText("${WEEK_LETTERS[i]}${cal.get(Calendar.DAY_OF_MONTH)}", rect.centerX(), topY + 30f, p)

            if (code != null) {
                p.color = fg
                p.textSize = 44f
                p.typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
                c.drawText(code, rect.centerX(), topY + 96f, p)
            } else {
                p.color = muted
                p.textSize = 26f
                c.drawText("·", rect.centerX(), topY + 92f, p)
            }

            if (hasNote) {
                p.color = fg
                c.drawCircle(rect.right - 12f, topY + 14f, 5f, p)
            }

            if (partnerMode) {
                val pObj = partner?.optJSONObject(k)
                val pCode = pObj?.optString("code", "") ?: ""
                val pCol = if (pCode.isNotEmpty()) pObj!!.optLong("color", 0xFF7A7A7AL).toInt() else line
                val bar = RectF(rect.left + 4f, rect.bottom - 26f, rect.right - 4f, rect.bottom - 4f)
                p.color = pCol
                c.drawRoundRect(bar, 6f, 6f, p)
                p.color = if (pCode.isNotEmpty()) contrast(pCol) else muted
                p.textSize = 16f
                c.drawText(if (pCode.isNotEmpty()) pCode else "·", bar.centerX(), bar.bottom - 5f, p)
            }
            cal.add(Calendar.DAY_OF_MONTH, 1)
        }
        return bmp
    }

    fun renderMonthBitmap(context: Context): Bitmap {
        val w = 800
        val h = 800
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val data = parsePayload(context)
        val isDark = data?.optBoolean("isDark", false) ?: false
        val partnerMode = data?.optBoolean("partnerMode", false) ?: false
        val shifts = data?.optJSONObject("shifts")
        val entries = data?.optJSONObject("entries")
        val partner = data?.optJSONObject("partner")

        val bg = if (isDark) Color.parseColor("#161614") else Color.parseColor("#F6F5F0")
        val surface = if (isDark) Color.parseColor("#21211E") else Color.parseColor("#FFFFFF")
        val ink = if (isDark) Color.parseColor("#F6F5F0") else Color.parseColor("#161614")
        val muted = if (isDark) Color.parseColor("#9C9A92") else Color.parseColor("#6E6C65")
        val line = if (isDark) Color.parseColor("#32322D") else Color.parseColor("#DAD7CE")
        val amber = Color.parseColor("#E5A93B")

        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = bg
        c.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), 32f, 32f, p)

        val today = Calendar.getInstance()
        val todayKey = dateKey(today)
        val year = today.get(Calendar.YEAR)
        val month = today.get(Calendar.MONTH)
        val monthStr = SimpleDateFormat("MMMM yyyy", Locale.getDefault()).format(today.time).uppercase(Locale.getDefault())

        p.color = ink
        p.textSize = 34f
        p.typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
        c.drawText(monthStr, 28f, 54f, p)

        p.color = muted
        p.textSize = 20f
        p.textAlign = Paint.Align.RIGHT
        c.drawText("SHIFTO", w - 28f, 52f, p)

        val padX = 20f
        val colW = (w - padX * 2) / 7f

        // Cabecera L M X J V S D
        p.textAlign = Paint.Align.CENTER
        p.textSize = 22f
        p.color = muted
        for (i in 0 until 7) {
            c.drawText(WEEK_LETTERS[i], padX + i * colW + colW / 2f, 94f, p)
        }

        val first = Calendar.getInstance().apply { set(year, month, 1) }
        val blanks = (first.get(Calendar.DAY_OF_WEEK) + 5) % 7
        val daysInMonth = first.getActualMaximum(Calendar.DAY_OF_MONTH)
        val rows = (blanks + daysInMonth + 6) / 7
        val gridTop = 108f
        val rowH = (h - gridTop - 22f) / rows

        for (day in 1..daysInMonth) {
            val idx = blanks + day - 1
            val r = idx / 7
            val col = idx % 7
            val left = padX + col * colW
            val top = gridTop + r * rowH
            val rect = RectF(left + 2f, top + 2f, left + colW - 2f, top + rowH - 2f)

            val k = String.format(Locale.US, "%04d-%02d-%02d", year, month + 1, day)
            val isToday = k == todayKey
            val entry = entries?.optJSONObject(k)
            val code = entry?.optString("code", "")?.takeIf { it.isNotEmpty() }
            val hasNote = (entry?.optString("note", "") ?: "").isNotEmpty()
            val shObj = if (code != null) shifts?.optJSONObject(code) else null
            val shColor = shObj?.optLong("color", 0xFFE5A93BL)?.toInt()

            p.style = Paint.Style.FILL
            p.color = if (shColor != null) Color.argb(if (isDark) 78 else 65, Color.red(shColor), Color.green(shColor), Color.blue(shColor)) else surface
            c.drawRect(rect, p)

            p.style = Paint.Style.STROKE
            p.strokeWidth = if (isToday) 4f else 1.2f
            p.color = if (isToday) (if (isDark) amber else ink) else line
            c.drawRect(rect, p)

            p.style = Paint.Style.FILL
            p.textAlign = Paint.Align.LEFT
            p.color = if (isToday) (if (isDark) amber else ink) else ink
            p.textSize = 20f
            p.typeface = Typeface.create(Typeface.SANS_SERIF, if (isToday) Typeface.BOLD else Typeface.NORMAL)
            c.drawText("$day", rect.left + 7f, rect.top + 24f, p)

            if (hasNote) {
                p.color = ink
                c.drawCircle(rect.right - 10f, rect.top + 14f, 4.5f, p)
            }

            if (code != null) {
                p.textAlign = Paint.Align.CENTER
                p.color = if (isDark && shColor != null) shColor else ink
                p.textSize = if (partnerMode) 28f else 34f
                p.typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
                c.drawText(code, rect.centerX(), rect.centerY() + (if (partnerMode) 4f else 14f), p)
            }

            if (partnerMode) {
                val pObj = partner?.optJSONObject(k)
                val pCode = pObj?.optString("code", "") ?: ""
                val pCol = if (pCode.isNotEmpty()) pObj!!.optLong("color", 0xFF7A7A7AL).toInt() else line
                val bar = RectF(rect.left + 2f, rect.bottom - 20f, rect.right - 2f, rect.bottom - 2f)
                p.color = pCol
                c.drawRect(bar, p)
                p.textAlign = Paint.Align.CENTER
                p.color = if (pCode.isNotEmpty()) contrast(pCol) else muted
                p.textSize = 13f
                c.drawText(if (pCode.isNotEmpty()) pCode else "·", bar.centerX(), bar.bottom - 4f, p)
            }
        }
        return bmp
    }

    fun updateWidget(context: Context, manager: AppWidgetManager, widgetId: Int, isMonth: Boolean) {
        val views = RemoteViews(context.packageName, R.layout.widget_shifto)
        val bmp = if (isMonth) renderMonthBitmap(context) else renderWeekBitmap(context)
        views.setImageViewBitmap(R.id.widget_image, bmp)
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(context, if (isMonth) 2 else 1, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        views.setOnClickPendingIntent(R.id.widget_root, pi)
        manager.updateAppWidget(widgetId, views)
    }

    fun updateAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val weekIds = mgr.getAppWidgetIds(ComponentName(context, ShiftoWeekWidgetProvider::class.java))
        for (id in weekIds) updateWidget(context, mgr, id, false)
        val monthIds = mgr.getAppWidgetIds(ComponentName(context, ShiftoMonthWidgetProvider::class.java))
        for (id in monthIds) updateWidget(context, mgr, id, true)
    }
}
