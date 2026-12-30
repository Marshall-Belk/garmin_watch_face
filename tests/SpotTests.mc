import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module SpotTests {

    // An emblem missing from every group could never be chosen on the watch.
    (:test)
    function everyEmblemIsInOneGroup(logger as Logger) as Boolean {
        var seen = [] as Array<Number>;
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            Test.assert(WatchUi.loadResource(Emblems.groupLabel(group)) != null);
            var kinds = Emblems.inGroup(group);
            for (var i = 0; i < kinds.size(); i++) {
                Test.assertMessage(seen.indexOf(kinds[i]) < 0, "emblem " + kinds[i] + " is in two groups");
                var label = Emblems.label(kinds[i]);
                Test.assertMessage(label != null && WatchUi.loadResource(label) != null, "no name for emblem " + kinds[i]);
                seen.add(kinds[i]);
            }
        }
        Test.assertEqualMessage(seen.size(), 63, "number of emblems in the menu");
        return true;
    }

    (:test)
    function menuOffersWhatTheWatchHas(logger as Logger) as Boolean {
        var count = 0;
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            count += EmblemData.offered(group).size();
        }
        Test.assertEqualMessage(count, WatchValues.AVAILABLE ? 63 : 47, "emblems on offer");
        return true;
    }

    // Puts the old choice back, because the simulator keeps saved settings.
    (:test)
    function choiceIsSaved(logger as Logger) as Boolean {
        for (var spot = 0; spot < Spots.COUNT; spot++) {
            var before = Spots.kind(spot);
            Spots.save(spot, Emblems.UV);
            var after = Spots.kind(spot);
            Spots.save(spot, before);
            Test.assertEqualMessage(after, Emblems.UV, "spot " + spot);
            Test.assertEqualMessage(Spots.kind(spot), before, "spot " + spot + " restored");
        }
        return true;
    }
}
