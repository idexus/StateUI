// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.app.DatePickerDialog;
import android.app.Dialog;
import android.app.TimePickerDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.os.Bundle;
import android.view.View;
import android.widget.DatePicker;
import android.widget.TextView;
import android.widget.TimePicker;
import java.text.DateFormat;
import java.util.Calendar;
import java.util.Locale;
import java.util.TimeZone;

/**
 * A DatePicker or a TimePicker: a field showing the day or the time in the user's locale, which opens the
 * platform's own calendar or clock. The user's choice and every opening and closing of the dialog reach Swift by
 * the field's number; Swift tells whose they were.
 */
final class StateUIDateField extends TextView
        implements View.OnClickListener, DatePickerDialog.OnDateSetListener, TimePickerDialog.OnTimeSetListener,
        DialogInterface.OnDismissListener {
    private static final TimeZone UTC = TimeZone.getTimeZone("UTC");

    private final long view;
    private final boolean time;

    private int year = 2000, month = 1, day = 1, hour, minute, second;
    private int[] earliest = new int[0];
    private int[] latest = new int[0];
    private String format = "";
    private Dialog dialog;

    StateUIDateField(Context context, long view, boolean time) {
        super(context, null, android.R.attr.spinnerStyle);
        this.view = view;
        this.time = time;
        setOnClickListener(this);
        show();
    }

    /** The day, its month counted from one: an open calendar goes to one that came meanwhile. */
    void setDate(int year, int month, int day) {
        boolean another = this.year != year || this.month != month || this.day != day;
        this.year = year;
        this.month = month;
        this.day = day;
        show();
        if (another && dialog instanceof DatePickerDialog) ((DatePickerDialog) dialog).updateDate(year, month - 1, day);
    }

    /** The time of day, its second shown where the format writes one: an open clock goes to one that came meanwhile. */
    void setTime(int hour, int minute, int second) {
        boolean another = this.hour != hour || this.minute != minute;
        this.hour = hour;
        this.minute = minute;
        this.second = second;
        show();
        if (another && dialog instanceof TimePickerDialog) ((TimePickerDialog) dialog).updateTime(hour, minute);
    }

    /** What the open calendar or clock stands at - a year, a month from one and a day, or an hour and a minute - for a test. */
    int[] offered() {
        if (dialog == null) return new int[0];
        Bundle kept = dialog.onSaveInstanceState();
        return time ? new int[] {kept.getInt("hour"), kept.getInt("minute")}
                : new int[] {kept.getInt("year"), kept.getInt("month") + 1, kept.getInt("day")};
    }

    /** The earliest and latest days the calendar offers, each a year, month and day - or none. */
    void setRange(int[] from, int[] to) {
        earliest = from;
        latest = to;
    }

    /** "D", "M" or "d" for the long, medium or short day, "T" or "t" for the medium or short time; empty for the platform's. */
    void setFormat(String pattern) {
        format = pattern;
        show();
    }

    /** Opens the calendar or the clock, or closes it. */
    void setOpen(boolean open) {
        if (open && dialog == null) {
            showDialog();
        } else if (!open && dialog != null) {
            dialog.dismiss();
        }
    }

    @Override
    public void onClick(View clicked) {
        if (dialog == null) showDialog();
    }

    @Override
    public void onDateSet(DatePicker picker, int chosenYear, int chosenMonth, int chosenDay) {
        setDate(chosenYear, chosenMonth + 1, chosenDay);
        StateUIHost.fieldChose(view, year, month, day);
    }

    @Override
    public void onTimeSet(TimePicker picker, int chosenHour, int chosenMinute) {
        setTime(chosenHour, chosenMinute, 0);
        StateUIHost.fieldChose(view, hour, minute, 0);
    }

    @Override
    public void onDismiss(DialogInterface dismissed) {
        dialog = null;
        StateUIHost.closed(view);
    }

    private void showDialog() {
        if (time) {
            dialog = new TimePickerDialog(getContext(), this, hour, minute,
                    android.text.format.DateFormat.is24HourFormat(getContext()));
        } else {
            DatePickerDialog calendar = new DatePickerDialog(getContext(), this, year, month - 1, day);
            if (earliest.length == 3) calendar.getDatePicker().setMinDate(millis(earliest, false));
            if (latest.length == 3) calendar.getDatePicker().setMaxDate(millis(latest, true));
            dialog = calendar;
        }
        dialog.setOnDismissListener(this);
        dialog.show();
        StateUIHost.opened(view);
    }

    /** The first or the last moment of a day in the device's zone. */
    private static long millis(int[] day, boolean end) {
        Calendar calendar = Calendar.getInstance();
        calendar.clear();
        calendar.set(day[0], day[1] - 1, day[2], end ? 23 : 0, end ? 59 : 0, end ? 59 : 0);
        return calendar.getTimeInMillis();
    }

    /** Writes the day and the time, which belong to no zone, as UTC shows them. */
    private void show() {
        Calendar calendar = Calendar.getInstance(UTC);
        calendar.clear();
        calendar.set(year, month - 1, day, hour, minute, second);
        DateFormat formatter = formatter();
        formatter.setTimeZone(UTC);
        setText(formatter.format(calendar.getTime()));
    }

    private DateFormat formatter() {
        Locale locale = Locale.getDefault();
        switch (format) {
            case "D": return DateFormat.getDateInstance(DateFormat.LONG, locale);
            case "M": return DateFormat.getDateInstance(DateFormat.MEDIUM, locale);
            case "d": return DateFormat.getDateInstance(DateFormat.SHORT, locale);
            case "T": return DateFormat.getTimeInstance(DateFormat.MEDIUM, locale);
            case "t": return android.text.format.DateFormat.getTimeFormat(getContext());
            default:
                return time ? android.text.format.DateFormat.getTimeFormat(getContext())
                        : DateFormat.getDateInstance(DateFormat.MEDIUM, locale);
        }
    }
}
