// Unit tests for the game kinds: the picker, and the no-shift sessions
// (coaching and practice). Built only with test.jungle and -t, so none of
// this ships. Run in the simulator: monkeydo bin/test.prg fr165 /t

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

//! Draw the game screen into an offscreen bitmap, so a drawing path that
//! throws fails the test instead of the watch.
function drawAll(model as GameModel) as Void {
    var bitmap = Graphics.createBufferedBitmap({:width => 260, :height => 260}).get() as Graphics.BufferedBitmap;
    var dc = bitmap.getDc();
    var view = new GameView(model);
    view.onLayout(dc);
    view.onUpdate(dc);
}

//! A model on the ready screen with the given kind chosen.
function modelOf(kind as Number) as GameModel {
    var model = new GameModel();
    while (model.gameKind != kind) {
        model.toggleGameKind(true);
    }
    return model;
}

(:test)
function pickerCyclesThroughAllSix(logger as Logger) as Boolean {
    var model = modelOf(GAME_HOCKEY);
    var order = [GAME_BROOMBALL, GAME_COACHING, GAME_BROOMBALL_COACHING,
                 GAME_HOCKEY_PRACTICE, GAME_BROOMBALL_PRACTICE, GAME_HOCKEY];
    for (var i = 0; i < order.size(); i++) {
        model.toggleGameKind(true);
        Test.assertEqual(model.gameKind, order[i]);
        drawAll(model);   // every ready screen label fits and draws
    }
    model.toggleGameKind(false);
    Test.assertEqual(model.gameKind, GAME_BROOMBALL_PRACTICE);
    // Remembered between launches.
    var again = new GameModel();
    Test.assertEqual(again.gameKind, GAME_BROOMBALL_PRACTICE);
    return true;
}

(:test)
function onlyGamesTrackShifts(logger as Logger) as Boolean {
    for (var kind = 0; kind < GAME_KINDS; kind++) {
        var model = modelOf(kind);
        Test.assertEqual(model.tracksShifts(), kind == GAME_HOCKEY || kind == GAME_BROOMBALL);
        Test.assertEqual(model.isPractice(), kind == GAME_HOCKEY_PRACTICE || kind == GAME_BROOMBALL_PRACTICE);
    }
    return true;
}

(:test)
function gamesUseStillnessRules(logger as Logger) as Boolean {
    for (var kind = 0; kind < GAME_KINDS; kind++) {
        var model = modelOf(kind);
        model.start();
        Test.assertEqual(model.detector.stillMode, kind == GAME_HOCKEY || kind == GAME_BROOMBALL);
        model.endGame(false);
    }
    return true;
}

//! Run a whole no-shift session of one kind and check no shift ever appears.
function noShiftSession(kind as Number) as Void {
    var model = modelOf(kind);
    Test.assert(!model.tracksShifts());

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
}

(:test)
function hockeyCoachingHasNoShifts(logger as Logger) as Boolean {
    noShiftSession(GAME_COACHING);
    return true;
}

(:test)
function broomballPracticeHasNoShifts(logger as Logger) as Boolean {
    noShiftSession(GAME_BROOMBALL_PRACTICE);
    return true;
}

(:test)
function gamesStillTakeCorrections(logger as Logger) as Boolean {
    var kinds = [GAME_HOCKEY, GAME_BROOMBALL];
    for (var k = 0; k < kinds.size(); k++) {
        var model = modelOf(kinds[k]);
        model.start();
        for (var i = 0; i < 3; i++) { model.onTick(); }
        drawAll(model);
        model.markSwitchTo(false);
        Test.assert(!model.onIce());
        model.endGame(false);
    }
    return true;
}
