package funkin.states;

import backend.Globals.NoteRating;
import backend.NoteHandler;
import backend.events.BeatEvent;
import backend.events.StepEvent;
import backend.scripting.Scripts.EventProcess;
import backend.shaders.GlitchEffect;
import flixel.FlxObject;
import flixel.addons.effects.FlxTrail;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.system.debug.stats.Stats;
import flixel.util.FlxTimer;
import funkin.data.Song;
import funkin.data.SongEvent;
import funkin.data.Stage;
import funkin.objects.Bar;
import funkin.objects.Character;
import funkin.objects.LongNote;
import funkin.objects.LongNoteCover;
import funkin.objects.Note;
import funkin.objects.NoteSplash;
import funkin.objects.StrumNote;
import funkin.objects.Strumline;
import funkin.objects.Transition;
#if !html5
import cpp.vm.ExecutionTrace;
#end

class PlayState extends FlxState
{
	var bf:Character;

	public var strumlines:FlxTypedGroup<Strumline>;
	public var noteSplashes:FlxTypedGroup<NoteSplash>;
	public var longNoteCovers:FlxTypedGroup<LongNoteCover>;
	public var notesTypedGroup:FlxTypedGroup<Note>;

	public var noteMap:Map<Strumline, Array<Note>> = new Map<Strumline, Array<Note>>();

	public static var loadedSong:String;

	// chart note array of array to allow support for more than 2 characters
	var notesLoaded:Bool = false;

	public var noteInts:Array<Int> = [];

	public static var song:Song;

	public var stage:StageFile;

	var loadAhead:Int = 50;
	var totalNotes:Float = 0;

	public var camGame:FlxCamera;
	public var camUI:FlxCamera;

	public var hud:HScript = null;
	public var pauseSubstate:HScriptSubstate = null;

	public var characters:Map<String, Character> = [];

	// public var mainStage:Stage = new Stage("stage");
	public var stages:Map<String, Stage> = [];
	public var currentStage:Stage;

	public var baseZoom:Float = 0.85;

	var cameraTween:FlxTween;
	var lastCameraTween:Float = 0;

	public var paused:Bool = false;
	public var songEnded:Bool = false;

	public var noteSparrow:FlxAtlasFrames;

	var camCenterX:Float = -350;
	var camCenterY:Float = -350;

	var animDeb:Array<Float> = [];

	public static var scrollSpeed:Float = 0;

	public static var instance:PlayState;

	var hitNoteDebounce:Array<Bool> = [];

	public static var hitsound:FlxSound;

	var desiredCamPos:FlxPoint;

	public static var health:Float = 1.0; // im health
	public static var misses:Int = 0; // im misses
	public static var score:Int = 0; // im score

	// we're the song stat brothers
	var camFollow:FlxObject; // I like this system ngl.

	var timeSinceLastNote:Float = 0;

	var initialized:Bool = false;

	override public function create()
	{
		super.create();
		instance = this;

		Scripts.callOnScripts("onPlaystatePreInit", []);

		initialized = false;

		health = 1.0;

		misses = 0;
		score = 0;

		desiredCamPos = FlxPoint.get(0, 0);
		// #if desktop
		// Gc.run(true);
		// #end

		hitsound = FlxG.sound.create(Paths.audio("scrollMenu", "audio/sounds", ENGINE)).setup(1, false, false);

		Conductor.evDisp.addEventListener(Conductor.beatEvent.type, beatHit);
		Conductor.evDisp.addEventListener(Conductor.stepEvent.type, stepHit);

		// noteSparrow = Paths.sparrow('notes', 'images/shared', ENGINE);

		camUI = new FlxCamera(0, 0, 1280, 720, 1);
		camUI.bgColor = FlxColor.TRANSPARENT;

		camGame = FlxG.camera;
		FlxG.cameras.add(camUI, false);

		// camGame.width = 12;
		// camGame.height = 3500;

		if (loadedSong == null)
		{
			loadedSong = 'beat-the-meat';
			trace("Could not find song, defaulting to " + MiscUtil.capitalize(loadedSong.replace("-", " ")));
		}

		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();

		song = new Song(loadedSong);

		Conductor.reset(song.info.bpm);

		SongHandler.load(loadedSong, song.info.songFiles.inst, song.info.songFiles.vocals, song.tempDir);
		SongHandler.inst.onComplete = endSong;

		for (stageDef in song.info.stages)
		{
			var stage:Stage = new Stage(stageDef);

			stage.build();
			stage.setVisibility(false);

			stages.set(stageDef, stage);
			stage = null;
		}
		currentStage = stages[song.info.stages[0]];
		currentStage.setVisibility(true);

		baseZoom = currentStage.data.baseZoom;

		camGame.zoom = baseZoom;

		strumlines = new FlxTypedGroup<Strumline>();
		strumlines.zIndex = ZLayers.UI;

		notesTypedGroup = new FlxTypedGroup<Note>();
		notesTypedGroup.zIndex = ZLayers.UI + 2;

		longNoteCovers = new FlxTypedGroup<LongNoteCover>();
		longNoteCovers.zIndex = ZLayers.UI + 3;

		noteSplashes = new FlxTypedGroup<NoteSplash>();
		noteSplashes.zIndex = ZLayers.UI + 4;

		// Create character declarations
		for (charData in song.info.characters)
		{
			var charPos = currentStage.getPositionFromMarker(charData.positionMarker);
			var char:Character = new Character(charData.character, charPos.x, charPos.y);

			characters.set(charData.name, char);
		}

		// Create strumlines
		for (i in 0...song.info.strumlines.length)
		{
			var strumLine:Strumline = new Strumline(song.info.strumlines[i].strumNotes, song.info.strumlines[i].characters, song.info.strumlines[i].playable,
				song.info.strumlines[i].kerning, song.info.strumlines[i].noteskin, song.info.strumlines[i].position[0], song.info.strumlines[i].position[1], i);

			strumLine.scale = song.info.strumlines[i].scale;
			strumLine.updateStrums();

			strumLine.cameras = [camUI];

			strumlines.add(strumLine);
			trace('added strumline ' + i);

			for (k in 0...strumLine.strumNotes.length)
			{
				if (strumLine.playable)
				{
					hitNoteDebounce.push(false);
				}
			}

			noteMap.set(strumLine, []);
		}

		add(strumlines);
		add(notesTypedGroup);
		add(longNoteCovers);
		add(noteSplashes);

		if (characters.get(strumlines.members[0].characterNames[0]).cameraOffset != null)
		{
			camCenterX = characters.get(strumlines.members[0].characterNames[0]).getCameraPos(strumlines.members[0].playable).x;
			camCenterY = characters.get(strumlines.members[0].characterNames[0]).getCameraPos(strumlines.members[0].playable).y;
		}

		/*camFollow = new FlxObject(0, 0, 1, 1);
			camFollow.setPosition(camCenterX, camCenterY);

			add(camFollow);

			FlxG.camera.follow(camFollow, LOCKON, 0);
			FlxG.camera.snapToTarget();

			trace(camFollow.getPosition());
			trace(FlxG.camera.x + " " + FlxG.camera.y); */

		FlxG.camera.scroll.x = camCenterX;
		FlxG.camera.scroll.y = camCenterY;

		for (i in 0...strumlines.length)
			animDeb[i] = 0;

		// Load in strums

		for (char in characters)
		{
			char.zIndex = ZLayers.CHARACTER;
			add(char);
		}

		scrollSpeed = song.info.scrollSpeed * 7;
		renderNotes();

		// #if desktop
		// Gc.run(true);
		// #end

		for (char in characters)
		{
			desiredCamPos = FlxPoint.get(char.x
				+ char.animCamOffsets.get('Idle').x
				+ char.cameraOffset.x,
				char.y
				+ char.animCamOffsets.get('Idle').y
				+ char.cameraOffset.y);
			break; // just get first character
		}

		if (song.info.hud == null)
		{
			trace("Hud script not specified, returning to default");
			initHUD('BaseHUD');
		}
		else
			initHUD(song.info.hud);

		Scripts.callOnScripts("onPlaystatePostInit", []);

		SortUtil.reorder();

		song.strumlines = null;

		AssetTracking.gcClean();
	}

	var safeContexts:Array<ScriptContext> = [ScriptContext.ANY, ScriptContext.STATE, ScriptContext.OTHER]; // These won't get removed.

	override function destroy()
	{
		super.destroy();

		for (key in Scripts.scripts.keys())
		{ // Unload all scripts with contexts relating to songs.
			var script = Scripts.scripts[key];

			if (!safeContexts.contains(script.context))
			{
				Scripts.remove(key);
			}
		}

		instance = null;
	}

	override public function update(elapsed:Float)
	{
		SongHandler.update();

		super.update(elapsed);

		if (!SongHandler.loaded)
			return;

		if (!initialized && SongHandler.loaded)
		{
			SongHandler.play();
			SongHandler.forceSync();
			initialized = true;
		}

		if (SongHandler.playing)
			NoteHandler.runNoteCheck(noteMap, elapsed);

		Scripts.callOnScripts("preUpdate", [elapsed]);

		processInputs();

		for (i in 0...animDeb.length)
		{
			animDeb[i] += elapsed;
		}

		if (SongHandler.inst != null && SongHandler.voices != null)
		{
			if (SongHandler.inst.length >= SongHandler.voices.length)
			{
				Conductor.setConductorTime(SongHandler.inst.time, elapsed);
			}
			else
			{
				Conductor.setConductorTime(SongHandler.voices.time, elapsed);
			}
		}
		else if (SongHandler.inst != null)
		{
			Conductor.setConductorTime(SongHandler.inst.time, elapsed);
		}

		processEvents();

		if (camGame.zoom != baseZoom && !MathUtil.isInRange(camGame.zoom, baseZoom, 0.01))
		{
			if (camGame.zoom > baseZoom)
			{
				camGame.zoom -= 0.2 * elapsed;
			}
			else
			{
				camGame.zoom += 0.2 * elapsed;
			}
		}
		else if (MathUtil.isInRange(camGame.zoom, baseZoom, 0.005))
		{
			camGame.zoom = baseZoom;
		}

		if (health > 2)
			health = 2;
		if (health < 0)
			health = 0;

		if (FlxPoint.get(camGame.scroll.x, camGame.scroll.y) != desiredCamPos)
		{
			FlxG.camera.scroll.x += (((desiredCamPos.x - (FlxG.camera.width / 2)) - FlxG.camera.scroll.x) * (5 * elapsed));
			FlxG.camera.scroll.y += ((desiredCamPos.y - (FlxG.camera.height / 2) - FlxG.camera.scroll.y) * (5 * elapsed));
		}

		for (longNoteCover in longNoteCovers.members)
		{
			if (longNoteCover.strum != null)
			{
				if (!longNoteCover.strum.pressedOnSustain)
				{
					longNoteCover.end();
				}
			}
			if (longNoteCover.delete)
			{
				longNoteCovers.remove(longNoteCover, true);
				longNoteCover.destroy();
			}
		}

		timeSinceLastNote += elapsed;

		Scripts.callOnScripts("update", [elapsed]);
	}

	function beatHit(e:BeatEvent)
	{
		Scripts.callOnScripts("preBeatHit", [Conductor.curBeat]);

		if (!initialized || strumlines == null || strumlines.length <= 0)
			return;
		if (Conductor.curBeat % 2 == 0)
		{
			for (i in 0...strumlines.length)
			{
				for (v in 0...strumlines.members[i].characters.length)
				{
					if (strumlines.members[i].characters[v].playingSpecial || strumlines.members[i].characters[v].playingLongNote)
						animDeb[i] = 0;
				}
				if (animDeb[i] >= 0.5)
				{
					animDeb[i] = 0;
					for (v in 0...strumlines.members[i].characters.length)
					{
						if (!strumlines.members[i].characters[v].playingSpecial && !strumlines.members[i].characters[v].playingLongNote)
							playAnimation(strumlines.members[i].characters[v], 'Idle', true, strumlines.members[i].playable);
					}
				}
			}
		}

		Scripts.callOnScripts("beatHit", [Conductor.curBeat]);
	}

	function stepHit(e:StepEvent)
	{
		Scripts.callOnScripts("preStepHit", [Conductor.curStep]);
		Scripts.callOnScripts("stepHit", [Conductor.curStep]);
	}

	public function endSong()
	{
		if (songEnded)
			return;
		var eventReturn = Scripts.callOnScripts("songEnd", []);
		if (Scripts.getCallEventResult(eventReturn) == EventProcess.CANCEL)
			return;

		songEnded = true;

		song = null;
		strumlines = null;

		var transition:Transition = new Transition();
		transition.cameras = [camUI];
		transition.play(Transition.DOWN, 0.5, () -> FlxG.switchState(() -> new MainMenuState()));
		add(transition);
	}

	// i fixed ts
	function activateNote(noteVal:Int, animation:String, input:String)
	{
		var alreadyProcessed:Bool = false;
		if (notesTypedGroup.length <= 0)
			return;

		for (i in 0...notesTypedGroup.length)
		{
			if(alreadyProcessed)
				break;
			if (notesTypedGroup.members[i] != null)
			{
				var thisNote:Note = notesTypedGroup.members[i];
				var nextNote:Note = null;

				if (i+1 <= notesTypedGroup.length) {
					nextNote = notesTypedGroup.members[i+1];
				}
				
				if (nextNote != null) {
					if (thisNote.noteData.value == noteVal 
						&& nextNote.noteData.value == noteVal
						&& thisNote.strumnote.playable
						&& nextNote.strumnote.playable
						&& MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), thisNote.noteData.time, 125)
						&& MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), nextNote.noteData.time, 125))
					{
						if (nextNote.noteData.time < thisNote.noteData.time) {
							thisNote = nextNote;
						}
					}
				}
				
				
				if (thisNote.noteData.value == noteVal
					&& thisNote.strumnote.playable
					&& MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), thisNote.noteData.time, 125))
				{
					var hitType:NoteRating = NoteRating.BAD;
					if (MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), thisNote.noteData.time, 50))
					{
						hitType = NoteRating.PERFECT;
						score += 100;
						trace('perfect hit');

						if (thisNote.strumline.noteskinData.splashesEnabled)
						{
							var splash:NoteSplash = new NoteSplash(thisNote.strumnote,
								thisNote.strumnote.x + thisNote.strumline.noteskinData.splashes.offset[0],
								thisNote.strumnote.y + thisNote.strumline.noteskinData.splashes.offset[1]);
							splash.cameras = thisNote.strumline.cameras;
							// splash.scale = thisNote.strumnote.scale;
							noteSplashes.add(splash);
							splash.splash();
						}
					}
					else if (MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), thisNote.noteData.time, 85))
					{
						hitType = NoteRating.GREAT;
						score += 75;
						trace('great hit');
					}
					else if (MathUtil.isInRange((Conductor.TIME + Conductor.deltaOffset), thisNote.noteData.time, 120))
					{
						hitType = NoteRating.GOOD;
						score += 50;
						trace('good hit');
					}
					thisNote.strumnote.pressedOnNote = true;
					for (v in 0...thisNote.strumnote.characters.length)
					{
						noteHit(thisNote, thisNote.strumnote.input, thisNote.strumnote.characters[v], thisNote.strumnote.playable);
					}
					SongHandler.voices.volume = 1;
					if (thisNote.longNote != null)
					{
						thisNote.alpha = 0;
						thisNote.held = true;
						thisNote.strumnote.pressedOnSustain = true;
						trace('clicked long note');
						thisNote.input = input;

						var goodCover:Bool = false;
						if (thisNote.strumnote.playable)
							goodCover = true;
						else
							goodCover = false;

						createLongNoteCover(thisNote.strumnote, goodCover);
					}
					else
					{
						thisNote.destroy();
						notesTypedGroup.remove(thisNote, true);
					}
					Scripts.callOnScripts("noteScored", [noteVal, hitType]);
					alreadyProcessed = true;
				}
			}
		}
	}

	function deactivateNote(noteVal:Int)
	{
		for (i in 0...strumlines.length)
		{
			if (strumlines.members[i].members[noteVal].playable && strumlines.members[i].members[noteVal].pressedOnNote)
			{
				strumlines.members[i].members[noteVal].pressedOnNote = false;
			}
		}
	}

	var newTmr:Array<FlxTimer> = [];

	public function activateEnemyNote(strumnote:StrumNote, value:Int)
	{
		if (timeSinceLastNote >= (60 / Conductor.BPM) * 2)
			desiredCamPos = FlxPoint.get(strumnote.characters[0].x
				+ strumnote.characters[0].animCamOffsets.get(strumnote.input).x + strumnote.characters[0].cameraOffset.x,
				strumnote.characters[0].y
					+ strumnote.characters[0].animCamOffsets.get(strumnote.input).y
						+ strumnote.characters[0].cameraOffset.y);
		for (i in 0...strumnote.characters.length)
		{
			SongHandler.voices.volume = 1;
			if (!songEnded) animDeb[strumlines.members.indexOf(strumnote.strumline)] = 0; // GENIUS
			playAnimation(strumnote.characters[i], strumnote.input, true);
			if (newTmr[value] != null)
			{
				newTmr[value].reset(0.1);
			}
			else
			{
				newTmr[value] = new FlxTimer().start(0.1, function(tmr:FlxTimer)
				{
					strumnote.pressedOnNote = false;
				});
			}
		}
	}

	var camTween:FlxTween;

	function playAnimation(char:Character, anim:String, force:Bool = false, playable:Bool = false)
	{
		char.playAnimation(anim, force);
		if (!playable)
			return;

		// if(camTween != null){
		// 	camTween.cancel();
		// }
		// camTween = FlxTween.tween(camGame, {x: camCenterX - char.animCamOffsets[anim].x, y: camCenterY - char.animCamOffsets[anim].y}, 0.1, {
		// 	ease: FlxEase.quadInOut
		// });
	}

	// calls note graphics and adds them
	function loadNote(i:Int, note:NoteData, j:Int)
	{
		// trace('starting loading note' + j);
		// optimized this by removing the need for stupid ass functions n shit
		var noteNew:Note = new Note(strumlines.members[i].strumNotes[note.value].angle, strumlines.members[i], note, 0, 0,
			strumlines.members[i].members[note.value].scale.x, strumlines.members[i].members[note.value].scale.y, j);

		noteNew.cameras = [camUI];
		noteMap.get(strumlines.members[i]).push(noteNew);
		// trace('loaded note' + j);
	}

	// just pre-renders all notes cuz FUCK whatever I had before
	function renderNotes()
	{
		var total:Int = 0;
		for (i in 0...song.strumlines.length)
		{
			for (j in 0...song.strumlines[i].notes.length)
			{
				// trace('renderingNotes');
				loadNote(i, song.strumlines[i].notes[j], total);
				total++;
			}
		}
	}

	public function noteHit(note:Note, animation:String, char:Character, playable:Bool)
	{
		var eventReturn = Scripts.callOnScripts("noteHit", [note, char, playable]);
		if (Scripts.getCallEventResult(eventReturn) == EventProcess.CANCEL)
			return;

		var eventData = {
			health: 0.023,
			doAnimation: true
		};
		eventData = Scripts.getCombinedCallResult(eventReturn, eventData);

		health += eventData.health;

		if (eventData.doAnimation)
		{
			if (note != null && note.longNote != null) {
				note.setCharactersLongNoteState(true);
				note.strumnote.pressedOnSustain = true;
			}
				
			animDeb[strumlines.members.indexOf(note.strumline)] = 0;
			playAnimation(char, animation, true, playable);
		}
		desiredCamPos = FlxPoint.get(char.x
			+ char.animCamOffsets.get(animation).x
			+ char.cameraOffset.x,
			char.y
			+ char.animCamOffsets.get(animation).y
			+ char.cameraOffset.y);
		timeSinceLastNote = 0;
	}

	public function noteMiss(note:Note, animation:String)
	{
		var eventReturn = Scripts.callOnScripts("noteMiss", [note]);
		if (Scripts.getCallEventResult(eventReturn) == EventProcess.CANCEL)
		{
			note.destroy();
			return;
		}

		var eventData = {
			health: 0.0475,
			misses: 1,
			muteVoices: true,
			doAnimation: true
		};
		eventData = Scripts.getCombinedCallResult(eventReturn, eventData);

		if (note.longNote != null)
			trace('long note missed');
		health -= eventData.health;
		misses += eventData.misses;

		if (eventData.muteVoices)
			SongHandler.voices.volume = 0;

		if (eventData.doAnimation)
		{
			for (v in 0...note.strumnote.characters.length)
			{
				playAnimation(note.strumnote.characters[v], animation + "Miss", true, note.strumnote.playable);
			}
		}

		note.destroy();
	}

	function processEvents()
	{
		if (song == null)
			return;
		for (event in song.events)
		{
			if (Conductor.TIME >= event.time && !event.triggered)
			{
				event.trigger();
				trace('event triggered');
			}
		}
	}

	function processInputs()
	{
		if (CoolInput.pressed("noteLeft"))
		{
			hitNoteDebounce[0] = false;
			activateNote(0, 'singLEFT', "noteLeft");
		}
		if (CoolInput.pressed("noteDown"))
		{
			hitNoteDebounce[1] = false;
			activateNote(1, 'singDOWN', "noteDown");
		}
		if (CoolInput.pressed("noteUp"))
		{
			hitNoteDebounce[2] = false;
			activateNote(2, 'singUP', "noteUp");
		}
		if (CoolInput.pressed("noteRight"))
		{
			hitNoteDebounce[3] = false;
			activateNote(3, 'singRIGHT', "noteRight");
		}

		if (CoolInput.pressed("skipTime"))
		{
			SongHandler.skipTime(5000);
		}
		if (CoolInput.pressed("plus"))
		{
			scrollSpeed *= 1.1;
		}
		if (CoolInput.pressed("minus"))
		{
			scrollSpeed *= 0.9;
		}
		if (CoolInput.pressed("accept"))
		{
			if (!paused)
			{
				if (Paths.exists(Paths.hscript("PauseSubstate", "substates")))
				{
					pauseSubstate = new HScriptSubstate("PauseSubstate", Paths.hscript("PauseSubstate", "scripts/substates", CONTENT));
				}
				else
				{
					// trace('Could not find custom pause substate, falling back to default');
					pauseSubstate = new HScriptSubstate("PauseSubstate", Paths.hscript("PauseSubstate", "scripts/substates", ENGINE));
				}
				SongHandler.pause();
				paused = true;

				openSubState(pauseSubstate);
			}
		}
		if (CoolInput.pressed("return"))
		{
			endSong(); // Let me have my convenience.
		}
	}

	public function createLongNoteCover(strumNote:StrumNote, goodCover:Bool = false)
	{
		if (!strumNote.strumline.noteskinData.sustainCoversEnabled)
			return;
		var longNoteCover:LongNoteCover = new LongNoteCover(strumNote, strumNote.x + strumNote.strumline.noteskinData.sustainCovers.offset[0],
			strumNote.y + strumNote.strumline.noteskinData.sustainCovers.offset[1], goodCover);
		longNoteCover.cameras = strumNote.strumline.cameras;
		longNoteCovers.add(longNoteCover);
		longNoteCover.start();
	}

	function initHUD(name:String)
	{
		if (Paths.exists(Paths.hscript(name, "hud")))
		{
			hud = Scripts.create(name + "-hud", Paths.hscript(name, "hud"), ScriptContext.HUD);
		}
		else
		{
			hud = Scripts.create(name + "-hud", Paths.hscript("BaseHUD", "hud"), ScriptContext.HUD);
		}

		hud.set("add", add);
		hud.set("remove", remove);
		hud.set("this", this);
	}
}
