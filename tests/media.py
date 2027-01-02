"""Exercise waveform analysis, Cairo, photo panning and real audio seeks without a display."""
import sys
from pathlib import Path
from types import SimpleNamespace
import tempfile
import wave

import cairo
import gi
gi.require_version("Gst", "1.0")
from gi.repository import Gst, GLib

sys.path.insert(0,"lib")
import viewer_ui as ui
import waveform

Gst.init(None)
ui.Gst = Gst

with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)/"tone & silence.wav"
    with wave.open(str(path),"wb") as audio:
        audio.setparams((1,1,8000,0,"NONE",""))
        tone = bytes([60,196]*4000)
        audio.writeframes(tone*5 + bytes([128])*80000 + tone*5)
    loop = GLib.MainLoop()
    result = []
    def ready(proc, levels):
        result.extend(levels)
        loop.quit()
    GLib.timeout_add_seconds(5,loop.quit)
    process = waveform.scan(path,ready)
    loop.run()
    assert len(result)==200, (process.poll(),len(result))
    bars = list(waveform.bars(result,100))
    assert min(bars[:25])>.5 and max(bars[25:75])==0 and min(bars[75:])>.5
    assert ui.timestamp(7415)=="2:03:35"
    mock = SimpleNamespace(theme=path.parent/"missing", css=ui.Gtk.CssProvider(),
                           player=Gst.ElementFactory.make("playbin"), preview=None,
                           peaks=[],levels=result,position=0,duration=20,rate=1.0,
                           speed=SimpleNamespace(set_label=lambda label:None),
                           wave=SimpleNamespace(queue_draw=lambda:None))
    ui.Viewer.refresh(mock)
    mock.player.props.audio_sink=Gst.ElementFactory.make("fakesink")
    mock.player.props.audio_filter=Gst.ElementFactory.make("scaletempo")
    mock.player.props.uri=path.as_uri()
    mock.player.set_state(Gst.State.PAUSED)
    try:
        for seconds,rate in [(2,.5),(12,None),(2,2.0),(12,1.2)]:
            assert mock.player.get_state(3*Gst.SECOND).state==Gst.State.PAUSED
            ui.Viewer.seek(mock,seconds,rate)
            assert mock.rate==(rate or .5) and mock.position==seconds
            assert mock.player.get_state(3*Gst.SECOND).state==Gst.State.PAUSED
            assert abs(mock.player.query_position(Gst.Format.TIME)[1]/Gst.SECOND-seconds)<.1
    finally:
        mock.player.set_state(Gst.State.NULL)
    mock.canvas = SimpleNamespace(get_allocated_width=lambda:400,get_allocated_height=lambda:100,
                                  queue_draw=lambda:None)
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32,400,100)
    ui.Viewer.draw_wave(mock,mock.canvas,cairo.Context(surface))
    assert len(mock.peaks)==100
    mock.wave_position=mock.position=1
    mock.duration=20
    mock.sample_time=0
    mock.rate=2
    ui.Viewer.advance_wave(mock,mock.canvas,SimpleNamespace(get_frame_time=lambda:8333))
    assert abs(mock.wave_position-1.016666)<.00001
    mock.preview=.3
    ui.Viewer.advance_wave(mock,mock.canvas,SimpleNamespace(get_frame_time=lambda:16666))
    assert abs(mock.wave_position-1.016666)<.00001
    mock.zoom,mock.offset=1,(0,0)
    ui.Viewer.magnify(mock,2,300,50)
    assert mock.offset==(-100,0)
    ui.Viewer.start_pan(mock,None,1,2)
    ui.Viewer.update_pan(mock,None,50,25)
    assert mock.offset==(-50,25)
