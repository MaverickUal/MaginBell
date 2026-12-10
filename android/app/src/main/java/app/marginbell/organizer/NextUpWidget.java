package app.marginbell.organizer;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.widget.RemoteViews;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import java.util.Calendar;
import java.util.Date;

/** Native launcher UI can roll ahead even after the Flutter process exits. */
public final class NextUpWidget extends AppWidgetProvider {
    private static final String PREFS = "marginbell_widget";
    private static final String KEY = "agenda";

    private static final String COMPLETE = "app.marginbell.organizer.COMPLETE_TASK";
    static java.util.Set<String> pending(Context context, String owner) {
        return new java.util.HashSet<>(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getStringSet("done:" + owner, java.util.Collections.emptySet()));
    }
    static void ack(Context context, String owner, String id) {
        java.util.Set<String> ids = pending(context, owner);
        if (ids.remove(id)) context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putStringSet("done:" + owner, ids).apply();
    }

    static boolean pin(Context context) {
        if (Build.VERSION.SDK_INT < 26) return false;
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        return manager.isRequestPinAppWidgetSupported() && manager.requestPinAppWidget(
                new ComponentName(context, NextUpWidget.class), null, null);
    }

    static void save(Context context, String json) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply();
        refresh(context);
    }

    private static void refresh(Context context) {
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        int[] ids = manager.getAppWidgetIds(new ComponentName(context, NextUpWidget.class));
        if (ids.length > 0) render(context, manager, ids);
    }

    @Override public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        render(context, manager, ids);
    }

    @Override public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        if (COMPLETE.equals(intent.getAction())) {
            String id = intent.getStringExtra("id"), owner = intent.getStringExtra("owner");
            if (id == null || owner == null) return;
            android.content.SharedPreferences prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            try {
                JSONObject agenda = new JSONObject(prefs.getString(KEY, "{}"));
                if (!agenda.optBoolean("active") || !owner.equals(agenda.optString("owner"))) return;
                JSONArray tasks = agenda.optJSONArray("tasks");
                for (int i = 0; tasks != null && i < tasks.length(); i++) {
                    if (!id.equals(tasks.getJSONObject(i).optString("id"))) continue;
                    java.util.Set<String> ids = pending(context, owner);
                    ids.add(id);
                    prefs.edit().putStringSet("done:" + owner, ids).apply();
                    refresh(context);
                    break;
                }
            } catch (JSONException ignored) { /* A new Flutter snapshot will repair the widget. */ }
            return;
        }
        if (Intent.ACTION_TIME_CHANGED.equals(intent.getAction()) ||
                Intent.ACTION_TIMEZONE_CHANGED.equals(intent.getAction()) ||
                Intent.ACTION_DATE_CHANGED.equals(intent.getAction())) refresh(context);
    }

    private static void render(Context context, AppWidgetManager manager, int[] ids) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.marginbell_next_up);
        String className = "Open Marginbell to load your planner";
        String deadline = "No upcoming deadline";
        String classTime = "", dueTime = "", taskId = "", owner = "";
        String json = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, "{}");
        try {
            JSONObject agenda = new JSONObject(json);
            if (agenda.optBoolean("active")) {
                className = "No classes scheduled";
                long now = System.currentTimeMillis();
                long nextClass = Long.MAX_VALUE;
                JSONArray classes = agenda.optJSONArray("classes");
                for (int i = 0; classes != null && i < classes.length(); i++) {
                    JSONObject item = classes.getJSONObject(i);
                    long starts = nextMeeting(now, item.getInt("start"), item.getJSONArray("days"));
                    if (starts < nextClass) {
                        nextClass = starts;
                        className = item.optString("name", "Class");
                        String room = item.optString("room").trim();
                        classTime = when(context, starts) + (room.isEmpty() ? "" : " · " + room);
                    }
                }
                owner = agenda.optString("owner", "");
                java.util.Set<String> hidden = pending(context, owner);
                long nextDue = Long.MAX_VALUE;
                JSONArray tasks = agenda.optJSONArray("tasks");
                for (int i = 0; tasks != null && i < tasks.length(); i++) {
                    JSONObject item = tasks.getJSONObject(i);
                    String id = item.optString("id", "");
                    if (hidden.contains(id)) continue;
                    long due = item.getLong("due");
                    if (due >= now && due < nextDue) {
                        nextDue = due;
                        taskId = id;
                        deadline = item.optString("name", "Task");
                        dueTime = when(context, due);
                    }
                }
            }
        } catch (JSONException ignored) {
            className = "Open Marginbell to refresh";
            classTime = ""; deadline = "—"; dueTime = "";
        }
        views.setTextViewText(R.id.mb_class, className);
        views.setTextViewText(R.id.mb_class_time, classTime);
        views.setTextViewText(R.id.mb_due, deadline);
        views.setTextViewText(R.id.mb_due_time, dueTime);
        boolean actionable = !owner.isEmpty() && !taskId.isEmpty();
        views.setViewVisibility(R.id.mb_done, actionable ? android.view.View.VISIBLE : android.view.View.GONE);
        if (actionable) {
            Intent complete = new Intent(context, NextUpWidget.class).setAction(COMPLETE)
                .setData(new android.net.Uri.Builder().scheme("marginbell").authority("complete")
                    .appendPath(owner).appendPath(taskId).build())
                .putExtra("id", taskId).putExtra("owner", owner);
            views.setContentDescription(R.id.mb_done, "Mark " + deadline + " complete");
            views.setOnClickPendingIntent(R.id.mb_done, PendingIntent.getBroadcast(context, 0, complete,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        }
        Intent open = new Intent(context, MainActivity.class)
                .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
        views.setOnClickPendingIntent(R.id.mb_root, PendingIntent.getActivity(context, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        manager.updateAppWidget(ids, views);
    }

    private static long nextMeeting(long now, int minute, JSONArray days) {
        Calendar candidate = Calendar.getInstance();
        candidate.setTimeInMillis(now);
        candidate.set(Calendar.HOUR_OF_DAY, minute / 60);
        candidate.set(Calendar.MINUTE, minute % 60);
        candidate.set(Calendar.SECOND, 0);
        candidate.set(Calendar.MILLISECOND, 0);
        for (int offset = 0; offset <= 7; offset++, candidate.add(Calendar.DATE, 1)) {
            int weekday = (candidate.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1;
            if (candidate.getTimeInMillis() < now) continue;
            for (int j = 0; j < days.length(); j++) {
                if (days.optInt(j) == weekday) return candidate.getTimeInMillis();
            }
        }
        return Long.MAX_VALUE;
    }

    private static String when(Context context, long instant) {
        Date date = new Date(instant);
        return android.text.format.DateFormat.getMediumDateFormat(context).format(date) + " · " +
                android.text.format.DateFormat.getTimeFormat(context).format(date);
    }
}
