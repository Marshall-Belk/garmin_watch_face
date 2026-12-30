import Toybox.Graphics;
import Toybox.Lang;

// Makes a value fit its spot. Three values share a row, so a long one would run into its
// neighbor, and the longest depend on which emblems the wearer picks.
module SpotText {

    // The characters in the two number fonts. Matches VALUES in tools/build_assets.py.
    const NUMBER_CHARACTERS = "0123456789,.:-+/%°h()";

    function isNumber(text as String) as Boolean {
        var characters = text.toCharArray();
        for (var i = 0; i < characters.size(); i++) {
            if (NUMBER_CHARACTERS.find(characters[i].toString()) == null) {
                return false;
            }
        }
        return true;
    }

    // The first font that fits, or the last if none does. Pass them largest first.
    //
    // Numbers and words get different lists: only the date font and the tiny font have
    // letters, and adding them to the others would cost memory for a few rare values.
    function font(dc as Dc, text as String, width as Number, numbers as Array<FontType>, words as Array<FontType>) as FontType {
        var fonts = isNumber(text) ? numbers : words;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(text, fonts[i]) <= width) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    // Shortens what still doesn't fit. Only words such as "Unproductive" are ever that
    // long, and their first letters are enough. The tests check that no number is cut.
    function fit(dc as Dc, text as String, width as Number, font as FontType) as String {
        var end = text.length();
        while (end > 1 && dc.getTextWidthInPixels(text, font) > width) {
            end--;
            text = text.substring(0, end) as String;
        }
        return text;
    }
}
