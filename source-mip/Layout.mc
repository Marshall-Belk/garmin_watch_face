// 208 px reflective screens such as the Forerunner 55. They show eight pure colors and
// can't blend edges, so the cream becomes white. Small text is larger relative to the
// screen, because at half the pixels it would be unreadable, and rows move to fit it.
module Layout {
    const BACKGROUND = 0xFFFFFF;
    const INK = 0x000000;
    const GREEN = 0x00FF00;
    const PEN = 1;

    // Icon sizes match ICONS and WEATHER in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 40;
    const WEATHER_Y = 18;
    const WEATHER_TEXT_Y = 20;
    const DATE_Y = 60;
    const TIME_Y = 90;
    const COLUMN_GAP = 112;
    const ICON_Y = 236;
    const VALUE_Y = 288;

    const BATTERY_Y = 346;
    const BATTERY_TEXT_Y = 336;
    const BATTERY_WIDTH = 42;
    const BATTERY_HEIGHT = 22;
}
