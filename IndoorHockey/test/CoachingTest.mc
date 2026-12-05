// Unit tests for the coaching mode. Built only with test.jungle and -t, so
// none of this ships. Run in the simulator: monkeydo bin/test.prg fr165 -t

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

//! Draw every screen of the game into an offscreen bitmap, so a drawing
//! path that throws fails the test instead of the watch.
function drawAll(model as GameModel) as Void {
    var bitmap = Graphics.createBufferedBitmap({:width => 260, :height => 260}).get() as Graphics.BufferedBitmap;
    var dc = bitmap.getDc();
    var view = new GameView(model);
    view.onLayout(dc);
    view.onUpdate(dc);
}

function freshModel() as GameModel {
    var model = new GameModel();
    // Start from hockey whatever an earlier test stored.
    while (model.gameKind != GAME_HOCKEY) {
        model.toggleGameKind(true);
    }
    return model;
}

(:test)
function pickerCyclesThroughCoaching(logger as Logger) as Boolean {
    var model = freshModel();
    model.toggleGameKind(true);
    Test.assertEqual(model.gameKind, GAME_BROOMBALL);
    model.toggleGameKind(true);
    Test.assertEqual(model.gameKind, GAME_COACHING);
    model.toggleGameKind(true);
    Test.assertEqual(model.gameKind, GAME_HOCKEY);
    model.toggleGameKind(false);
    Test.assertEqual(model.gameKind, GAME_COACHING);
    model.toggleGameKind(false);
    Test.assertEqual(model.gameKind, GAME_BROOMBALL);
    // Remembered between launches.
    var again = new GameModel();
    Test.assertEqual(again.gameKind, GAME_BROOMBALL);
    return true;
}

(:test)
function coachingSessionHasNoShifts(logger as Logger) as Boolean {
    var model = freshModel();
    model.toggleGameKind(false);   // hockey -> coaching
    Test.assert(model.isCoaching());
    drawAll(model);                // ready screen

    model.start();
    Test.assertEqual(model.state, STATE_RUNNING);
    Test.assert(model.isWritingFit());
    for (var i = 0; i < 5; i++) { model.onTick(); }
    drawAll(model);                // running screen

    // The detector deciding "bench" must not end the shift.
    model.detector.forceState(OFF_ICE);
    for (var i = 0; i < 5; i++) { model.onTick(); }
    Test.assert(model.onIce());
    Test.assertEqual(model.shiftCount, 1);

    // Nor may a manual correction.
    model.markSwitchTo(false);
    model.markSwitch();
    Test.assert(model.onIce());
    Test.assertEqual(model.shiftCount, 1);
    Test.assertEqual(model.benchTimeMs(), 0);

    model.pause();
    drawAll(model);                // paused screen
    model.toggleRun();
    Test.assertEqual(model.state, STATE_RUNNING);

    model.endGame(true);
    Test.assertEqual(model.state, STATE_FINISHED);
    drawAll(model);                // summary screen
    return true;
}

(:test)
function hockeyStillTakesCorrections(logger as Logger) as Boolean {
    var model = freshModel();
    model.start();
    for (var i = 0; i < 3; i++) { model.onTick(); }
    model.markSwitchTo(false);
    Test.assert(!model.onIce());
    drawAll(model);
    model.endGame(false);
    return true;
}
