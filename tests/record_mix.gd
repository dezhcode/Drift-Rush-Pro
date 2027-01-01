extends "movie.gd"
# Run the same 60 Hz replay as movie.gd, using the audio sample clock.
# This works on a headless build without opening a display or saving frames.
var capture=AudioEffectCapture.new()
var pcm=PackedVector2Array()
var rate=0
var cache=[]
var ended=false

func go():
    for i in 10:cache.append(load("res://art/valley%d.png"%i))
    super.go()
    Engine.max_fps=240
    capture.buffer_length=1.
    AudioServer.add_bus_effect(0,capture)
    rate=int(AudioServer.get_mix_rate())

func _process(_dt):
    if not rate or ended:return ended
    var count=capture.get_frames_available()
    if not count:return false
    pcm.append_array(capture.get_buffer(count))
    while tick*rate<pcm.size()*60:
        if super._process(_dt):
            ended=true
            break
    if not ended:return false
    pcm.resize(roundi(tick*rate/60.))
    var samples=PackedByteArray()
    samples.resize(pcm.size()*4)
    var peak=0.
    for i in pcm.size():
        var v=pcm[i]
        peak=maxf(peak,maxf(absf(v.x),absf(v.y)))
        samples.encode_s16(i*4,roundi(clampf(v.x,-1.,1.)*32767.))
        samples.encode_s16(i*4+2,roundi(clampf(v.y,-1.,1.)*32767.))
    var wav=AudioStreamWAV.new()
    wav.stereo=true
    wav.mix_rate=rate
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    wav.data=samples
    var path=OS.get_environment("RUSH_MIX")
    if path.is_empty():path="user://mix.wav"
    if wav.save_to_wav(path)!=OK or capture.get_discarded_frames()>0 or peak>=1. or peak<.01:
        push_error("Unexpected sample range, lost samples or output error")
        quit(1)
    else:
        print("Recorded ",wav.get_length(),"s, peak ",peak)
        quit()
    return false
