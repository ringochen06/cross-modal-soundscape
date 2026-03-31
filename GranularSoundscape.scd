s.boot;
// Output: if you get OSC logs but no sound, this is often the cause.
// Run in SC: ServerOptions.outDevices;  then set an exact name, or use built-in:
s.options.outDevice = "Built-in Output";
s.options.numOutputBusChannels = 2;
s.options.sampleRate = 44100;
s.meter;
s.options.numInputBusChannels = 0;
s.reboot;

(
s.waitForBoot {
    s.freeAll;
    Buffer.freeAll(s);

    // More airy/ambient cloud: softer dry bed, wider drift, gentler random motion.
    // One-click A/B: true = TGrains, false = GrainBuf.
    ~useTGrains = true;
    ~presets = [
    	(dens: 24, dur: 0.11, randAmt: 0.16, lpFreq: 2400, hpFreq: 36),    // 0 forest
    	(dens: 30, dur: 0.13, randAmt: 0.17, lpFreq: 2500, hpFreq: 32),    // 1 ocean
    	(dens: 26, dur: 0.10, randAmt: 0.18, lpFreq: 2600, hpFreq: 52),    // 2 city
    	(dens: 22, dur: 0.095, randAmt: 0.18, lpFreq: 2550, hpFreq: 80),   // 3 industrial
    	(dens: 18, dur: 0.12, randAmt: 0.15, lpFreq: 2250, hpFreq: 32),    // 4 desert
    	(dens: 24, dur: 0.11, randAmt: 0.16, lpFreq: 2400, hpFreq: 40),    // 5 mountain
    	(dens: 20, dur: 0.125, randAmt: 0.15, lpFreq: 2100, hpFreq: 26)    // 6 night
    ];

    ~buffers = IdentityDictionary.new;
    ~current = (
    	sample_id: nil,
    	label: nil,
    	preset_index: 0,
    	energy: 0.5,
    	contrast: 0.5,
    	edge_density: 0.3,
    	bright_q1: 0.5,
    	bright_q2: 0.5,
    	bright_q3: 0.5,
    	bright_q4: 0.5,
    	synth: nil
    );
    SynthDef(\granularPlayer, {
    	|out=0, bufnum=0, dens=30, dur=0.1, randAmt=0.3, amp=0.2, lpFreq=10000, hpFreq=100, energy=0.5,
    	contrast=0.5, edgeDensity=0.3, brightQ1=0.5, brightQ2=0.5, brightQ3=0.5, brightQ4=0.5, useTGrains=1|
    var trig, posFrames, posSec, rate, pan, grains, grainsBuf, grainsT, dry, sig, densNow, durNow, randNow, lpNow, lpSoft, panBias;
    	var nFrames = BufFrames.kr(bufnum);
    	var masterLp1 = 4200;
    	var masterLp2 = 3200;
    	var cloudCenter, posJitter;
    var pitchDrift, pitchMacro, brightTB;

    	// Stronger OpenCV coupling: edge density drives cloud activity more clearly.
    	densNow = (dens * (0.88 + (edgeDensity.clip(0, 1) * 0.34))).clip(10, 46);
    	// Contrast now has clearer effect on grain length.
    	durNow = (dur * (1.08 - (contrast.clip(0, 1) * 0.18)));
    	// Longer grains for smoother cloud texture.
    	durNow = (LFNoise1.kr(0.16).range(0.88, 1.20) * durNow).clip(0.10, 0.18);
    	randNow = (randAmt + (edgeDensity.clip(0, 1) * 0.10)).clip(0.10, 0.42);
    	lpNow = (lpFreq * (0.88 + (contrast.clip(0, 1) * 0.34))).clip(900, 4200);
    	lpSoft = (lpNow * 0.55 + 400).clip(800, 2000);
    	panBias = ((((brightQ2 + brightQ4) - (brightQ1 + brightQ3)) * 0.5).clip(-1, 1) * 0.42).lag(1.2);
    	brightTB = (((brightQ1 + brightQ2) - (brightQ3 + brightQ4)) * 0.5).clip(-1, 1);

    	trig = Dust.ar(densNow * (0.96 + LFNoise1.kr(0.035).range(0, 0.06)));
    	// “Moving center + small jitter” cloud: slow sinusoidal center with per-grain offsets.
    	cloudCenter = SinOsc.kr(0.012).range(nFrames * 0.22, nFrames * 0.78);
    	posJitter = TRand.ar(-0.05, 0.05, trig) * nFrames;
    	posFrames = (cloudCenter + posJitter).clip(0, nFrames - 2);
    	posSec = posFrames / BufSampleRate.kr(bufnum);
    // Layered pitch motion: per-grain random + medium drift + very slow macro transposition.
    pitchDrift = 1 + LFNoise1.kr(0.18).range(-0.08, 0.08);
    // Bright top-vs-bottom also biases macro pitch (image composition becomes more audible).
    pitchMacro = (LFNoise1.kr(0.028).range(-2.5, 2.5) + (brightTB * 3.0)).midiratio;
    rate = TRand.ar(0.86, 1.18, trig) * pitchDrift * pitchMacro;
    	pan = ((TRand.ar(-1.0, 1.0, trig) * randNow * 0.65)
    		+ (LFNoise1.kr(1.0).range(-1.0, 1.0) * 0.35)
    		+ panBias).clip(-1.0, 1.0);
    	// A/B granular engines (same modulation path): GrainBuf vs TGrains.
    	grainsBuf = GrainBuf.ar(2, trig, durNow, bufnum, rate, posFrames, pan, -2, 512);
    	grainsT = TGrains.ar(2, trig, bufnum, rate, posSec, durNow, pan, 0.9, 4);
    	grains = SelectX.ar(useTGrains.clip(0, 1), [grainsBuf, grainsT]);

    	grains = LeakDC.ar(grains);
    	grains = BLowPass4.ar(grains, 3600, 0.55);
    	grains = LPF.ar(grains, lpNow);
    	grains = LPF.ar(grains, lpSoft);
    	grains = HPF.ar(grains, 28);

    	// Dry = original loop; grains = main body. Keep dry lower to avoid exposing micro-loops/attacks.
    	dry = PlayBuf.ar(1, bufnum, BufRateScale.kr(bufnum), loop: 1);
    	dry = Pan2.ar(dry, 0);

    	sig = (grains * 0.40) + (dry * 0.10);
    	sig = FreeVerb2.ar(sig[0], sig[1], mix: 0.60, room: 0.92, damp: 0.74);
    	// Hard HF cut on the whole output (steep-ish: two LPFs).
    	sig = LPF.ar(sig, masterLp1);
    	sig = LPF.ar(sig, masterLp2);
    	sig = (sig * 1.05).tanh * (amp * (0.42 + (energy.clip(0.0, 1.0) * 0.58)));

    	Out.ar(out, sig);
    }).add;

    ~startGranularWithBuf = { |buf, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4|
    	var safeIndex = preset_index.clip(0, ~presets.size - 1);
    	var preset = ~presets[safeIndex];
    	var oldSynth = ~current[\synth];
    	if (buf.numFrames == 0) {
    		"GranularSoundscape: buffer has 0 frames — file not loaded or unsupported format.".postln;
    	};
    	if (oldSynth.notNil) {
    		oldSynth.set(\amp, 0);
    		oldSynth.free;
    	};
    	~current[\synth] = Synth(\granularPlayer, [
    		\bufnum, buf.bufnum,
    		\dens, preset[\dens],
    		\dur, preset[\dur],
    		\randAmt, preset[\randAmt],
    		\lpFreq, preset[\lpFreq],
    		\hpFreq, preset[\hpFreq],
    		\energy, energy,
    		\contrast, contrast,
    		\edgeDensity, edge_density,
    		\brightQ1, bq1,
    		\brightQ2, bq2,
    		\brightQ3, bq3,
    		\brightQ4, bq4,
    		\useTGrains, if(~useTGrains, 1, 0),
    		\amp, 0.48
    	]);
    };

    ~startGranular = { |sample_id, path, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4|
    	var buf = ~buffers[sample_id];
    	if (buf.notNil and: { buf.numFrames > 0 }) {
    		~startGranularWithBuf.(buf, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4);
    	} {
    		Buffer.read(s, path, action: { |b|
    			("GranularSoundscape: loaded buffer frames=" ++ b.numFrames ++ " sr=" ++ b.sampleRate ++ " chans=" ++ b.numChannels ++ " path=" ++ path).postln;
    			if ((b.numFrames == 0) or: { b.numChannels < 1 }) {
    				"GranularSoundscape: Buffer.read got 0 frames — check path, permissions, and format (use WAV).".postln;
    			} {
    				~buffers[sample_id] = b;
    				~startGranularWithBuf.(b, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4);
    				"GranularSoundscape: granular synth started.".postln;
    			};
    		});
    	};
    };

    OSCdef(\soundscapeSelect, { |msg|
    	var sample_id = msg[1].asString;
    	var file_path = msg[2].asString;
    	var label = msg[3].asString;
    	var preset_index = msg[4].asInteger;
    	var energy = msg[5].asFloat;
    	var contrast = msg[6].asFloat;
    	var edge_density = msg[7].asFloat;
    	var bq1 = msg[8].asFloat;
    	var bq2 = msg[9].asFloat;
    	var bq3 = msg[10].asFloat;
    	var bq4 = msg[11].asFloat;
    	var old_id = ~current[\sample_id];

    	["Received selection", sample_id, file_path, label, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4].postln;

    	~current[\sample_id] = sample_id;
    	~current[\label] = label;
    	~current[\preset_index] = preset_index;
    	~current[\energy] = energy;
    	~current[\contrast] = contrast;
    	~current[\edge_density] = edge_density;
    	~current[\bright_q1] = bq1;
    	~current[\bright_q2] = bq2;
    	~current[\bright_q3] = bq3;
    	~current[\bright_q4] = bq4;

    	~startGranular.(sample_id, file_path, preset_index, energy, contrast, edge_density, bq1, bq2, bq3, bq4);

    	if (old_id.notNil and: { old_id != sample_id } and: { ~buffers[old_id].notNil }) {
    		~buffers[old_id].free;
    		~buffers.removeAt(old_id);
    	};
    }, '/soundscape/select');

    "GranularSoundscape ready.".postln;

};

)
