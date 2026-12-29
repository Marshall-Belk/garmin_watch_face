import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.Weather;

// Draws the face. Every position is in the design's 416 px space and goes through
// px(), so each screen size shares the same numbers. What differs between AMOLED and
// low-color screens lives in Layout, and the build picks the right one per watch.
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
    private var _heart as BitmapType;
    private var _steps as BitmapType;
    private var _bolt as BitmapType;

    private var _width as Number = 416;
    private var _asleep as Boolean = false;

    // The screen redraws every second while you look at it, but these change slowly
    // and cost more to read, so they are refreshed once a minute.
    private var _cachedMinute as Number = -1;
    private var _bodyBattery as String = Metrics.NO_DATA;
    private var _temperature as String? = null;
    private var _weatherIcon as BitmapType? = null;

    function initialize() {
        WatchFace.initialize();
        _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFont) as FontType;
        _dateFont = WatchUi.loadResource(Rez.Fonts.DateFont) as FontType;
        _valueFont = WatchUi.loadResource(Rez.Fonts.ValueFont) as FontType;
        _smallFont = WatchUi.loadResource(Rez.Fonts.SmallFont) as FontType;
        _heart = WatchUi.loadResource(Rez.Drawables.Heart) as BitmapType;
        _steps = WatchUi.loadResource(Rez.Drawables.Steps) as BitmapType;
        _bolt = WatchUi.loadResource(Rez.Drawables.Bolt) as BitmapType;
    }

    function onLayout(dc as Dc) as Void {
        _width = dc.getWidth();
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
            drawFull(dc);
        }
    }

    private function drawFull(dc as Dc) as Void {
        dc.setColor(Layout.INK, Layout.BACKGROUND);
        dc.clear();
        dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);

        drawWeather(dc);
        centered(dc, 208, Layout.DATE_Y, _dateFont, Metrics.dateText());
        centered(dc, 208, Layout.TIME_Y, _timeFont, Metrics.timeText());
        drawMetric(dc, 208 - Layout.COLUMN_GAP, _heart, Metrics.heartRateText());
        drawMetric(dc, 208, _steps, Metrics.stepsText());
        drawMetric(dc, 208 + Layout.COLUMN_GAP, _bolt, _bodyBattery);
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

    private function drawMetric(dc as Dc, x as Number, icon as BitmapType, text as String) as Void {
        dc.drawBitmap(px(x) - px(Layout.ICON_SIZE) / 2, px(Layout.ICON_Y), icon);
        centered(dc, x, Layout.VALUE_Y, _valueFont, text);
    }

    // Left out entirely when there is no forecast, for example with no phone nearby.
    private function drawWeather(dc as Dc) as Void {
        var icon = _weatherIcon;
        var text = _temperature;
        if (icon == null || text == null) {
            return;
        }
        var textOffset = px(Layout.WEATHER_SIZE) + px(7);
        var x = (_width - textOffset - dc.getTextWidthInPixels(text, _dateFont)) / 2;
        dc.drawBitmap(x, px(Layout.WEATHER_Y), icon);
        dc.drawText(x + textOffset, px(Layout.WEATHER_TEXT_Y), _dateFont, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Drawn in code instead of as a picture because the fill follows the charge.
    private function drawWatchBattery(dc as Dc) as Void {
        var level = Metrics.watchBattery();
        var text = level.toString() + "%";
        var width = px(Layout.BATTERY_WIDTH);
        var height = px(Layout.BATTERY_HEIGHT);
        var textOffset = width + px(15);
        var x = (_width - textOffset - dc.getTextWidthInPixels(text, _smallFont)) / 2;
        var y = px(Layout.BATTERY_Y);

        dc.setColor(Layout.GREEN, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 1, y + 1, (width - 2) * level / 100, height - 2);
        dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Layout.PEN);
        dc.drawRoundedRectangle(x, y, width, height, px(4));
        dc.drawLine(x + width + px(4), y + height / 3, x + width + px(4), y + height - height / 3);
        dc.drawText(x + textOffset, px(Layout.BATTERY_TEXT_Y), _smallFont, text, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function refreshSlowMetrics() as Void {
        var minute = System.getClockTime().min;
        if (minute == _cachedMinute) {
            return;
        }
        _cachedMinute = minute;
        _bodyBattery = Metrics.bodyBatteryText();
        _temperature = null;
        _weatherIcon = null;
        var now = Weather.getCurrentConditions();
        if (now != null) {
            _temperature = Metrics.temperatureText(now);
            _weatherIcon = WatchUi.loadResource(Metrics.weatherIcon(now)) as BitmapType;
        }
    }

    private function centered(dc as Dc, x as Number, y as Number, font as FontType, text as String) as Void {
        dc.drawText(px(x), px(y), font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function px(design as Number) as Number {
        return (design * _width + 208) / 416;
    }
}
