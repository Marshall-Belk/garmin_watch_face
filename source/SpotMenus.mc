import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// The Customize menu on the watch: pick a spot, then a group, then an emblem, or change the
// color theme. Garmin's own Menu2 draws the lists, so they look and scroll the way each
// watch's menus do, with buttons or touch.

// The first menu. Each spot shows what it holds now.
class SpotMenu extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({ :title => Rez.Strings.AppName });
        var names = [Rez.Strings.LeftSpot, Rez.Strings.MiddleSpot, Rez.Strings.RightSpot] as Array<ResourceId>;
        for (var spot = 0; spot < Spots.COUNT; spot++) {
            addItem(new WatchUi.MenuItem(names[spot], Emblems.label(Spots.kind(spot)), spot, null));
        }
        // Black-and-white watches have only one look.
        if (ThemeColors.NUMBERS.size() > 1) {
            addItem(new WatchUi.MenuItem(Rez.Strings.Theme, ThemeColors.label(Themes.chosen()), :theme, null));
        }
    }
}

class SpotMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as MenuItem) as Void {
        if (item.getId() == :theme) {
            // Each press shows the next theme's name. No separate list for so few.
            var theme = Themes.next(Themes.chosen());
            Themes.save(theme);
            item.setSubLabel(ThemeColors.label(theme));
            // The watch only reports changes made on the phone, so tell the face ourselves.
            (Application.getApp() as FineLineApp).onSettingsChanged();
            return;
        }
        var menu = new WatchUi.Menu2({ :title => item.getLabel() });
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            // Older watches can't show any training value, so they don't get that group.
            if (EmblemData.offered(group).size() > 0) {
                menu.addItem(new WatchUi.MenuItem(Emblems.groupLabel(group), null, group, null));
            }
        }
        WatchUi.pushView(menu, new GroupMenuDelegate(item), WatchUi.SLIDE_LEFT);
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
        var kinds = EmblemData.offered(item.getId() as Number);
        for (var i = 0; i < kinds.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(Emblems.label(kinds[i]) as ResourceId, null, kinds[i], null));
        }
        WatchUi.pushView(menu, new EmblemMenuDelegate(_spotItem), WatchUi.SLIDE_LEFT);
    }
}

class EmblemMenuDelegate extends WatchUi.Menu2InputDelegate {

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
