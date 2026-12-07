import Toybox.Graphics;
import Toybox.Lang;

//! Font candidates for each line of the game screen, largest first: the view
//! draws each line in the first one that fits the round screen's chord.
//!
//! The built-in-fonts copy, for every device except the Forerunner 165,
//! which gets the Neon Grid bitmap fonts from source-neon/ScreenFonts.mc (see
//! monkey.jungle). Both copies have the same functions.
module ScreenFonts {

    function load() as Void {
    }

    function clock() as Array<FontType> {
        return [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM];
    }

    function clockSmall() as Array<FontType> {
        return [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM];
    }

    function header() as Array<FontType> {
        return [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY,
                Graphics.FONT_XTINY];
    }

    function shift() as Array<FontType> {
        return [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL,
                Graphics.FONT_TINY];
    }

    function mid() as Array<FontType> {
        return [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY];
    }

    function body() as Array<FontType> {
        return [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
    }

    function row() as FontType {
        return Graphics.FONT_TINY;
    }
}
