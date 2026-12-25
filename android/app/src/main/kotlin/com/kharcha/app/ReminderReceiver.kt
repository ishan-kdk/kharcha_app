package com.kharcha.app

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            val json = context.getSharedPreferences(PREF, Context.MODE_PRIVATE).getString("schedule", "[]") ?: "[]"
            val rows = JSONArray(json)
            for (i in 0 until rows.length()) {
                val r = rows.getJSONObject(i)
                val time = r.getLong("time")
                if (time > System.currentTimeMillis()) schedule(context, r.getString("id"), time, r.getString("type"))
            }
            return
        }
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val id = intent.getStringExtra("id") ?: return
        val kind = intent.getStringExtra("type") ?: "bill"
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel("kharcha_reminders", "Financial reminders", NotificationManager.IMPORTANCE_DEFAULT))
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context,"kharcha_reminders") else Notification.Builder(context)
        val launch = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val message = when(kind) {"budget" -> "Review your budget progress."; "goal" -> "A savings goal needs your attention."; else -> "A bill is due. Open Kharcha to review it."}
        nm.notify(id.hashCode(), builder.setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("Kharcha reminder").setContentText(message)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(launch).setAutoCancel(true).build())
    }

    companion object {
        private const val PREF = "kharcha_reminders"
        private fun pending(context: Context, id: String, kind: String): PendingIntent {
            val intent = Intent(context, ReminderReceiver::class.java).apply { putExtra("id", id); putExtra("type", kind) }
            return PendingIntent.getBroadcast(context,id.hashCode(),intent,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        private fun schedule(context: Context,id: String,time: Long,kind: String) {
            val am=context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if(Build.VERSION.SDK_INT>=23)am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,pending(context,id,kind))
            else am.set(AlarmManager.RTC_WAKEUP,time,pending(context,id,kind))
        }
        fun replace(context: Context, reminders: List<Map<String,Any>>) {
            val prefs=context.getSharedPreferences(PREF,Context.MODE_PRIVATE)
            val old=JSONArray(prefs.getString("schedule","[]") ?: "[]")
            val am=context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            for(i in 0 until old.length()) {
                val r=old.getJSONObject(i)
                am.cancel(pending(context,r.getString("id"),r.getString("type")))
            }
            val next=JSONArray()
            for(r in reminders.take(48)) {
                val id=r["id"] as? String ?: continue
                val time=(r["time"] as? Number)?.toLong() ?: continue
                val type=r["type"] as? String ?: "bill"
                if(time>System.currentTimeMillis()) {
                    schedule(context,id,time,type)
                    next.put(JSONObject().put("id",id).put("time",time).put("type",type))
                }
            }
            prefs.edit().putString("schedule",next.toString()).apply()
        }
    }
}
