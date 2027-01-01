import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// The Customize menu on the watch: pick a spot, then a group, then an icon, or pick a theme
// or an accent color. Garmin's own Menu2 draws the lists, so they look and scroll the way
// each watch's menus do, with buttons or touch.

// The first menu. Each row shows its current choice.
class SpotMenu extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({ :title => Rez.Strings.AppName });
        var names = [Rez.Strings.LeftSpot, Rez.Strings.MiddleSpot, Rez.Strings.RightSpot] as Array<ResourceId>;
        for (var spot = 0; spot < Spots.COUNT; spot++) {
            addItem(new WatchUi.MenuItem(names[spot], Icons.label(Spots.kind(spot)), spot, null));
        }
        // Black-and-white watches have only one look.
        if (Palette.THEMES.size() > 1) {
            addItem(new WatchUi.MenuItem(Rez.Strings.Theme, null, :theme, null));
            addItem(new WatchUi.MenuItem(Rez.Strings.Accent, null, :accent, null));
            showColors();
        }
    }

    // Both at once, because picking a theme also takes the accent off.
    function showColors() as Void {
        setSubLabel(:theme, Palette.themeLabel(Themes.theme()));
        setSubLabel(:accent, Palette.accentLabel(Themes.accent()));
    }

    private function setSubLabel(id as Symbol, label as ResourceId) as Void {
        var item = getItem(findItemById(id));
        if (item != null) {
            item.setSubLabel(label);
        }
    }
}

class SpotMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _menu as SpotMenu;

    function initialize(menu as SpotMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as MenuItem) as Void {
        if (item.getId() == :theme) {
            WatchUi.pushView(ColorMenus.themes(), new ColorMenuDelegate(_menu, true), WatchUi.SLIDE_LEFT);
            return;
        }
        if (item.getId() == :accent) {
            WatchUi.pushView(ColorMenus.accents(), new ColorMenuDelegate(_menu, false), WatchUi.SLIDE_LEFT);
            return;
        }
        var menu = new WatchUi.Menu2({ :title => item.getLabel() });
        for (var group = 0; group < Icons.GROUP_COUNT; group++) {
            // Older watches can't show any training value, so they don't get that group.
            if (IconData.offered(group).size() > 0) {
                menu.addItem(new WatchUi.MenuItem(Icons.groupLabel(group), null, group, null));
            }
        }
        WatchUi.pushView(menu, new GroupMenuDelegate(item), WatchUi.SLIDE_LEFT);
    }
}

// The lists of themes and accent colors. Each opens on the current choice.
module ColorMenus {

    function themes() as Menu2 {
        var menu = new WatchUi.Menu2({ :title => Rez.Strings.Theme, :focus => Palette.THEMES.indexOf(Themes.theme()) });
        for (var i = 0; i < Palette.THEMES.size(); i++) {
            var theme = Palette.THEMES[i];
            menu.addItem(new WatchUi.IconMenuItem(Palette.themeLabel(theme), null, theme,
                new WatchUi.Bitmap({
                    :rezId => Palette.themeIcon(theme),
                    :locX => WatchUi.LAYOUT_HALIGN_CENTER,
                    :locY => WatchUi.LAYOUT_VALIGN_CENTER
                }), null));
        }
        return menu;
    }

    function accents() as Menu2 {
        var menu = new WatchUi.Menu2({ :title => Rez.Strings.Accent, :focus => Palette.ACCENTS.indexOf(Themes.accent()) });
        for (var i = 0; i < Palette.ACCENTS.size(); i++) {
            var accent = Palette.ACCENTS[i];
            menu.addItem(new WatchUi.IconMenuItem(Palette.accentLabel(accent), null, accent,
                new AccentDot(Palette.accent(accent)), null));
        }
        return menu;
    }
}

// A dot in the accent's color. Drawn in code, so a new accent needs no picture.
class AccentDot extends WatchUi.Drawable {

    private var _color as Number?;

    // Nothing is drawn for no accent, but the name still lines up with the others.
    function initialize(shades as Array<Number>?) {
        Drawable.initialize({});
        _color = shades == null ? null : shades[0];
    }

    function draw(dc as Dc) as Void {
        var color = _color;
        if (color == null) {
            return;
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var x = dc.getWidth() / 2;
        var y = dc.getHeight() / 2;
        var radius = (x < y ? x : y) * 2 / 3;
        // A light rim keeps the black outline visible on a black menu.
        dc.setColor(Palette.WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, radius);
        dc.setColor(Palette.INK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, radius - 1);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, radius - 1 - Layout.PEN);
    }
}

// Saves the choice right away and goes back to the first menu.
class ColorMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _menu as SpotMenu;
    private var _isTheme as Boolean;

    function initialize(menu as SpotMenu, isTheme as Boolean) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _isTheme = isTheme;
    }

    function onSelect(item as MenuItem) as Void {
        var number = item.getId() as Number;
        if (_isTheme) {
            Themes.saveTheme(number);
        } else {
            Themes.saveAccent(number);
        }
        _menu.showColors();
        // The watch only reports changes made on the phone, so tell the face ourselves.
        (Application.getApp() as FineLineApp).onSettingsChanged();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class GroupMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _spotItem as MenuItem;

    function initialize(spotItem as MenuItem) {
        Menu2InputDelegate.initialize();
        _spotItem = spotItem;
    }

    // Only the chosen group's names are loaded, which keeps the menu small in memory.
    function onSelect(item as MenuItem) as Void {
        var menu = new WatchUi.Menu2({ :title => item.getLabel() });
        var kinds = IconData.offered(item.getId() as Number);
        for (var i = 0; i < kinds.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(Icons.label(kinds[i]) as ResourceId, null, kinds[i], null));
        }
        WatchUi.pushView(menu, new IconMenuDelegate(_spotItem), WatchUi.SLIDE_LEFT);
    }
}

class IconMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _spotItem as MenuItem;

    function initialize(spotItem as MenuItem) {
        Menu2InputDelegate.initialize();
        _spotItem = spotItem;
    }

    // Saves right away and goes back to the three spots, ready to change another one.
    function onSelect(item as MenuItem) as Void {
        Spots.save(_spotItem.getId() as Number, item.getId() as Number);
        _spotItem.setSubLabel(item.getLabel());
        // The watch only reports changes made on the phone, so tell the face ourselves.
        (Application.getApp() as FineLineApp).onSettingsChanged();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
