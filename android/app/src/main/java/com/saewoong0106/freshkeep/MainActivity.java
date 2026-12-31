package com.saewoong0106.freshkeep;

import android.Manifest;
import android.app.NotificationManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import org.json.JSONArray;
import java.util.List;

public class MainActivity extends FlutterActivity {
    private MethodChannel.Result pending;

    private String permission() {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            return getPreferences(MODE_PRIVATE).getBoolean("asked", false) ? "거부됨" : "미결정";
        }
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return "거부됨";
        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(StockAlarm.CHANNEL) != null &&
            manager.getNotificationChannel(StockAlarm.CHANNEL).getImportance() == NotificationManager.IMPORTANCE_NONE) {
            return "거부됨";
        }
        return "허용됨";
    }

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "freshkeep/reminders")
            .setMethodCallHandler((call, result) -> {
                try {
                    switch (call.method) {
                        case "permission": result.success(permission()); return;
                        case "request":
                            if (Build.VERSION.SDK_INT >= 33 && permission().equals("미결정")) {
                                pending = result;
                                getPreferences(MODE_PRIVATE).edit().putBoolean("asked", true).apply();
                                requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 441);
                                return;
                            }
                            result.success(permission()); return;
                        case "settings":
                            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:" + getPackageName())));
                            break;
                        case "test":
                            StockAlarm.show(this, 1, "FreshKeep", "테스트 알림이 도착했어요.");
                            break;
                        case "schedule":
                            StockAlarm.replace(this, new JSONArray((List<?>) call.arguments));
                            break;
                        default: result.notImplemented(); return;
                    }
                    result.success(null);
                } catch (Exception e) {
                    result.error("NOTIFICATION_ERROR", e.getClass().getSimpleName(), null);
                }
            });
    }

    @Override public void onRequestPermissionsResult(int code, String[] names, int[] grants) {
        super.onRequestPermissionsResult(code, names, grants);
        if (code == 441 && pending != null) {
            pending.success(permission());
            pending = null;
        }
    }
}
