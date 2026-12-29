package pe.jni.dreamrs.concilio_jni_dreamrs

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar
import java.util.TimeZone

class BirthdayReceiver : BroadcastReceiver() {
    companion object {
        private const val ID = "birthdays"
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        fun prefs(c: Context) = c.getSharedPreferences(ID, Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        fun channel(c: Context) {
            if (Build.VERSION.SDK_INT >= 26) manager(c).createNotificationChannel(
                NotificationChannel(ID, "Cumpleaños", NotificationManager.IMPORTANCE_DEFAULT))
        }
        fun allowed(c: Context) = manager(c).areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 || manager(c).getNotificationChannel(ID)?.importance != NotificationManager.IMPORTANCE_NONE)

        private fun alarm(c: Context) = PendingIntent.getBroadcast(c, 731, Intent(c, BirthdayReceiver::class.java), FLAGS)
        fun clear(c: Context) {
            prefs(c).edit().clear().apply()
            c.getSystemService(AlarmManager::class.java).cancel(alarm(c))
            manager(c).cancel(731)
        }
        private fun lima() = Calendar.getInstance(TimeZone.getTimeZone("America/Lima"))
        fun schedule(c: Context) {
            val p = prefs(c)
            if (!p.contains("owner")) return
            val now = lima()
            val today = now.get(Calendar.YEAR) * 1000 + now.get(Calendar.DAY_OF_YEAR)
            val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DATE, 1) }
            val month = tomorrow.get(Calendar.MONTH) + 1
            val day = tomorrow.get(Calendar.DAY_OF_MONTH)
            val dates = p.getStringSet("dates", emptySet())!!
            val due = "$month-$day" in dates || (month == 2 && day == 28 &&
                tomorrow.getActualMaximum(Calendar.DAY_OF_MONTH) == 28 && "2-29" in dates)
            if (now.get(Calendar.HOUR_OF_DAY) >= 9 && due && p.getInt("sent", 0) != today && allowed(c)) {
                channel(c)
                val open = PendingIntent.getActivity(c, 731, Intent(c, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), FLAGS)
                val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, ID) else Notification.Builder(c)
                val notification = builder.setSmallIcon(R.drawable.ic_birthday)
                    .setContentTitle("Mañana hay cumpleaños")
                    .setContentText("Consulta los cumpleaños en Concilio JNI Dreamrs.")
                    .setContentIntent(open).setAutoCancel(true).build()
                try {
                    manager(c).notify(731, notification)
                    p.edit().putInt("sent", today).apply()
                } catch (_: SecurityException) { clear(c); return }
            }
            val next = (now.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, 9); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
                if (!after(now)) add(Calendar.DATE, 1)
            }
            c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, next.timeInMillis, alarm(c))
        }
    }
    override fun onReceive(context: Context, intent: Intent) = schedule(context)
}
