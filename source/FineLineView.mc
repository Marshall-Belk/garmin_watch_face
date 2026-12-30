import Toybox.Application.Properties;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.Weather;

// Draws the face. The design is a 416 px square, scaled to the largest square that fits the
// screen and centered. px() converts a length, and atX() and atY() convert a position, so
// every screen size shares the same numbers. What differs between kinds of screen lives in
// Layout, and the build picks the right one per watch.
class FineLineView extends WatchUi.WatchFace {

    // Always-on colors. Only AMOLED watches ever use them.
    private const CREAM = 0xFBF5E6;
    private const DIM = 0xB8B3A6;

    // Always-on nudges, at least one stroke width apart, so no pixel stays lit.
    private const SHIFTS = [[0, 0], [4, 0], [4, 4], [0, 4], [-4, 4],
                            [-4, 0], [-4, -4], [0, -4], [4, -4]] as Array<Array<Number>>;

    private var _timeFont as FontType;
    private var _dateFont as FontType;
    private var _valueFont as FontType;
    private var _smallFont as FontType;
    private var _numberFonts as Array<FontType>;
    private var _wordFonts as Array<FontType>;

    // The three data spots, left to right: which emblem, its picture and its value. Only the
    // chosen pictures are in memory, so more emblems to choose from cost nothing here.
    private var _kinds as Array<Number> = [Emblems.HEART, Emblems.STEPS, Emblems.BOLT] as Array<Number>;
    private var _pictureIds as Array<ResourceId?> = [null, null, null] as Array<ResourceId?>;
    private var _pictures as Array<BitmapType?> = [null, null, null] as Array<BitmapType?>;
    private var _values as Array<String> = ["", "", ""] as Array<String>;

    private var _size as Number = 416;
    private var _left as Number = 0;
    private var _top as Number = 0;
    private var _asleep as Boolean = false;

    // The screen redraws every second while you look at it, but these change slowly
    // and cost more to read, so they are refreshed once a minute.
    private var _cachedMinute as Number = -1;
    private var _temperature as String? = null;
    private var _weatherIcon as BitmapType? = null;

    function initialize() {
        WatchFace.initialize();
        _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFont) as FontType;
        _dateFont = WatchUi.loadResource(Rez.Fonts.DateFont) as FontType;
        _valueFont = WatchUi.loadResource(Rez.Fonts.ValueFont) as FontType;
        _smallFont = WatchUi.loadResource(Rez.Fonts.SmallFont) as FontType;
        var tiny = WatchUi.loadResource(Rez.Fonts.TinyFont) as FontType;
        _numberFonts = [_valueFont, _smallFont, tiny] as Array<FontType>;
        _wordFonts = [_dateFont, tiny] as Array<FontType>;
        loadSettings();
    }

    // Called at the start, and again when the wearer picks other emblems on their phone.
    function loadSettings() as Void {
        _kinds = [
            EmblemData.kindOr(Properties.getValue("LeftSpot"), Emblems.HEART),
            EmblemData.kindOr(Properties.getValue("MiddleSpot"), Emblems.STEPS),
            EmblemData.kindOr(Properties.getValue("RightSpot"), Emblems.BOLT)
        ] as Array<Number>;
        WatchValues.follow(EmblemData.complicationTypes(_kinds), method(:onValueChanged));
        _cachedMinute = -1;
    }

    // The watch has a new value for a followed emblem. Read it at the next redraw.
    function onValueChanged() as Void {
        _cachedMinute = -1;
    }

    function onLayout(dc as Dc) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        _size = width < height ? width : height;
        _left = (width - _size) / 2;
        _top = (height - _size) / 2;
    }

    // Wrist down: updates drop to once a minute and the always-on limits apply.
    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            drawAlwaysOn(dc);
        } else {
            refreshSlowMetrics();
            refreshLiveValues();
            drawFull(dc);
        }
    }

    private function drawFull(dc as Dc) as Void {
        Layout.drawBackground(dc);
        dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);

        drawWeather(dc);
        centered(dc, Layout.DATE_X, Layout.DATE_Y, _dateFont, Metrics.dateText());
        centered(dc, 208, Layout.TIME_Y, _timeFont, Metrics.timeText());
        drawLeftSpot(dc);
        drawSpot(dc, atX(Layout.MIDDLE_X), atY(Layout.SPOTS_Y), 1);
        drawSpot(dc, atX(Layout.RIGHT_X), atY(Layout.SPOTS_Y), 2);
        drawWatchBattery(dc);
    }

    // Garmin allows under 10% of the screen's light here, which rules out the cream
    // background. The same outline digits in cream on black stay well below that.
    private function drawAlwaysOn(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var shift = SHIFTS[System.getClockTime().min % SHIFTS.size()];
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        centered(dc, 208 + shift[0], Layout.DATE_Y + shift[1], _dateFont, Metrics.dateText());
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        centered(dc, 208 + shift[0], Layout.TIME_Y + shift[1], _timeFont, Metrics.timeText());
    }

    // Moves into the round window on watches that have one.
    private function drawLeftSpot(dc as Dc) as Void {
        var x = atX(Layout.LEFT_X);
        var y = atY(Layout.LEFT_Y);
        var window = Layout.windowCenter();
        if (window != null) {
            x = window[0];
            y = window[1] - px(Layout.VALUE_DROP);
        }
        drawSpot(dc, x, y, 0);
    }

    // Takes screen pixels, not design units, because the window's position is in pixels.
    private function drawSpot(dc as Dc, x as Number, y as Number, spot as Number) as Void {
        var picture = _pictures[spot];
        if (picture != null) {
            dc.drawBitmap(x - px(Layout.ICON_SIZE) / 2, y, picture);
        }
        var width = px(Layout.SPOT_WIDTH);
        var font = SpotText.font(dc, _values[spot], width, _numberFonts, _wordFonts);
        var text = SpotText.fit(dc, _values[spot], width, font);
        dc.drawText(x, y + px(Layout.VALUE_DROP), font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Left out entirely when there is no forecast, for example with no phone nearby.
    private function drawWeather(dc as Dc) as Void {
        var icon = _weatherIcon;
        var text = _temperature;
        if (icon == null || text == null) {
            return;
        }
        var textOffset = px(Layout.WEATHER_SIZE) + px(7);
        var x = atX(Layout.WEATHER_X) - (textOffset + dc.getTextWidthInPixels(text, _dateFont)) / 2;
        dc.drawBitmap(x, atY(Layout.WEATHER_Y), icon);
        dc.drawText(x + textOffset, atY(Layout.WEATHER_TEXT_Y), _dateFont, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Drawn in code instead of as a picture because the fill follows the charge.
    private function drawWatchBattery(dc as Dc) as Void {
        var level = Metrics.watchBattery();
        var text = level.toString() + "%";
        var width = px(Layout.BATTERY_WIDTH);
        var height = px(Layout.BATTERY_HEIGHT);
        var textOffset = width + px(15);
        var x = atX(208) - (textOffset + dc.getTextWidthInPixels(text, _smallFont)) / 2;
        var y = atY(Layout.BATTERY_Y);

        dc.setColor(Battery.color(level), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 1, y + 1, Battery.fill(level, width - 2, px(6)), height - 2);
        dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Layout.PEN);
        dc.drawRoundedRectangle(x, y, width, height, px(4));
        dc.drawLine(x + width + px(4), y + height / 3, x + width + px(4), y + height - height / 3);
        dc.drawText(x + textOffset, atY(Layout.BATTERY_TEXT_Y), _smallFont, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function refreshLiveValues() as Void {
        for (var i = 0; i < _kinds.size(); i++) {
            if (EmblemData.isLive(_kinds[i])) {
                _values[i] = EmblemData.text(_kinds[i]);
            }
        }
    }

    private function refreshSlowMetrics() as Void {
        var minute = System.getClockTime().min;
        if (minute == _cachedMinute) {
            return;
        }
        _cachedMinute = minute;
        for (var i = 0; i < _kinds.size(); i++) {
            _values[i] = EmblemData.text(_kinds[i]);
            var id = EmblemData.picture(_kinds[i]);
            if (id != _pictureIds[i]) {
                _pictureIds[i] = id;
                _pictures[i] = WatchUi.loadResource(id) as BitmapType;
            }
        }
        _temperature = null;
        _weatherIcon = null;
        var now = Weather.getCurrentConditions();
        if (now != null) {
            _temperature = Metrics.temperatureText(now);
            _weatherIcon = WatchUi.loadResource(Metrics.weatherIcon(now)) as BitmapType;
        }
    }

    private function centered(dc as Dc, x as Number, y as Number, font as FontType, text as String) as Void {
        dc.drawText(atX(x), atY(y), font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function px(design as Number) as Number {
        return (design * _size + 208) / 416;
    }

    private function atX(design as Number) as Number {
        return _left + px(design);
    }

    private function atY(design as Number) as Number {
        return _top + px(design);
    }
}
