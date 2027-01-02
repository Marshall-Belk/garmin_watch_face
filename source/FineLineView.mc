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

    // Always-on nudges, at least one stroke width apart, so no pixel stays lit.
    private const SHIFTS = [[0, 0], [4, 0], [4, 4], [0, 4], [-4, 4],
                            [-4, 0], [-4, -4], [0, -4], [4, -4]] as Array<Array<Number>>;

    private var _timeFont as FontType;
    private var _dateFont as FontType;
    private var _valueFont as FontType;
    private var _smallFont as FontType;
    // Only loaded when the digits have a color, to save memory otherwise.
    private var _fillFont as FontType? = null;
    private var _digitColors as Array<Number>? = null;
    private var _theme as Number = 0;
    private var _accent as Number = 0;
    private var _numberFonts as Array<FontType>;
    private var _wordFonts as Array<FontType>;

    // The three data spots, left to right: which icon, its picture and its value. Only the
    // chosen pictures are in memory, so more icons to choose from cost nothing here.
    // loadSettings() fills them.
    private var _kinds as Array<Number> = [0, 0, 0] as Array<Number>;
    private var _shown as Array<Number?> = [null, null, null] as Array<Number?>;
    private var _pictures as Array<IconPicture?> = [null, null, null] as Array<IconPicture?>;
    private var _values as Array<String> = ["", "", ""] as Array<String>;

    private var _size as Number = 416;
    private var _left as Number = 0;
    private var _top as Number = 0;
    private var _asleep as Boolean = false;

    // The screen redraws every second while you look at it, but these change slowly
    // and cost more to read, so they are refreshed once a minute.
    private var _cachedMinute as Number = -1;
    private var _temperature as String? = null;
    private var _weatherShown as Number? = null;
    private var _weatherIcon as IconPicture? = null;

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

    // Called at the start, and again when the wearer changes something in Customize or on
    // their phone.
    function loadSettings() as Void {
        for (var i = 0; i < Spots.COUNT; i++) {
            _kinds[i] = Spots.kind(i);
        }
        Themes.settle();
        _theme = Themes.theme();
        _accent = Themes.accent();
        _shown = [null, null, null] as Array<Number?>;
        _weatherShown = null;
        _digitColors = IconColors.digits(_theme, _accent);
        var fill = _digitColors == null ? null : Palette.fillFont();
        _fillFont = fill == null ? null : WatchUi.loadResource(fill) as FontType;
        WatchValues.follow(IconData.complicationTypes(_kinds), method(:onValueChanged));
        _cachedMinute = -1;
    }

    // The watch has a new value for a followed icon. Read it at the next redraw.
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
        dc.setColor(Palette.INK, Graphics.COLOR_TRANSPARENT);

        drawWeather(dc);
        centered(dc, Layout.DATE_X, Layout.DATE_Y, _dateFont, Metrics.dateText());
        drawTime(dc, Metrics.timeText());
        for (var i = 0; i < Spots.COUNT; i++) {
            drawSpot(dc, i);
        }
        drawWatchBattery(dc);
    }

    // The digits' colors go down first, one character at a time, and the outline on top.
    private function drawTime(dc as Dc, text as String) as Void {
        var colors = _digitColors;
        var font = _fillFont;
        if (colors != null && font != null) {
            var left = atX(208) - dc.getTextWidthInPixels(text, _timeFont) / 2;
            for (var i = 0; i < text.length(); i++) {
                var x = left + dc.getTextWidthInPixels(text.substring(0, i) as String, _timeFont);
                dc.setColor(Themes.digitColor(colors, i, text.length()), Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, atY(Layout.TIME_Y), font, text.substring(i, i + 1) as String, Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(Palette.INK, Graphics.COLOR_TRANSPARENT);
        }
        centered(dc, 208, Layout.TIME_Y, _timeFont, text);
    }

    // Garmin allows under 10% of the screen's light here, which rules out the cream
    // background. The same outline digits in cream on black stay well below that.
    private function drawAlwaysOn(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var shift = SHIFTS[System.getClockTime().min % SHIFTS.size()];
        dc.setColor(Palette.DIM, Graphics.COLOR_TRANSPARENT);
        centered(dc, 208 + shift[0], Layout.DATE_Y + shift[1], _dateFont, Metrics.dateText());
        dc.setColor(Palette.PAPER, Graphics.COLOR_TRANSPARENT);
        centered(dc, 208 + shift[0], Layout.TIME_Y + shift[1], _timeFont, Metrics.timeText());
    }

    // The complication type whose app belongs to what is under a touch, or null. Uses the same
    // positions as drawing, so the two can't drift apart.
    function appAt(touchX as Number, touchY as Number) as Number? {
        for (var i = 0; i < Spots.COUNT; i++) {
            var at = spotPosition(i);
            if (Spots.isTouched(touchX, touchY, at[0], at[1], px(Layout.SPOT_WIDTH),
                                px(Layout.VALUE_DROP + Spots.VALUE_HEIGHT), px(Spots.TOUCH_MARGIN))) {
                return IconData.appType(_kinds[i]);
            }
        }
        // Without a forecast there is no weather on the face to hold.
        if (_weatherIcon != null && _temperature != null
                && isRowTouched(touchX, touchY, Layout.WEATHER_X, Layout.WEATHER_Y, Layout.WEATHER_SIZE)) {
            return IconData.WEATHER_APP;
        }
        if (isRowTouched(touchX, touchY, 208, Layout.BATTERY_TEXT_Y, Spots.VALUE_HEIGHT)) {
            return IconData.BATTERY_APP;
        }
        return null;
    }

    private function isRowTouched(touchX as Number, touchY as Number, x as Number, y as Number,
                                  height as Number) as Boolean {
        return Spots.isTouched(touchX, touchY, atX(x), atY(y), px(Spots.ROW_WIDTH), px(height),
                               px(Spots.TOUCH_MARGIN));
    }

    // The center and top of a spot, in screen pixels, not design units, because the window's
    // position is in pixels. The left spot moves into the round window on watches that have one.
    private function spotPosition(spot as Number) as [Number, Number] {
        if (spot == 1) {
            return [atX(Layout.MIDDLE_X), atY(Layout.SPOTS_Y)];
        }
        if (spot == 2) {
            return [atX(Layout.RIGHT_X), atY(Layout.SPOTS_Y)];
        }
        var window = Layout.windowCenter();
        if (window != null) {
            return [window[0], window[1] - px(Layout.VALUE_DROP)];
        }
        return [atX(Layout.LEFT_X), atY(Layout.LEFT_Y)];
    }

    private function drawSpot(dc as Dc, spot as Number) as Void {
        var at = spotPosition(spot);
        var x = at[0];
        var y = at[1];
        var picture = _pictures[spot];
        if (picture != null) {
            picture.draw(dc, x - px(Layout.ICON_SIZE) / 2, y);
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
        icon.draw(dc, x, atY(Layout.WEATHER_Y));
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
        dc.setColor(Palette.INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Layout.PEN);
        dc.drawRoundedRectangle(x, y, width, height, px(4));
        dc.drawLine(x + width + px(4), y + height / 3, x + width + px(4), y + height - height / 3);
        dc.drawText(x + textOffset, atY(Layout.BATTERY_TEXT_Y), _smallFont, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function refreshLiveValues() as Void {
        for (var i = 0; i < _kinds.size(); i++) {
            if (IconData.isLive(_kinds[i])) {
                _values[i] = IconData.text(_kinds[i]);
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
            _values[i] = IconData.text(_kinds[i]);
            var icon = IconData.picture(_kinds[i]);
            if (icon != _shown[i]) {
                _shown[i] = icon;
                // Let go of the old picture first, so the two are never in memory together.
                _pictures[i] = null;
                _pictures[i] = new IconPicture(icon, _theme, _accent);
            }
        }
        _temperature = null;
        var now = Weather.getCurrentConditions();
        if (now == null) {
            return;
        }
        _temperature = Metrics.temperatureText(now);
        var weather = Metrics.weatherIcon(now);
        if (weather != _weatherShown) {
            _weatherShown = weather;
            _weatherIcon = null;
            _weatherIcon = new IconPicture(weather, _theme, _accent);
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
