package com.saewoong0106.freshkeep;

import android.app.*;
import android.content.*;
import android.os.Build;
import org.json.*;

public class StockAlarm extends BroadcastReceiver {
    static final String CHANNEL = "stock";
    private static final int FLAGS = PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE;

    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("reminders", Context.MODE_PRIVATE);
    }

    private static PendingIntent alarm(Context c, int id) {
        return PendingIntent.getBroadcast(c, id,
            new Intent(c, StockAlarm.class).putExtra("id", id), FLAGS);
    }

    static void replace(Context c, JSONArray next) throws JSONException {
        AlarmManager manager = c.getSystemService(AlarmManager.class);
        JSONArray old = new JSONArray(prefs(c).getString("jobs", "[]"));
        for (int i = 0; i < old.length(); i++) {
            int id = old.getJSONObject(i).getInt("id");
            boolean keep = false;
            for (int j = 0; j < next.length(); j++) {
                if (next.getJSONObject(j).getInt("id") == id) { keep = true; break; }
            }
            if (!keep) manager.cancel(alarm(c, id));
        }
        prefs(c).edit().putString("jobs", next.toString()).apply();
        for (int i = 0; i < next.length(); i++) {
            JSONObject job = next.getJSONObject(i);
            long at = job.getLong("at");
            if (at > System.currentTimeMillis()) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(c, job.getInt("id")));
            }
        }
    }

    @Override public void onReceive(Context c, Intent intent) {
        try {
            JSONArray jobs = new JSONArray(prefs(c).getString("jobs", "[]"));
            if (Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction()) ||
                Intent.ACTION_MY_PACKAGE_REPLACED.equals(intent.getAction())) {
                replace(c, jobs);
                return;
            }
            int id = intent.getIntExtra("id", -1);
            for (int i = 0; i < jobs.length(); i++) {
                JSONObject job = jobs.getJSONObject(i);
                if (job.getInt("id") == id && job.getLong("at") <= System.currentTimeMillis()) {
                    show(c, id, job.getString("title"), job.getString("body"));
                    break;
                }
            }
        } catch (JSONException | SecurityException ignored) {
            // Rebuilt from SQLite at the next app launch or resume.
        }
    }

    static void show(Context c, int id, String title, String text) {
        NotificationManager manager = c.getSystemService(NotificationManager.class);
        Notification.Builder builder;
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(new NotificationChannel(CHANNEL, "기한 알림",
                NotificationManager.IMPORTANCE_DEFAULT));
            builder = new Notification.Builder(c, CHANNEL);
        } else {
            builder = new Notification.Builder(c);
        }
        Intent open = new Intent(c, MainActivity.class)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        builder.setSmallIcon(R.drawable.ic_reminder).setContentTitle(title).setContentText(text)
            .setStyle(new Notification.BigTextStyle().bigText(text))
            .setContentIntent(PendingIntent.getActivity(c, id, open, FLAGS)).setAutoCancel(true);
        manager.notify(id, builder.build());
    }
}
