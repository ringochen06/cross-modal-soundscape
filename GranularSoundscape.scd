s.boot;
s.options.outDevice = "Built-in Output";
s.options.numOutputBusChannels = 2;
s.options.sampleRate = 44100;
s.meter;
s.options.numInputBusChannels = 0;
s.reboot;
s.quit;


(
s.waitForBoot {
s.freeAll;
Buffer.freeAll(s);

    if (currentEnvironment.at(\soundscapeControlWin).notNil) {
    	if (~soundscapeControlWin.isClosed.not) {
    		~soundscapeControlWin.close;
    	};
    	currentEnvironment.put(\soundscapeControlWin, nil);
    };
    currentEnvironment.put(\soundscapeEz, IdentityDictionary.new);
    currentEnvironment.put(\soundscapeOscTxt, IdentityDictionary.new);

    // Sliders control these only (hpFreq fixed at 28 Hz in SynthDef).
    ~grainBase = (
    	dens: 28, dur: 0.65, randAmt: 0.0, lpFreq: 4500, pos: 0.5,
    	reverbMix: 0.60, reverbRoom: 0.93, reverbDamp: 0.28,
    	dryAmp: 0.0, amp: 0.48
    );

    ~buffers = IdentityDictionary.new;
    ~current = (
    	sample_id: nil,
    	label: nil,
    	energy: 0.5,
    	contrast: 0.5,
    	edge_density: 0.3,
    	bright_q1: 0.5,
    	bright_q2: 0.5,
    	bright_q3: 0.5,
    	bright_q4: 0.5,
    	saturation: 0.5,
    	color_warmth: 0.5,
    	synth: nil
    );

    ~soundscapeGuiSuppress = false;

    ~soundscapePushParamsToSynth = {
    	var sn = ~current[\synth];
    	var g = ~grainBase;
    	if (sn.notNil) {
    		sn.set(
    			\dens, g[\dens], \dur, g[\dur], \randAmt, g[\randAmt], \lpFreq, g[\lpFreq], \pos, g[\pos].clip(0.0, 1.0),
    			\reverbMix, g[\reverbMix], \reverbRoom, g[\reverbRoom], \reverbDamp, g[\reverbDamp],
    			\dryAmp, g[\dryAmp], \amp, g[\amp].clip(0.05, 0.85),
    			\contrast, (~current[\contrast] ? 0.5).clip(0.0, 1.0),
    			\edgeDensity, (~current[\edge_density] ? 0.3).clip(0.0, 1.0),
    			\brightQ1, (~current[\bright_q1] ? 0.5).clip(0.0, 1.0),
    			\brightQ2, (~current[\bright_q2] ? 0.5).clip(0.0, 1.0),
    			\brightQ3, (~current[\bright_q3] ? 0.5).clip(0.0, 1.0),
    			\brightQ4, (~current[\bright_q4] ? 0.5).clip(0.0, 1.0),
    			\energy, (~current[\energy] ? 0.5).clip(0.0, 1.0),
    			\saturation, (~current[\saturation] ? 0.5).clip(0.0, 1.0),
    			\colorWarmth, (~current[\color_warmth] ? 0.5).clip(0.0, 1.0)
    		);
    	};
    };

    ~soundscapeSyncOscReadout = {
    	var fmt = { |v| (v ? 0).asFloat.round(0.001).asString };
    	if (~soundscapeOscTxt[\energy].notNil) {
    		~soundscapeOscTxt[\energy].string_("energy (OSC) " ++ fmt.(~current[\energy]));
    		~soundscapeOscTxt[\contrast].string_("contrast (OSC) " ++ fmt.(~current[\contrast]));
    		~soundscapeOscTxt[\edge_density].string_("edge_density (OSC) " ++ fmt.(~current[\edge_density]));
    		~soundscapeOscTxt[\bright_q1].string_("bright_q1 " ++ fmt.(~current[\bright_q1]));
    		~soundscapeOscTxt[\bright_q2].string_("bright_q2 " ++ fmt.(~current[\bright_q2]));
    		~soundscapeOscTxt[\bright_q3].string_("bright_q3 " ++ fmt.(~current[\bright_q3]));
    		~soundscapeOscTxt[\bright_q4].string_("bright_q4 " ++ fmt.(~current[\bright_q4]));
    		~soundscapeOscTxt[\saturation].string_("saturation (OSC) " ++ fmt.(~current[\saturation]));
    		~soundscapeOscTxt[\color_warmth].string_("color_warmth (OSC) " ++ fmt.(~current[\color_warmth]));
    		~soundscapeOscTxt[\label].string_("label (OSC) " ++ (~current[\label] ? "-").asString);
    	};
    };

    ~soundscapeSyncSlidersFromGrainBase = {
    	var g = ~grainBase;
    	if (~soundscapeEz[\dens].notNil) {
    		~soundscapeGuiSuppress = true;
    		[\dens, \dur, \randAmt, \lpFreq, \pos, \reverbMix, \reverbRoom, \reverbDamp, \dryAmp, \amp].do { |k|
    			~soundscapeEz[k].value_(g[k]);
    		};
    		~soundscapeGuiSuppress = false;
    	};
    };

    ~soundscapeSyncGuiFromCurrent = {
    	~soundscapeSyncOscReadout.();
    	~soundscapeSyncSlidersFromGrainBase.();
    };

    ~soundscapeCloseControlGUI = {
    	if (~soundscapeControlWin.notNil) {
    		if (~soundscapeControlWin.isClosed.not) {
    			~soundscapeControlWin.close;
    		};
    		~soundscapeControlWin = nil;
    	};
    	~soundscapeEz = IdentityDictionary.new;
    	~soundscapeOscTxt = IdentityDictionary.new;
    };

    ~soundscapeOpenControlGUI = {
    	var w, hdr, mkSlider, rows, sliderRows;
    	var gKeys = [\dens, \dur, \randAmt, \lpFreq, \pos, \reverbMix, \reverbRoom, \reverbDamp, \dryAmp, \amp];
    	var gLabels = ["dens", "dur", "randAmt", "lpFreq", "position", "reverb mix", "reverb room", "reverb damp", "dry amp", "amp (master)"];
    	var specs = [
    		ControlSpec(2, 60, \exp, 1, ~grainBase[\dens]),
    		ControlSpec(0.005, 0.80, \exp, 0, ~grainBase[\dur]),
    		ControlSpec(0, 1.5, \lin, 0, ~grainBase[\randAmt]),
    		ControlSpec(200, 12000, \exp, 0, ~grainBase[\lpFreq]),
    		ControlSpec(0, 1, \lin, 0, ~grainBase[\pos]),
    		ControlSpec(0, 1, \lin, 0, ~grainBase[\reverbMix]),
    		ControlSpec(0, 1, \lin, 0, ~grainBase[\reverbRoom]),
    		ControlSpec(0, 1, \lin, 0, ~grainBase[\reverbDamp]),
    		ControlSpec(0, 0.5, \lin, 0, ~grainBase[\dryAmp]),
    		ControlSpec(0.05, 0.85, \lin, 0, ~grainBase[\amp])
    	];
    	~soundscapeCloseControlGUI.();
    	w = Window("GranularSoundscape — live controls", Rect(100, 80, 480, 620));
    	hdr = StaticText(w).string_("OSC-driven values (read-only) update on each /soundscape/select.");
    	mkSlider = { |key, label, spec|
    		EZSlider(w, (440 @ 22), label, spec,
    			{ |ez|
    				if (~soundscapeGuiSuppress != true) {
    					~grainBase[key] = ez.value;
    					~soundscapePushParamsToSynth.();
    				};
    			},
    			~grainBase[key] ? spec.default
    		);
    	};
    	rows = [hdr];
    	[\label, \energy, \contrast, \edge_density, \bright_q1, \bright_q2, \bright_q3, \bright_q4, \saturation, \color_warmth].do { |k|
    		var t = StaticText(w).string_("");
    		~soundscapeOscTxt[k] = t;
    		rows = rows ++ [t];
    	};
    	rows = rows ++ [StaticText(w).string_("Manual (grainBase + output) — sliders call synth.set:")];
    	sliderRows = gKeys.collect { |k, i| mkSlider.(k, gLabels[i], specs[i]) };
    	rows = rows ++ sliderRows;
    	w.layout_(VLayout(*(rows.collect { |x|
    		if (x.isKindOf(EZSlider)) { x.view } { x }
    	})));
    	w.front;
    	~soundscapeControlWin = w;
    	gKeys.do { |k, i| ~soundscapeEz[k] = sliderRows[i] };
    	~soundscapeSyncOscReadout.();
    	~soundscapeSyncSlidersFromGrainBase.();
    	w.onClose_({
    		~soundscapeControlWin = nil;
    		~soundscapeEz = IdentityDictionary.new;
    		~soundscapeOscTxt = IdentityDictionary.new;
    	});
    	"GranularSoundscape control window open.".postln;
    };

    SynthDef(\granularPlayer, {
    	|out=0, bufnum=0, dens=28, dur=0.65, randAmt=0.0, lpFreq=4500, pos=0.5, amp=0.48,
    	reverbMix=0.60, reverbRoom=0.93, reverbDamp=0.28, dryAmp=0,
    	energy=0.5, contrast=0.5, edgeDensity=0.3,
    	brightQ1=0.5, brightQ2=0.5, brightQ3=0.5, brightQ4=0.5,
    	saturation=0.5, colorWarmth=0.5|
    	var trig, posFrames, rate, pan, grains, dry, sig;
    	var densNow, durNow, randNow, lpNow, panBias;
    	var pitchDrift, brightTB, pitchCenter, rSpread;
    	var grainAmp, durRand;

    	// A: edge_density nudges density; hard cap at 40 so grains stay distinct
    	densNow = (dens * (0.65 + (edgeDensity.clip(0, 1) * 0.55))).clip(2, 40);
    	// B: contrast shortens grains (durRand applied after trig is defined below)
    	durNow = (dur * (1.0 - (contrast.clip(0, 1) * 0.38))).clip(0.03, 0.90);
    	// C: pan scatter only — kept subtle so grains don't blur into noise
    	randNow = (randAmt + (contrast.clip(0, 1) * 0.18) + (edgeDensity.clip(0, 1) * 0.12)).clip(0.0, 1.0);
    	brightTB = (((brightQ1 + brightQ2) - (brightQ3 + brightQ4)) * 0.5).clip(-1, 1);
    	lpNow = (lpFreq + (brightTB * 800)).clip(80, 12000);
    	panBias = ((((brightQ2 + brightQ4) - (brightQ1 + brightQ3)) * 0.5).clip(-1, 1) * 0.55).lag(3.0);

    	trig = Dust.ar(densNow * (0.96 + LFNoise1.kr(0.035).range(0, 0.06)));
    	durRand = TRand.ar(0.96, 1.04, trig);
    	durNow = (durNow * durRand).clip(0.06, 0.90);
    	// position drifts very slowly — long memory, no per-grain jump
    	posFrames = (
    		pos.clip(0, 1)
    		+ LFNoise1.kr(0.07).range(-0.20, 0.20)
    	).clip(0.0, 1.0);
    	// shimmer: three slow detuned LFNoise1 — smoother, longer cycle
    	pitchCenter = 1.018 + ((colorWarmth.clip(0, 1) - 0.5) * 0.08);
    	rSpread = 0.028 + (saturation.clip(0, 1) * 0.06);
    	pitchDrift = (
    		LFNoise1.kr(0.08).range(pitchCenter - rSpread, pitchCenter + rSpread)
    		+ LFNoise1.kr(0.13).range(pitchCenter - rSpread * 0.6, pitchCenter + rSpread * 0.6)
    		+ LFNoise1.kr(0.06).range(pitchCenter - rSpread * 0.4, pitchCenter + rSpread * 0.4)
    	) / 3.0;
    	rate = pitchDrift;
    	pan = ((TRand.ar(-1.0, 1.0, trig) * randNow * 0.4)
    		+ (LFNoise1.kr(0.06).range(-1.0, 1.0) * 0.18)
    		+ panBias).clip(-1.0, 1.0);
    	// slow kr breath — not per-grain, so no stutter
    	grainAmp = LFNoise1.kr(0.22).range(0.82, 1.0);
    	grains = GrainBuf.ar(2, trig, durNow, bufnum, rate, posFrames, 2, pan, -1, 512) * grainAmp;
    	grains = LeakDC.ar(grains);
    	grains = LPF.ar(grains, lpNow);
    	grains = HPF.ar(grains, 28);
    	dry = Pan2.ar(PlayBuf.ar(1, bufnum, BufRateScale.kr(bufnum), loop: 1), 0);
    	sig = (grains * 0.70) + (dry * dryAmp.clip(0, 1));
    	// D: strong CLIP match → drier sound; weak match → diffuse/reverberant
    	sig = FreeVerb2.ar(
    		sig[0], sig[1],
    		mix:  (reverbMix  * (1.0 - (energy.clip(0, 1) * 0.60))).clip(0, 1),
    		room: reverbRoom.clip(0, 1),
    		damp: reverbDamp.clip(0, 1)
    	);
    	sig = (sig * 1.05).tanh * (amp * (0.42 + (energy.clip(0.0, 1.0) * 0.58)));
    	Out.ar(out, sig);
    }).add;

    // Free every cached buffer except the one now playing. Called only after the
    // new synth has started, so the old synth never reads a freed buffer.
    ~soundscapeFreeStaleBuffers = { |keep_id|
    	~buffers.keys.copy.do { |id|
    		if (id != keep_id) {
    			~buffers[id].free;
    			~buffers.removeAt(id);
    		};
    	};
    };

    ~startGranularWithBuf = { |buf, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth|
    	var g = ~grainBase, oldSynth = ~current[\synth];
    	if (buf.numFrames == 0) {
    		"GranularSoundscape: buffer has 0 frames.".postln;
    	};
    	if (oldSynth.notNil) {
    		oldSynth.set(\amp, 0);
    		oldSynth.free;
    	};
    	~current[\synth] = Synth(\granularPlayer, [
    		\bufnum, buf.bufnum,
    		\dens, g[\dens], \dur, g[\dur], \randAmt, g[\randAmt], \lpFreq, g[\lpFreq], \pos, g[\pos] ? 0.5,
    		\amp, g[\amp].clip(0.05, 0.85),
    		\reverbMix, g[\reverbMix], \reverbRoom, g[\reverbRoom], \reverbDamp, g[\reverbDamp],
    		\dryAmp, g[\dryAmp],
    		\energy, energy, \contrast, contrast, \edgeDensity, edge_density,
    		\brightQ1, bq1, \brightQ2, bq2, \brightQ3, bq3, \brightQ4, bq4,
    		\saturation, sat, \colorWarmth, warmth
    	]);
    	~soundscapeFreeStaleBuffers.(~current[\sample_id]);
    };

    ~startGranular = { |sample_id, path, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth|
    	var buf = ~buffers[sample_id];
    	if (buf.notNil and: { buf.numFrames > 0 }) {
    		~startGranularWithBuf.(buf, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth);
    	} {
    		Buffer.readChannel(s, path, 0, -1, [0], { |b|
    			("GranularSoundscape: loaded frames=" ++ b.numFrames ++ " path=" ++ path).postln;
    			if ((b.numFrames == 0) or: { b.numChannels < 1 }) {
    				"GranularSoundscape: buffer load failed.".postln;
    			} {
    				~buffers[sample_id] = b;
    				~startGranularWithBuf.(b, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth);
    				"GranularSoundscape: started.".postln;
    			};
    		});
    	};
    };

    OSCdef(\soundscapeSelect).free;
    OSCdef(\soundscapeSelect, { |msg|
    	var sample_id = msg[1].asString;
    	var file_path = msg[2].asString;
    	var label = msg[3].asString;
    	var energy = msg[5].asFloat;
    	var contrast = msg[6].asFloat;
    	var edge_density = msg[7].asFloat;
    	var bq1 = msg[8].asFloat, bq2 = msg[9].asFloat, bq3 = msg[10].asFloat, bq4 = msg[11].asFloat;
    	var sat = msg[12].asFloat, warmth = msg[13].asFloat;

    	["Received", sample_id, label, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth].postln;

    	~current[\sample_id] = sample_id;
    	~current[\label] = label;
    	~current[\energy] = energy;
    	~current[\contrast] = contrast;
    	~current[\edge_density] = edge_density;
    	~current[\bright_q1] = bq1;
    	~current[\bright_q2] = bq2;
    	~current[\bright_q3] = bq3;
    	~current[\bright_q4] = bq4;
    	~current[\saturation] = sat;
    	~current[\color_warmth] = warmth;

    	// Old buffer is released inside ~startGranularWithBuf once the new synth is up.
    	~startGranular.(sample_id, file_path, energy, contrast, edge_density, bq1, bq2, bq3, bq4, sat, warmth);
    	~soundscapeSyncOscReadout.();
    }, '/soundscape/select');

    "GranularSoundscape ready.".postln;
    "  ~soundscapeOpenControlGUI.();".postln;
    "  ~soundscapeCloseControlGUI.();".postln;

};

)
