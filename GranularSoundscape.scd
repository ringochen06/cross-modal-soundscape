s.boot;
s.options.outDevice = "External Headphones";
//s.options.outDevice = 2;
//s.options.outDevice = "Built-in Output";
//s.options.outDevice = "24Ao";
s.options.numOutputBusChannels = 2;
s.options.sampleRate = 44100;
s.meter;
s.options.numInputBusChannels = 0;
s.reboot;

(
// Run server config (above) first, then this block. Listens on /soundscape/select.

s.waitForBoot {

    // Presets: index matches Python preset_index. dens, dur, randAmt, filters.
    ~presets = [
    	(dens: 14, dur: 0.22, randAmt: 0.15, lpFreq: 5500, hpFreq: 180),   // 0 forest
    	(dens: 22, dur: 0.28, randAmt: 0.22, lpFreq: 8000, hpFreq: 120),   // 1 ocean
    	(dens: 32, dur: 0.12, randAmt: 0.28, lpFreq: 9000, hpFreq: 350),   // 2 city
    	(dens: 38, dur: 0.1, randAmt: 0.35, lpFreq: 8500, hpFreq: 400),    // 3 industrial
    	(dens: 10, dur: 0.26, randAmt: 0.2, lpFreq: 6500, hpFreq: 120),    // 4 desert
    	(dens: 16, dur: 0.2, randAmt: 0.18, lpFreq: 6500, hpFreq: 180),   // 5 mountain
    	(dens: 12, dur: 0.24, randAmt: 0.25, lpFreq: 5000, hpFreq: 60)      // 6 night
    ];

    ~buffers = IdentityDictionary.new;
    ~current = (sample_id: nil, label: nil, preset_index: 0, energy: 0.5, synth: nil);

    SynthDef(\granularPlayer, {
    	|out=0, bufnum=0, dens=30, dur=0.1, randAmt=0.3, amp=0.2, lpFreq=10000, hpFreq=100, energy=0.5|
    	var trig, pos, rate, sig;
    	var bufDur = BufDur.kr(bufnum);

    	trig = Dust2.kr(dens * (0.7 + LFNoise1.kr(0.1).range(0, 0.6)));
    	pos = LFNoise1.kr(0.15).range(0.1 * bufDur, 0.9 * bufDur);
    	rate = TRand.kr(0.96, 1.04, trig);

    	sig = TGrains.ar(2, trig, bufnum, rate, pos, dur, TRand.kr(-1.0, 1.0, trig) * randAmt, 0.85);
    	sig = LPF.ar(sig, lpFreq);
    	sig = HPF.ar(sig, hpFreq);
    	sig = FreeVerb2.ar(sig[0], sig[1], mix: 0.35, room: 0.6, damp: 0.4);
    	sig = (sig * 1.2).tanh * (amp * (0.35 + (energy.clip(0.0, 1.0) * 0.65)));

    	Out.ar(out, sig);
    }).add;

    ~startGranularWithBuf = { |buf, preset_index, energy|
    	var safeIndex = preset_index.clip(0, ~presets.size - 1);
    	var preset = ~presets[safeIndex];
    	var oldSynth = ~current[\synth];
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
    		\amp, 0.4
    	]);
    };

    ~startGranular = { |sample_id, path, preset_index, energy|
    	var buf = ~buffers[sample_id];
    	if (buf.notNil and: { buf.numFrames > 0 }) {
    		~startGranularWithBuf.(buf, preset_index, energy);
    	} {
    		Buffer.readChannel(s, path, channels: [0], action: { |b|
    			~buffers[sample_id] = b;
    			~startGranularWithBuf.(b, preset_index, energy);
    		});
    	};
    };

    OSCdef(\soundscapeSelect, { |msg|
    	var sample_id = msg[1].asString;
    	var file_path = msg[2].asString;
    	var label = msg[3].asString;
    	var preset_index = msg[4].asInteger;
    	var energy = msg[5].asFloat;
    	var old_id = ~current[\sample_id];

    	["Received selection", sample_id, file_path, label, preset_index, energy].postln;

    	~current[\sample_id] = sample_id;
    	~current[\label] = label;
    	~current[\preset_index] = preset_index;
    	~current[\energy] = energy;

    	~startGranular.(sample_id, file_path, preset_index, energy);

    	if (old_id.notNil and: { old_id != sample_id } and: { ~buffers[old_id].notNil }) {
    		~buffers[old_id].free;
    		~buffers.removeAt(old_id);
    	};
    }, '/soundscape/select');

    "GranularSoundscape ready.".postln;

};

)
