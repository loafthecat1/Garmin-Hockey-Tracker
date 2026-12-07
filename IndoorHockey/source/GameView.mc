//
// The one screen the player sees during a game.
//
// Everything is on a single page on purpose: the watch is under a glove and
// behind a jersey sleeve, and there is no realistic way to change pages while
// skating. What is on screen is chosen so it can be read in the half second
// available while looking down between strides.
//
// Round screens are the hard case. The usable width at any given height is the
// chord of the circle at that height, not the width of the display, so text
// placed near the top or the bottom has far less room than it looks like it
// has. Every line here is measured against its own chord and shrunk to fit.
//

import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class GameView extends WatchUi.View {

    // Vertical anchors, as a fraction of screen height. The time of day sits
    // higher than it used to, where the round screen is wide enough for it to
    // be drawn at a readable size.
    private const Y_HEADER = 0.150;
    private const Y_CLOCK  = 0.395;
    private const Y_SHIFT  = 0.630;
    private const Y_FOOT   = 0.760;
    private const Y_TIME   = 0.885;

    // ---- Neon Grid palette ----
    // Bright neon on pure black: on an AMOLED screen black pixels are off,
    // so the look costs nothing and reads hard against the glass.
    private const NEON_PINK  = 0xFF2BD6;
    private const NEON_CYAN  = 0x22D3EE;
    private const NEON_RED   = 0xFF3B3B;
    private const NEON_GOLD  = 0xFFD23F;
    private const LAVENDER   = 0xB9B0CC;
    private const WHITE      = 0xFFFFFF;
    // Glow: the same hue at roughly a third of the brightness, drawn behind.
    private const GLOW_PINK  = 0x6B1259;
    private const GLOW_CYAN  = 0x0E5560;
    private const GLOW_RED   = 0x6B1818;
    // The horizon grid on the ready screen, and the empty ring track. The
    // track stays bright enough to read through rink glare (see
    // drawShiftRing()); the grid is decoration and stays well back.
    private const GRID       = 0x4A0F40;
    private const TRACK      = 0x6E5F8A;

    // How much of the available chord a line may occupy.
    private const WIDTH_MARGIN = 0.94;

    private var _model as GameModel;
    private var _timer as Timer.Timer?;
    private var _isRound as Boolean = true;

    // Strings that never change, loaded once. Loading a resource is expensive
    // and this view redraws every second for as long as the game runs, which
    // now has no upper bound.
    private var _txtPaused as String = "PAUSED";
    private var _txtFinal as String = "FINAL";
    private var _txtNotRecording as String = "NOT RECORDING";
    private var _txtOnIce as String = "ON";
    private var _txtBench as String = "BENCH";
    private var _txtGame as String = "Game";
    private var _txtShifts as String = "Shifts";
    private var _txtIce as String = "Ice";
    private var _txtAvg as String = "Avg Shift";
    private var _txtIceHr as String = "On-Ice HR";
    private var _txtWorkRest as String = "Work:Rest";
    private var _txtMotion as String = "MOTION";
    private var _txtNoSensor as String = "NO MOTION DATA";
    private var _txtHoldToPause as String = "KEEP HOLDING";
    private var _txtReleaseToPause as String = "LET GO TO PAUSE";
    private var _txtEndingGame as String = "ENDING GAME";
    private var _txtCoaching as String = "COACHING";
    private var _txtPractice as String = "PRACTICE";
    private var _txtKinds as Array<String> = [] as Array<String>;

    //! Constructor.
    public function initialize(model as GameModel) {
        View.initialize();
        _model = model;
    }

    //! Cache everything that does not change, once.
    public function onLayout(dc as Graphics.Dc) as Void {
        var settings = System.getDeviceSettings();
        _isRound = (settings.screenShape == System.SCREEN_SHAPE_ROUND);

        _txtPaused = WatchUi.loadResource($.Rez.Strings.LabelPaused) as String;
        _txtFinal = WatchUi.loadResource($.Rez.Strings.LabelFinal) as String;
        _txtNotRecording =
            WatchUi.loadResource($.Rez.Strings.LabelNotRecording) as String;
        _txtOnIce = WatchUi.loadResource($.Rez.Strings.LabelOnIce) as String;
        _txtBench = WatchUi.loadResource($.Rez.Strings.LabelBench) as String;
        _txtGame = WatchUi.loadResource($.Rez.Strings.SummaryGame) as String;
        _txtShifts = WatchUi.loadResource($.Rez.Strings.SummaryShifts) as String;
        _txtIce = WatchUi.loadResource($.Rez.Strings.SummaryIce) as String;
        _txtAvg = WatchUi.loadResource($.Rez.Strings.SummaryAvgShift) as String;
        _txtIceHr = WatchUi.loadResource($.Rez.Strings.SummaryIceHr) as String;
        _txtWorkRest = WatchUi.loadResource($.Rez.Strings.SummaryWorkRest) as String;
        _txtMotion = WatchUi.loadResource($.Rez.Strings.LabelMotion) as String;
        _txtNoSensor = WatchUi.loadResource($.Rez.Strings.LabelNoSensor) as String;
        _txtHoldToPause = WatchUi.loadResource($.Rez.Strings.LabelHoldToPause) as String;
        _txtReleaseToPause =
            WatchUi.loadResource($.Rez.Strings.LabelReleaseToPause) as String;
        _txtEndingGame = WatchUi.loadResource($.Rez.Strings.LabelEndingGame) as String;
        _txtCoaching = WatchUi.loadResource($.Rez.Strings.LabelCoaching) as String;
        _txtPractice = WatchUi.loadResource($.Rez.Strings.LabelPractice) as String;
        // In GameKind order.
        _txtKinds = [
            WatchUi.loadResource($.Rez.Strings.LabelHockeyGame) as String,
            WatchUi.loadResource($.Rez.Strings.LabelBroomballGame) as String,
            WatchUi.loadResource($.Rez.Strings.LabelHockeyCoaching) as String,
            WatchUi.loadResource($.Rez.Strings.LabelBroomballCoaching) as String,
            WatchUi.loadResource($.Rez.Strings.LabelHockeyPractice) as String,
            WatchUi.loadResource($.Rez.Strings.LabelBroomballPractice) as String
        ] as Array<String>;
    }

    //! Start the once-a-second redraw.
    public function onShow() as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
        }
        (_timer as Timer.Timer).start(method(:onTick), 1000, true);
        // The auto-end only runs while this screen can show its countdown and
        // GameDelegate can take the press that cancels it. See trackIdle().
        _model.viewVisible = true;
    }

    //! Stop redrawing while the view is off screen. The game clock itself is
    //! driven from the app, not from here, so it keeps running regardless.
    public function onHide() as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
        }
        _model.viewVisible = false;
        // Losing the screen mid-hold means the system took it, and on every
        // product without a LIGHT key that means the controls menu - which is
        // to say somebody reaching for the lock, not for the pause. Drop the
        // hold here as well as on the key coming up, because on that path the
        // key up goes to the overlay and never arrives.
        _model.cancelPauseHold();
    }

    //! Once a second: ask for a redraw.
    public function onTick() as Void {
        WatchUi.requestUpdate();
    }

    // ------------------------------------------------------------------
    // Drawing
    // ------------------------------------------------------------------

    //! Draw the whole screen.
    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        dc.setColor(WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        // One instant for the whole frame. The header, the big clock and the
        // segment line are three different views of the same running clocks,
        // and reading the timer once per draw is what stops them disagreeing
        // by a second when the draw crosses a second boundary.
        _model.openFrame();

        if (_model.state == STATE_FINISHED) {
            drawSummary(dc, w, h);
            _model.closeFrame();
            return;
        }

        if (_model.state == STATE_READY) {
            drawHorizonGrid(dc, w, h);
        }
        drawShiftRing(dc, w, h);
        drawHeader(dc, w, h);
        drawClock(dc, w, h);
        drawSegment(dc, w, h);
        drawFooter(dc, w, h);
        drawTimeOfDay(dc, w, h);
        _model.closeFrame();
    }

    //! A synthwave horizon on the ready screen: horizontal lines that close up
    //! towards the horizon and rays fanning out from a vanishing point above
    //! it. Dim, so the text over it still reads; never drawn during a game.
    private function drawHorizonGrid(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var horizon = (h * 0.70).toNumber();
        dc.setPenWidth(1);
        dc.setColor(GRID, Graphics.COLOR_TRANSPARENT);
        // Spacing grows with the square of the step, which is what makes a flat
        // floor read as receding.
        for (var i = 0; i < 7; i++) {
            var y = horizon + (i * i * 3) + (i * 4);
            if (y >= h) {
                break;
            }
            dc.drawLine(0, y, w, y);
        }
        // Rays converge on the centre but stop at the horizon: above it is sky,
        // and that is where the text is.
        var cx = w / 2;
        for (var k = -6; k <= 6; k++) {
            dc.drawLine(cx + (k * w / 40), horizon, cx + (k * w / 6), h);
        }
    }

    //! Draw text with a neon glow: the glow colour offset a couple of pixels
    //! each way, then the text itself on top. Five draws, so it is kept to a
    //! handful of lines per frame.
    private function drawGlow(dc as Graphics.Dc, x as Number, y as Number,
                              font as Graphics.FontDefinition, text as String,
                              colour as Number, glow as Number, justify as Number) as Void {
        dc.setColor(glow, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x - 2, y, font, text, justify);
        dc.drawText(x + 2, y, font, text, justify);
        dc.drawText(x, y - 2, font, text, justify);
        dc.drawText(x, y + 2, font, text, justify);
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, justify);
    }

    //! Time of day, under the footer and large enough to read at a glance.
    //! Follows the watch's 12/24-hour setting.
    private function drawTimeOfDay(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var now = System.getClockTime();
        var hour = now.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        var text = hour.toString() + ":" + now.min.format("%02d");
        drawFitted(dc, text, Y_TIME, w, h, WHITE,
            [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY]);
    }

    //! Total ice time, and the state when it is not simply running.
    //!
    //! This slot used to hold the period number. With no periods there is a
    //! better use for it: total time on the ice, which is the number this whole
    //! app exists to produce and which otherwise only appeared on the summary
    //! after the game. Paired with the segment line below it the screen now
    //! reads "this shift, and the game so far".
    private function drawHeader(dc as Graphics.Dc, w as Number, h as Number) as Void {
        // Outranks everything else here: it is the only message on this screen
        // that says the watch is about to act without being asked. Red,
        // because yellow is already the colour of "waiting for you".
        if (_model.isEndArmed()) {
            // With the countdown, because a message that something will happen
            // by itself is only useful if it says how long there is to stop it.
            // Built every second, as the running header already is.
            var left = (_model.endArmRemainingMs() + 999) / 1000;
            drawFittedGlow(dc, _txtEndingGame + " " + left.toString(),
                Y_HEADER, w, h, NEON_RED, GLOW_RED,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY,
                 Graphics.FONT_XTINY]);
            return;
        }

        // START is down and the hold is running: the player needs to know the
        // watch heard the press, and that it has not paused yet. Once the
        // threshold is past the hint says so, because the pause now happens on
        // the release and a hold that says nothing at that point is the
        // "feels broken" that 2.5.5 was right to worry about.
        if (_model.pauseHoldArmed()) {
            drawFitted(dc,
                _model.pauseHoldReady() ? _txtReleaseToPause : _txtHoldToPause,
                Y_HEADER, w, h, NEON_GOLD,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY,
                 Graphics.FONT_XTINY]);
            return;
        }

        var text = "";
        var colour = LAVENDER;
        var glow = GLOW_CYAN;

        if (_model.state == STATE_READY) {
            // The sport picker lives here: UP/DOWN steps through it before
            // the game. Magenta says ready; the full name leaves no room for
            // the word.
            text = kindLabel();
            colour = NEON_PINK;
            glow = GLOW_PINK;
        } else if (_model.state == STATE_PAUSED) {
            text = _txtPaused;
            colour = NEON_GOLD;
            glow = 0x5C4A10;
        } else if (!_model.tracksShifts()) {
            text = _model.isPractice() ? _txtPractice : _txtCoaching;
            colour = NEON_CYAN;
        } else {
            // Built only here: the other states replace it, and formatting a
            // clock every second to throw it away is the cost this file's
            // string caching exists to avoid.
            text = _txtIce + " " + Fmt.clock(_model.iceTimeMs());
            colour = NEON_CYAN;
        }

        drawFittedGlow(dc, text.toUpper(), Y_HEADER, w, h, colour, glow,
            [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]);
    }

    //! The big clock: how long the game has been running, counting up.
    private function drawClock(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var text = Fmt.clock(_model.clockMs());
        var colour = (_model.state == STATE_PAUSED) ? NEON_GOLD : WHITE;
        drawFittedGlow(dc, text, Y_CLOCK, w, h, colour, GLOW_CYAN,
            [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
             Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM]);
    }

    //! On the ice, or on the bench, and for how long.
    //!
    //! The colour carries the message: green while the shift is within target,
    //! amber once it is over, red once it is well over. Blue means the bench,
    //! which is deliberately a different hue family so there is no chance of
    //! mistaking a long rest for a long shift at a glance.
    private function drawSegment(dc as Graphics.Dc, w as Number, h as Number) as Void {
        if (_model.state == STATE_READY) {
            // Before the game this line is a live sensor check rather than a
            // placeholder: the number tracks wrist movement, so a few seconds
            // of waving confirms the one thing that silently breaks.
            var detector = _model.detector;
            var text = _txtMotion + " " + detector.motion;
            var colour = LAVENDER;
            if (!detector.hasMotionSensor) {
                text = _txtNoSensor;
                colour = NEON_RED;
            } else if (detector.motion >= detector.threshold) {
                colour = NEON_CYAN;
            }
            drawFitted(dc, text, Y_SHIFT, w, h, colour,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]);
            return;
        }

        if (!_model.tracksShifts()) {
            // No shift to time. The motion number is still worth a glance.
            drawFitted(dc, _txtMotion + " " + _model.detector.motion, Y_SHIFT, w, h,
                LAVENDER,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY,
                 Graphics.FONT_XTINY]);
            return;
        }

        var elapsed = _model.segmentMs();
        var label = _model.onIce() ? _txtOnIce : _txtBench;
        var colour = LAVENDER;

        if (_model.onIce()) {
            colour = shiftColour(elapsed, _model.shiftTargetMs);
        }

        drawFittedGlow(dc, label + " " + Fmt.clock(elapsed), Y_SHIFT, w, h, colour,
            glowOf(colour),
            [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY]);
    }

    // Ring stroke widths: the normal one, and the heavier one used past the
    // shift target so that being over is visible without relying on colour.
    private const PEN_RING = 5;
    private const PEN_OVER = 11;

    //! The glow that goes behind a neon colour.
    private function glowOf(colour as Number) as Number {
        if (colour == NEON_PINK) { return GLOW_PINK; }
        if (colour == NEON_RED) { return GLOW_RED; }
        if (colour == NEON_CYAN) { return GLOW_CYAN; }
        return 0x3A3346;
    }

    //! How a shift of this length against this target should be coloured.
    //!
    //! Read by both the shift line and the ring around it. They used to carry
    //! their own copies of the thresholds and the copies had drifted apart -
    //! the ring turned red at twice the target while the number turned red at
    //! 1.3x, so a 90-second shift against a 60-second target showed a red
    //! number inside an orange ring. One function, one answer.
    //!
    //! Neon: cyan within target, magenta once over, red once well over. Cyan
    //! and magenta differ in lightness as well as hue, and the ring thickens
    //! past the target, so the signal never rests on colour alone.
    private function shiftColour(elapsed as Number, target as Number) as Number {
        if (target <= 0) {
            return NEON_CYAN;
        }
        if (elapsed >= (target * 13) / 10) {
            return NEON_RED;
        }
        if (elapsed >= target) {
            return NEON_PINK;
        }
        return NEON_CYAN;
    }

    //! Heart rate and shift count, the two numbers worth a glance mid-game.
    private function drawFooter(dc as Graphics.Dc, w as Number, h as Number) as Void {
        // Outranks the sensor warning. A dead accelerometer costs the shift
        // split; no session costs the entire game, and the player can still
        // do something about it - stop, restart the app, or at least know to
        // write the score down.
        //
        // Only once a game is under way. beginSession() runs on the first
        // START, so on the ready screen there is legitimately no session yet
        // and warning there would cry wolf before every single game.
        if ((_model.state == STATE_RUNNING || _model.state == STATE_PAUSED)
                && !_model.isWritingFit()) {
            drawFitted(dc, _txtNotRecording, Y_FOOT, w, h, NEON_RED,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY]);
            return;
        }

        if (_model.state == STATE_RUNNING && !_model.detector.isHealthy()) {
            drawFitted(dc, _txtNoSensor, Y_FOOT, w, h, NEON_RED,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY]);
            return;
        }

        var heartRate = _model.currentHeartRate();
        var hrText = (heartRate == null || heartRate <= 0) ? "--" : heartRate.toString();
        var text = !_model.tracksShifts()
            ? hrText + " BPM"
            : hrText + " BPM  ·  " + _model.shiftCount + " SH";

        drawFitted(dc, text, Y_FOOT, w, h, LAVENDER,
            [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]);
    }

    //! A ring around the edge showing the shift in progress against the target.
    //!
    //! This used to show how much of the period was gone. With no periods it
    //! shows the thing that actually wants watching from across the ice: how
    //! long the current shift has run against the shift target. It fills as the
    //! shift goes on and changes colour with it, so the ring says "get off" at
    //! a glance, without reading a number.
    //!
    //! On the bench it is left as a bare track. A bench spell has no target to
    //! fill against, and inventing one would make the ring mean two different
    //! things depending on a state the player cannot see from the ring itself.
    private function drawShiftRing(dc as Graphics.Dc, w as Number, h as Number) as Void {
        if (!_isRound || _model.state == STATE_READY || !_model.tracksShifts()) {
            return;
        }

        var centreX = w / 2;
        var centreY = h / 2;
        // Leave room for the widest pen used below, measured from the centre of
        // the stroke, so the outer edge stays inside the glass on a display
        // that crops its outermost row.
        var radius = ((w < h ? w : h) / 2) - (PEN_OVER / 2) - 2;

        // The empty track. Brighter than it was: at 0x555555 this was a 2.9:1
        // stroke at the very edge of the screen, which through rink glare at
        // arm's length read as no ring at all - the same as the bench.
        dc.setPenWidth(PEN_RING);
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(centreX, centreY, radius);

        var target = _model.shiftTargetMs;
        var elapsed = _model.segmentMs();
        if (!_model.onIce() || target <= 0 || elapsed <= 0) {
            dc.setPenWidth(1);
            return;
        }

        var colour = shiftColour(elapsed, target);

        if (elapsed >= target) {
            // Past the target the ring is full, so it cannot grow any further
            // and colour alone would carry the whole "get off" signal - no use
            // to a red-green colour-blind player. A thicker stroke says it
            // again without relying on hue.
            //
            // Drawn as a circle rather than a 360-degree arc deliberately: a
            // full turn asks drawArc for an arc whose start equals its end, and
            // what it does with that is undocumented. A circle is the same
            // shape with defined behaviour.
            dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(PEN_OVER);
            dc.drawCircle(centreX, centreY, radius);
            dc.setPenWidth(1);
            return;
        }

        // Within target the ring runs cyan, and its last quarter turns magenta
        // as a warning that the target is close - the same signal the mockup
        // drew. A wide dim stroke underneath is the glow.
        var fraction = elapsed.toFloat() / target.toFloat();
        var sweep = 360.0 * fraction;
        var warnAt = 270.0;
        dc.setPenWidth(PEN_RING + 6);
        dc.setColor(GLOW_CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(centreX, centreY, radius, Graphics.ARC_CLOCKWISE, 90, 90.0 - sweep);
        dc.setPenWidth(PEN_RING);
        dc.setColor(NEON_CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(centreX, centreY, radius, Graphics.ARC_CLOCKWISE, 90,
            90.0 - (sweep < warnAt ? sweep : warnAt));
        if (sweep > warnAt) {
            dc.setColor(NEON_PINK, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(centreX, centreY, radius, Graphics.ARC_CLOCKWISE,
                90.0 - warnAt, 90.0 - sweep);
        }
        dc.setPenWidth(1);
    }

    //! The full name of the chosen game kind, e.g. "BROOMBALL PRACTICE".
    private function kindLabel() as String {
        var kind = _model.gameKind;
        return (kind >= 0 && kind < _txtKinds.size()) ? _txtKinds[kind] : "";
    }

    //! The post-game card, drawn in place rather than as a separate view so
    //! that nothing has to be pushed from inside a confirmation callback.
    private function drawSummary(dc as Graphics.Dc, w as Number, h as Number) as Void {
        drawFittedGlow(dc, _txtFinal, 0.13, w, h, NEON_PINK, GLOW_PINK,
            [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY]);

        if (!_model.tracksShifts()) {
            drawFittedGlow(dc, kindLabel(), 0.37, w, h, NEON_CYAN, GLOW_CYAN,
                [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY]);
            drawFittedGlow(dc, Fmt.clock(_model.totalPlayedMs()), 0.53, w, h,
                WHITE, GLOW_CYAN,
                [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM]);
            return;
        }

        // Label on the left, value on the right, the value coloured where it
        // is one of the two numbers the app exists for.
        var rows = [
            [_txtGame, Fmt.clock(_model.totalPlayedMs()), WHITE],
            [_txtShifts, _model.shiftCount.toString(), WHITE],
            [_txtIce, Fmt.clock(_model.iceTimeMs()), NEON_CYAN],
            [_txtAvg, Fmt.clock(_model.averageShiftMs()), WHITE],
            [_txtWorkRest, workRestText(), WHITE],
            [_txtIceHr, hrText(), NEON_PINK]
        ];

        var top = 0.265;
        var step = 0.105;
        var font = Graphics.FONT_TINY;
        var cx = w / 2;
        for (var i = 0; i < rows.size(); i++) {
            var row = rows[i] as Array;
            var y = (h * (top + (step * i))).toNumber();
            // Each row uses the chord at its own height, so the columns hug
            // the round edge instead of a fixed box that wastes the middle.
            var half = usableWidth(y, dc.getFontHeight(font), w, h) / 2;
            if (half > (w * 0.36).toNumber()) {
                half = (w * 0.36).toNumber();
            }
            dc.setColor(LAVENDER, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx - half, y, font, (row[0] as String).toUpper(),
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(row[2] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx + half, y, font, row[1] as String,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //! Rest per unit of work, as "1:2.4".
    private function workRestText() as String {
        var ratio = _model.workRestX100();
        if (ratio <= 0) {
            return "--";
        }
        var whole = ratio / 100;
        var tenths = (ratio % 100) / 10;
        return "1:" + whole + "." + tenths;
    }

    //! On-ice average heart rate next to the whole-game average, because the
    //! gap between the two is the point: a game average is diluted by every
    //! minute spent on the bench.
    private function hrText() as String {
        var ice = _model.iceAverageHr();
        if (ice <= 0) {
            return "--";
        }
        if (_model.finalAvgHr > 0) {
            return ice + " / " + _model.finalAvgHr;
        }
        return ice.toString();
    }

    // ------------------------------------------------------------------
    // Text fitting
    // ------------------------------------------------------------------

    //! Draw one centred line at the largest font that actually fits.
    private function drawFitted(dc as Graphics.Dc, text as String, yFraction as Float,
                                w as Number, h as Number, colour as Number,
                                candidates as Array<Graphics.FontDefinition>) as Void {
        var centreY = (h * yFraction).toNumber();
        var font = fittingFont(dc, text, centreY, w, h, candidates);
        dc.setColor(colour, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, centreY, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! drawFitted(), with a neon glow behind the text.
    private function drawFittedGlow(dc as Graphics.Dc, text as String, yFraction as Float,
                                    w as Number, h as Number, colour as Number, glow as Number,
                                    candidates as Array<Graphics.FontDefinition>) as Void {
        var centreY = (h * yFraction).toNumber();
        var font = fittingFont(dc, text, centreY, w, h, candidates);
        drawGlow(dc, w / 2, centreY, font, text, colour, glow,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! The largest candidate font whose rendering of this text fits the width
    //! available at this height. Falls back to the smallest candidate.
    private function fittingFont(dc as Graphics.Dc, text as String, centreY as Number,
                                 w as Number, h as Number,
                                 candidates as Array<Graphics.FontDefinition>) as Graphics.FontDefinition {
        for (var i = 0; i < candidates.size(); i++) {
            var font = candidates[i];
            var height = dc.getFontHeight(font);
            var available = usableWidth(centreY, height, w, h);
            if (available > 0 && dc.getTextWidthInPixels(text, font) <= available) {
                return font;
            }
        }
        return candidates[candidates.size() - 1];
    }

    //! How wide a line may be at a given height.
    //!
    //! On a round screen the display is a circle, so the room available at a
    //! given height is the chord at that height, which narrows sharply towards
    //! the top and bottom. Measuring against the full screen width is what
    //! makes text run off the edge of a round watch.
    private function usableWidth(centreY as Number, textHeight as Number,
                                 w as Number, h as Number) as Number {
        if (!_isRound) {
            return (w * WIDTH_MARGIN).toNumber();
        }
        var radius = (w < h ? w : h) / 2.0;
        var dy = (centreY - (h / 2.0)).abs() + (textHeight / 2.0);
        if (dy >= radius) {
            return 0;
        }
        var halfChord = Math.sqrt((radius * radius) - (dy * dy));
        return (halfChord * 2.0 * WIDTH_MARGIN).toNumber();
    }
}
