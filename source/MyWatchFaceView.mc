using Toybox;
using Toybox.Graphics;
using Toybox.WatchUi;
using Toybox.System;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.ActivityMonitor;
using Toybox.Activity;
using Toybox.SensorHistory;
using Toybox.UserProfile;

class MyWatchFaceView extends WatchUi.WatchFace {

    // Oranye logo Gatra; layar MIP hanya punya sedikit warna, jadi pakai yang terdekat
    private const ORANGE_RICH = 0xFF5000;
    private const ORANGE_MIP = 0xFF5500;
    private const SECOND_TICKS = 30;
    private const BATTERY_DASHES = 12;
    private const ROW_DASHES = 8;
    // Rentang bar VO2 max: 20 = kosong, 70 = penuh
    private const VO2_MIN = 20.0;
    private const VO2_MAX = 70.0;
    // Lingkaran detik (pecahan ukuran layar)
    private const SECOND_X = 0.385;
    private const SECOND_Y = 0.745;
    private const SECOND_R = 0.085;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;

    // Kode ikon di icons.fnt
    private const ICON_MOUNTAIN = "M";
    private const ICON_BOLT = "L";
    // Kode ikon di rowicons.fnt
    private const ICON_HEART = "H";
    private const ICON_BODY = "B";
    private const ICON_VO2 = "V";
    private const ICON_STEPS = "S";

    private var _timeFont;
    private var _dataFont;
    private var _gaugeFont;
    private var _iconFont;
    private var _rowIconFont;
    private var _logo;
    private var _emblem = null;
    private var _background = null;
    private var _orange = ORANGE_MIP;
    private var _iconColor = Graphics.COLOR_LT_GRAY;
    private var _hasGray = true;
    private var _burnIn = false;
    private var _sleeping = false;
    private var _partialAllowed = false;

    // Desain dibuat pada kanvas bulat 0..1, lalu dipetakan ke layar oleh px() dan py()
    private var _u = 0.0;               // ukuran acuan untuk huruf, jari-jari, tebal garis
    private var _xScale = 0.0;
    private var _xOffset = 0.0;
    private var _yScale = 0.0;
    private var _yOffset = 0.0;
    private var _isRound = true;
    private var _topX = 0.0;            // titik tengah indikator baterai
    private var _batteryDashes = BATTERY_DASHES;
    private var _subscreen = null;      // jendela kecil di seri Instinct

    function initialize() {
        WatchFace.initialize();
        var settings = System.getDeviceSettings();
        if (settings has :requiresBurnInProtection && settings.requiresBurnInProtection) {
            _burnIn = true;
        }
    }

    function onLayout(dc as Graphics.Dc) as Void {
        setupGeometry(dc.getWidth(), dc.getHeight());
        setupPalette(WatchUi.loadResource(Rez.Strings.Palette));

        _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFont);
        _dataFont = WatchUi.loadResource(Rez.Fonts.DataFont);
        _gaugeFont = WatchUi.loadResource(Rez.Fonts.GaugeFont);
        _iconFont = WatchUi.loadResource(Rez.Fonts.IconsFont);
        _rowIconFont = WatchUi.loadResource(Rez.Fonts.RowIconsFont);

        if (WatchUi has :getSubscreen) {
            _subscreen = WatchUi.getSubscreen();
        }
        // Emblem dan Background hanya ada di sebagian ukuran layar; selain itu nilainya null
        if (_subscreen != null && Rez.Drawables has :Emblem && Rez.Drawables.Emblem != null) {
            _emblem = WatchUi.loadResource(Rez.Drawables.Emblem);
        } else {
            _logo = WatchUi.loadResource(Rez.Drawables.Logo);
        }
        if (Rez.Drawables has :Background && Rez.Drawables.Background != null) {
            _background = WatchUi.loadResource(Rez.Drawables.Background);
        }
    }

    // Rumus _u harus sama dengan unit() di tools/generate_assets.py
    private function setupGeometry(w, h) {
        var shape = System.getDeviceSettings().screenShape;
        _isRound = (shape == System.SCREEN_SHAPE_ROUND);
        _topX = w * 0.5;
        _xScale = w.toFloat();
        _yScale = h.toFloat();
        if (shape == System.SCREEN_SHAPE_RECTANGLE) {
            _xScale = w / 0.76;
            _xOffset = -0.165 * _xScale;
        }
        if (shape == System.SCREEN_SHAPE_RECTANGLE || shape == System.SCREEN_SHAPE_SEMI_ROUND) {
            _yScale = h / 0.90;
            _yOffset = -0.04 * _yScale;
        } else if (!_isRound) {
            // Instinct: geser ke kiri agar tidak tertutup jendela kecil
            _topX = w * 0.40;
            _batteryDashes = 8;
        }
        _u = _xScale < _yScale ? _xScale : _yScale;
    }

    private function setupPalette(palette) {
        // Detik per detik saat tidur hanya didukung layar MIP dengan API 2.3 ke atas
        _partialAllowed = (WatchUi.WatchFace has :onPartialUpdate) && !palette.equals("rich");
        if (palette.equals("rich")) {
            _orange = ORANGE_RICH;
        } else if (palette.equals("eight")) {
            _orange = Graphics.COLOR_RED;
        } else if (palette.equals("mono")) {
            _orange = Graphics.COLOR_WHITE;
        }
        if (palette.equals("eight") || palette.equals("mono")) {
            _hasGray = false;
            _iconColor = Graphics.COLOR_WHITE;
        }
    }

    private function px(x) {
        return x * _xScale + _xOffset;
    }

    private function py(y) {
        return y * _yScale + _yOffset;
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        if (_sleeping && _burnIn) {
            drawAlwaysOn(dc);
            return;
        }

        if (_background != null) {
            dc.drawBitmap(0, 0, _background);
        }

        drawBattery(dc);
        drawTime(dc, px(0.325), py(0.285), py(0.525), Graphics.COLOR_WHITE, _orange);
        drawAmPm(dc);
        // Saat tidur tanpa update per detik, detik disembunyikan agar tidak terlihat macet
        if (!_sleeping || _partialAllowed) {
            drawSeconds(dc);
        }
        drawLogo(dc);
        drawDate(dc);
        drawRows(dc);
        drawIconText(dc, dc.getWidth() * 0.50, py(0.905), ICON_MOUNTAIN, getAltitude());
    }

    // Layar MIP saat tidur: dipanggil tiap detik, hanya area detik yang digambar ulang
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        if (!_partialAllowed) {
            return;
        }
        var r = _u * SECOND_R + 2;
        dc.setClip(px(SECOND_X) - r, py(SECOND_Y) - r, r * 2, r * 2);
        var sec = System.getClockTime().sec;
        drawSecondTick(dc, sec / 2, true);
        drawSecondDisc(dc, sec);
        dc.clearClip();
    }

    // Dipanggil delegate bila update per detik melebihi batas daya jam
    function disablePartialUpdate() as Void {
        _partialAllowed = false;
        WatchUi.requestUpdate();
    }

    // Always-on AMOLED: hanya jam redup, digeser tiap menit agar layar tidak burn-in
    private function drawAlwaysOn(dc) {
        var shift = (System.getClockTime().min % 5 - 2) * _u * 0.012;
        drawTime(dc, dc.getWidth() * 0.5 + shift, py(0.38) + shift, py(0.62) + shift, 0x555555, 0x802800);
    }

    // Logo di kanan atas; di Instinct lambangnya masuk ke jendela kecil
    private function drawLogo(dc) {
        if (_emblem != null) {
            dc.drawBitmap(_subscreen.x + (_subscreen.width - _emblem.getWidth()) / 2,
                _subscreen.y + (_subscreen.height - _emblem.getHeight()) / 2, _emblem);
        } else {
            dc.drawBitmap(px(0.70) - _logo.getWidth() / 2, py(0.27) - _logo.getHeight() / 2, _logo);
        }
    }

    // JAM di atas, MENIT di bawah. Format 12/24 jam mengikuti setelan jam tangan.
    private function drawTime(dc, x, hourY, minY, hourColor, minColor) {
        var clock = System.getClockTime();
        var hour = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        dc.setColor(hourColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, hourY, _timeFont, hour.format("%02d"), CENTER);
        dc.setColor(minColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, minY, _timeFont, clock.min.format("%02d"), CENTER);
    }

    // Ikon + teks, dipusatkan bersama di x
    private function drawIconText(dc, x, y, icon, text) {
        var gap = _u * 0.012 + 1;
        var iconW = dc.getTextWidthInPixels(icon, _iconFont);
        var left = x - (iconW + gap + dc.getTextWidthInPixels(text, _gaugeFont)) / 2;
        dc.setColor(_iconColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, y, _iconFont, icon, LEFT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + iconW + gap, y, _gaugeFont, text, LEFT);
    }

    // Baterai: garis putus-putus di tepi atas (melengkung di layar bulat), terisi dari kiri
    private function drawBattery(dc) {
        var battery = System.getSystemStats().battery;
        var lit = litCount(battery / 100.0, _batteryDashes);
        var thick = atLeast(_u * 0.014, 3);
        var pitch = atLeast(_u * 0.0325, 5);
        var left = _topX - _batteryDashes * pitch / 2;
        dc.setPenWidth(thick);
        for (var i = 0; i < _batteryDashes; i++) {
            var on = i < lit;
            if (on || _hasGray) {
                setDashColor(dc, on);
                if (_isRound) {
                    var start = 114 - i * 4;
                    dc.drawArc(dc.getWidth() / 2, dc.getHeight() / 2, _u * 0.465,
                        Graphics.ARC_CLOCKWISE, start, start - 3);
                } else {
                    dc.fillRectangle(left + i * pitch, py(0.055) - thick / 2, pitch * 3 / 4, thick);
                }
            }
        }
        dc.setPenWidth(1);
        drawIconText(dc, _topX, py(0.110), ICON_BOLT, battery.format("%d"));
    }

    // AM di atas, PM di bawah; yang aktif berwarna. Tanpa abu-abu, hanya yang aktif tampil.
    private function drawAmPm(dc) {
        var isPm = System.getClockTime().hour >= 12;
        if (!isPm || _hasGray) {
            setDashColor(dc, !isPm);
            dc.drawText(px(0.235), py(0.709), _dataFont, "AM", CENTER);
        }
        if (isPm || _hasGray) {
            setDashColor(dc, isPm);
            dc.drawText(px(0.235), py(0.781), _dataFont, "PM", CENTER);
        }
    }

    private function drawSeconds(dc) {
        var sec = System.getClockTime().sec;
        for (var i = 0; i < SECOND_TICKS; i++) {
            var on = i <= sec / 2;
            if (on || _hasGray) {
                drawSecondTick(dc, i, on);
            }
        }
        drawSecondDisc(dc, sec);
    }

    private function drawSecondTick(dc, i, on) {
        var a = 2 * Math.PI * i / SECOND_TICKS;
        var sin = Math.sin(a);
        var cos = Math.cos(a);
        var cx = px(SECOND_X);
        var cy = py(SECOND_Y);
        var r = _u * SECOND_R;
        var inner = r * 0.86;
        setDashColor(dc, on);
        dc.setPenWidth(_u >= 340 ? 3 : (_u >= 230 ? 2 : 1));
        dc.drawLine(cx + inner * sin, cy - inner * cos, cx + r * sin, cy - r * cos);
        dc.setPenWidth(1);
    }

    private function drawSecondDisc(dc, sec) {
        dc.setColor(_orange, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(SECOND_X), py(SECOND_Y), _u * SECOND_R * 0.74);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(SECOND_X), py(SECOND_Y), _dataFont, sec.format("%02d"), CENTER);
    }

    // Di bawah tanggal: detak jantung, body battery, VO2 max, langkah
    private function drawRows(dc) {
        var hr = getHeartRate();
        drawRow(dc, py(0.565), ICON_HEART, hr, hr != null ? hr.toFloat() / getMaxHeartRate() : 0.0);

        var body = getBodyBattery();
        drawRow(dc, py(0.640), ICON_BODY, body, body != null ? body / 100.0 : 0.0);

        var vo2 = getVo2Max();
        drawRow(dc, py(0.715), ICON_VO2, vo2,
            vo2 != null ? (vo2 - VO2_MIN) / (VO2_MAX - VO2_MIN) : 0.0);

        var info = ActivityMonitor.getInfo();
        var steps = info.steps;
        var goal = info.stepGoal;
        drawRow(dc, py(0.790), ICON_STEPS, steps,
            (steps != null && goal != null && goal > 0) ? steps.toFloat() / goal : 0.0);
    }

    // Ikon | bar putus-putus | angka
    private function drawRow(dc, y, icon, value, ratio) {
        dc.setColor(_iconColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(0.537), y, _rowIconFont, icon, CENTER);

        // Bilangan bulat supaya lebar dan jarak garis sama rata
        var pitch = atLeast(_xScale * 0.0165, 3);
        var dashW = (pitch * 0.6 + 0.5).toNumber();
        var dashH = atLeast(_u * 0.030, 5);
        var left = px(0.582).toNumber();
        // Layar kecil: kurangi satu garis agar tidak menempel ke angka
        var count = (pitch * ROW_DASHES > _xScale * 0.130) ? ROW_DASHES - 1 : ROW_DASHES;
        var lit = litCount(ratio, count);
        for (var i = 0; i < count; i++) {
            // Tanpa abu-abu, garis yang kosong digambar pendek
            var on = i < lit;
            var height = (on || _hasGray) ? dashH : 1;
            setDashColor(dc, on);
            dc.fillRectangle(left + i * pitch, y.toNumber() - height / 2, dashW, height);
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(0.718), y, _gaugeFont, toText(value), LEFT);
    }

    private function atLeast(value, minimum) {
        value = value.toNumber();
        return value > minimum ? value : minimum;
    }

    private function setDashColor(dc, on) {
        dc.setColor(on ? _orange : (_hasGray ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_WHITE), Graphics.COLOR_TRANSPARENT);
    }

    // Jumlah garis menyala; nilai di luar 0..1 otomatis terpotong oleh loop
    private function litCount(ratio, count) {
        return (ratio * count + 0.5).toNumber();
    }

    // Kotak oranye: HARI | TANGGAL
    private function drawDate(dc) {
        var days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var height = _yScale * 0.09;
        var top = py(0.405);
        var left = px(0.565);
        var dayW = _xScale * 0.175;
        var gap = atLeast(_xScale * 0.008, 2);
        var numW = _xScale * 0.115;

        dc.setColor(_orange, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(left, top, dayW, height);
        dc.fillRectangle(left + dayW + gap, top, numW, height);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + dayW / 2, top + height / 2, _dataFont, days[now.day_of_week - 1], CENTER);
        dc.drawText(left + dayW + gap + numW / 2, top + height / 2, _dataFont, now.day.toString(), CENTER);
    }

    private function toText(value) {
        return value != null ? value.toNumber().toString() : "--";
    }

    private function getHeartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (!(ActivityMonitor has :getHeartRateHistory)) {
            return null;
        }
        var last = latestSample(ActivityMonitor.getHeartRateHistory(1, true));
        if (last != null && last.heartRate != null
                && last.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return last.heartRate;
        }
        return null;
    }

    // Batas atas zona 5 milik pengguna
    private function getMaxHeartRate() {
        if (!(UserProfile has :getHeartRateZones)) {
            return 190;
        }
        var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        if (zones != null && zones.size() > 0 && zones[zones.size() - 1] > 0) {
            return zones[zones.size() - 1];
        }
        return 190;
    }

    private function getVo2Max() {
        var profile = UserProfile.getProfile();
        if (profile has :vo2maxRunning && profile.vo2maxRunning != null) {
            return profile.vo2maxRunning;
        }
        if (profile has :vo2maxCycling && profile.vo2maxCycling != null) {
            return profile.vo2maxCycling;
        }
        return null;
    }

    private function getBodyBattery() {
        if (Toybox has :SensorHistory && SensorHistory has :getBodyBatteryHistory) {
            return latest(SensorHistory.getBodyBatteryHistory({:period => 1}));
        }
        return null;
    }

    private function getAltitude() {
        var info = Activity.getActivityInfo();
        var meters = (info != null) ? info.altitude : null;
        if (meters == null && Toybox has :SensorHistory && SensorHistory has :getElevationHistory) {
            meters = latest(SensorHistory.getElevationHistory({:period => 1}));
        }
        if (meters == null) {
            return "--";
        }
        if (System.getDeviceSettings().elevationUnits == System.UNIT_STATUTE) {
            return (meters * 3.28084).format("%d") + "FT";
        }
        return meters.format("%d") + "m";
    }

    private function latest(iterator) {
        var sample = latestSample(iterator);
        return sample != null ? sample.data : null;
    }

    private function latestSample(iterator) {
        return iterator != null ? iterator.next() : null;
    }
}

class MyWatchFaceDelegate extends WatchUi.WatchFaceDelegate {

    private var _view;

    function initialize(view) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(info) {
        _view.disablePartialUpdate();
    }
}
