import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Font candidates for each line of the game screen, largest first: the view
//! draws each line in the first one that fits the round screen's chord.
//!
//! This copy is built for the Forerunner 165 only (see monkey.jungle): the
//! Neon Grid bitmap fonts drawn at its 390x390 size, falling back to the
//! built-in fonts for anything too long. source-plain/ScreenFonts.mc is the
//! built-in-only copy every other device gets.
module ScreenFonts {

    var _clock as Array<FontType>? = null;
    var _clockSmall as Array<FontType>? = null;
    var _header as Array<FontType>? = null;
    var _shift as Array<FontType>? = null;
    var _mid as Array<FontType>? = null;
    var _body as Array<FontType>? = null;
    var _row as FontType = Graphics.FONT_TINY;

    //! Load the fonts once. Called from the view's onLayout().
    function load() as Void {
        if (_clock != null) {
            return;
        }
        var clock = WatchUi.loadResource($.Rez.Fonts.NeonClock) as FontResource;
        var clockSmall = WatchUi.loadResource($.Rez.Fonts.NeonClockSmall) as FontResource;
        var shift = WatchUi.loadResource($.Rez.Fonts.NeonShift) as FontResource;
        var mid = WatchUi.loadResource($.Rez.Fonts.NeonMid) as FontResource;
        var head = WatchUi.loadResource($.Rez.Fonts.NeonHead) as FontResource;
        var headSmall = WatchUi.loadResource($.Rez.Fonts.NeonHeadSmall) as FontResource;
        var body = WatchUi.loadResource($.Rez.Fonts.NeonBody) as FontResource;

        _clock = [clock, clockSmall, Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM];
        _clockSmall = [clockSmall, Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM];
        _header = [head, headSmall, Graphics.FONT_XTINY];
        _shift = [shift, mid, head, Graphics.FONT_XTINY];
        _mid = [mid, head, headSmall, Graphics.FONT_XTINY];
        _body = [body, headSmall, Graphics.FONT_XTINY];
        _row = body;
    }

    //! The game clock.
    function clock() as Array<FontType> { return _clock as Array<FontType>; }
    //! A smaller clock: the final screen's total time.
    function clockSmall() as Array<FontType> { return _clockSmall as Array<FontType>; }
    //! The header line: game kind, ice time, pause and end prompts.
    function header() as Array<FontType> { return _header as Array<FontType>; }
    //! The current shift line.
    function shift() as Array<FontType> { return _shift as Array<FontType>; }
    //! Time of day and the FINAL title.
    function mid() as Array<FontType> { return _mid as Array<FontType>; }
    //! Small text: footer, motion check, final-screen rows.
    function body() as Array<FontType> { return _body as Array<FontType>; }
    //! The final screen's label/value rows: one font for all six, so they line up.
    function row() as FontType { return _row; }
}
