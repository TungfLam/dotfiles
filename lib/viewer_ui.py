"""Small GTK viewers. Only playback windows initialize GStreamer."""
import json
from pathlib import Path
import re
import waveform

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib, Gio, GdkPixbuf, Pango


def button(icon, hint, action):
    widget = Gtk.Button()
    widget.add(Gtk.Image.new_from_icon_name(icon+"-symbolic", Gtk.IconSize.LARGE_TOOLBAR))
    widget.set_tooltip_text(hint)
    widget.connect("clicked", lambda *_: action())
    return widget


def row(*children):
    box = Gtk.Box(spacing=8)
    for widget in children:
        box.add(widget)
    return box


def timestamp(seconds):
    hours, rest = divmod(int(seconds),3600)
    return (f"{hours}:" if hours else "") + f"{rest//60:02}:{rest%60:02}"


class Viewer(Gtk.Window):
    def __init__(self, kind):
        super().__init__()
        self.kind = kind
        self.player = self.pix = None
        self.full = False
        self.controls = self.analysis = self.wave = None
        self.set_default_size(*((760,320) if kind=="audio" else (900,580)))
        self.set_decorated(False)
        visual = self.get_screen().get_rgba_visual()
        if visual:
            self.set_visual(visual)
        self.css = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_screen(self.get_screen(),self.css,800)
        self.theme = Path.home()/".cache/hybrid/theme.json"
        self.refresh()
        self.watcher = Gio.File.new_for_path(str(self.theme)).monitor_file(Gio.FileMonitorFlags.NONE,None)
        self.watcher.connect("changed",self.refresh)
        self.box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=8)
        self.add(self.box)
        self.message = Gtk.Label()
        self.message.set_no_show_all(True)
        self.box.add(self.message)
        if kind=="image":
            self.zoom = 1
            self.canvas = Gtk.DrawingArea()
            self.canvas.connect("draw",self.draw_photo)
            self.offset = (0,0)
            self.pan = Gtk.GestureDrag.new(self.canvas)
            self.pan.connect("drag-begin",self.start_pan)
            self.pan.connect("drag-update",self.update_pan)
            self.pan.set_button(1)
            self.canvas.add_events(Gdk.EventMask.SCROLL_MASK | Gdk.EventMask.SMOOTH_SCROLL_MASK)
            self.canvas.connect("scroll-event",self.scroll_photo)
            self.box.pack_start(self.canvas,True,True,0)
        elif kind=="text":
            self.search = Gtk.SearchEntry()
            self.search.set_no_show_all(True)
            self.search.connect("search-changed", self.find, False)
            self.search.connect("activate", self.find, True)
            self.box.add(self.search)
            self.text = Gtk.TextView(editable=False,monospace=True,wrap_mode=Gtk.WrapMode.WORD_CHAR,
                                     left_margin=28,right_margin=28,top_margin=24,bottom_margin=24)
            scroll = Gtk.ScrolledWindow()
            scroll.add(self.text)
            self.box.pack_start(scroll,True,True,0)
        else:
            self.media()
        self.connect("key-press-event",self.key)
        self.connect("destroy",self.shutdown)
        self.show_all()

    def refresh(self,*_):
        try:
            colors = json.loads(self.theme.read_text())
        except (ValueError,OSError):
            colors = {}
        def color(name,default):
            c = colors.get(name,"")
            return c if re.fullmatch("#[a-fA-F0-9]{6}",c) else default
        base,ink = color("base","#1e2029"),color("ink","#e4e6f0")
        accent,surface = color("accent","#cba6f7"),color("surface","#292d39")
        self.ink,self.accent = ink,accent
        if getattr(self, "wave", None):
            self.wave.queue_draw()
        self.css.load_from_data(f"""
        * {{ color:{ink}; transition: background-color 700ms, color 700ms; }}
        window {{background:alpha({base},0.85);font: 14px Inter;}}
        textview, textview text {{background:transparent;font: 15px monospace;}}
        button, entry {{background:{surface};border:0;box-shadow:none;border-radius:9px;padding:8px;}}
        button:hover {{background:mix({surface},{accent},0.28);transition:background-color 140ms;}}
        #play, scale highlight, selection {{background:{accent};color:{base};}}
        #play image {{color:{base};}}
        #title {{font: bold 19px Inter;}}
        #play {{border-radius:24px; min-width:64px; min-height:28px;}}
        #speed {{font-weight:bold; color:{accent};}}
        #timing {{font:12px monospace;}}
        scale trough {{background:alpha({ink},0.16);}}
        """.encode())

    def shutdown(self,*_):
        if self.player:
            self.cancel_scan()
            GLib.source_remove(self.timer)
            if self.wave_tick:
                self.wave.remove_tick_callback(self.wave_tick)
            self.player.set_state(Gst.State.NULL)
        if Gtk.main_level():
            Gtk.main_quit()

    def load(self,path):
        self.message.hide()
        self.set_title(path.name)
        try:
            if self.kind=="text":
                self.text.get_buffer().set_text("")
                with path.open("rb") as f:
                    data = f.read(8*1024*1024+1)
                if len(data)>8*1024*1024:
                    raise ValueError("File exceeds 8 MiB. Open in an editor.")
                self.search.hide()
                self.search.set_text("")
                buf = self.text.get_buffer()
                buf.set_text(data.decode("utf-8-sig",errors="replace").replace("\0","�"))
                buf.place_cursor(buf.get_start_iter())
                self.text.scroll_to_mark(buf.get_insert(),0,True,0,0)
            elif self.kind=="image":
                from PIL import Image, ImageOps
                self.pix = None
                with Image.open(path) as src:
                    if src.width*src.height>50000000:
                        raise ValueError("Image exceeds 50 megapixels.")
                    src.thumbnail((4096,4096))
                    img = ImageOps.exif_transpose(src).convert("RGBA")
                    self.pix = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(img.tobytes()),
                        GdkPixbuf.Colorspace.RGB,True,8,img.width,img.height,img.width*4)
                self.zoom = 1
                self.offset = (0,0)
                self.canvas.queue_draw()
            else:
                self.player.set_state(Gst.State.NULL)
                self.title_label.set_text(path.stem)
                self.title_label.set_tooltip_text(path.name)
                self.cancel_scan()
                self.duration = self.position = 0
                self.rate = 1.0
                self.speed.set_label("× 1.0")
                self.levels = bytearray()
                self.wave.queue_draw()
                try:
                    self.analysis = waveform.scan(path,self.scanned)
                except OSError:
                    pass  # Still allow playback and seeking without FFmpeg.
                self.player.props.uri = path.as_uri()
                self.player.set_state(Gst.State.PLAYING)
        except (OSError, ValueError, GLib.Error) as exc:
            self.error(str(exc))

    def error(self,msg):
        if self.kind=="image":
            self.canvas.queue_draw()
        self.message.set_text(msg)
        self.message.set_line_wrap(True)
        self.message.show()

    def find(self,entry,again):
        buf = self.text.get_buffer()
        start = buf.get_iter_at_mark(buf.get_insert()) if again else buf.get_start_iter()
        if not entry.get_text():
            return
        for pos in (start,buf.get_start_iter()):
            match = pos.forward_search(entry.get_text(),Gtk.TextSearchFlags.CASE_INSENSITIVE,None)
            if match:
                buf.select_range(match[1],match[0])
                self.text.scroll_to_iter(match[0],.05,True,0,.4)
                return

    def start_pan(self, gesture, x, y):
        self.start = self.offset

    def update_pan(self, gesture, dx, dy):
        self.offset = (self.start[0]+dx,self.start[1]+dy)
        self.canvas.queue_draw()

    def scroll_photo(self,widget,event):
        if event.direction==Gdk.ScrollDirection.SMOOTH:
            delta = event.get_scroll_deltas()[2]
        elif event.direction in (Gdk.ScrollDirection.UP,Gdk.ScrollDirection.DOWN):
            delta = -1 if event.direction==Gdk.ScrollDirection.UP else 1
        else:
            return False
        self.magnify(1.2**max(-3,min(3,-delta)),event.x,event.y)
        return True

    def magnify(self,factor,x=None,y=None):
        before = self.zoom
        self.zoom = max(.25,min(8,before*factor))
        if x is not None:
            dx,dy = x-self.canvas.get_allocated_width()/2,y-self.canvas.get_allocated_height()/2
            ratio = self.zoom/before
            self.offset = (dx+(self.offset[0]-dx)*ratio,dy+(self.offset[1]-dy)*ratio)
        self.canvas.queue_draw()

    def draw_photo(self,widget,ctx):
        if self.pix:
            w,h = widget.get_allocated_width(),widget.get_allocated_height()
            scale = min(w/self.pix.get_width(),h/self.pix.get_height(),1)*self.zoom
            limits = (max(0,(scale*self.pix.get_width()-w)/2),max(0,(scale*self.pix.get_height()-h)/2))
            self.offset = tuple(max(-limit,min(limit,x)) for x,limit in zip(self.offset,limits))
            ctx.translate(w/2+self.offset[0],h/2+self.offset[1])
            ctx.scale(scale,scale)
            Gdk.cairo_set_source_pixbuf(ctx,self.pix,-self.pix.get_width()/2,-self.pix.get_height()/2)
            ctx.paint()

    def media(self):
        global Gst
        gi.require_version("Gst","1.0")
        from gi.repository import Gst
        Gst.init(None)
        self.player = Gst.ElementFactory.make("playbin")
        tempo = Gst.ElementFactory.make("scaletempo")
        if tempo:
            self.player.props.audio_filter = tempo
        bus = self.player.get_bus()
        bus.add_signal_watch()
        bus.connect("message::error",self.play_error)
        bus.connect("message::eos",lambda *_:self.player.set_state(Gst.State.PAUSED))
        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=10)
        content.set_border_width(16)
        self.title_label = Gtk.Label(ellipsize=Pango.EllipsizeMode.MIDDLE,max_width_chars=42)
        if self.kind=="video":
            sink = Gst.ElementFactory.make("gtksink")
            sink.props.ignore_alpha = False
            self.player.props.video_sink = sink
            self.controls = content
            self.box.pack_start(sink.props.widget,True,True,0)
        else:
            self.player.props.flags = int(self.player.props.flags) & ~5  # no video or subtitles
            self.title_label.set_name("title")
        content.add(self.title_label)
        self.wave = Gtk.DrawingArea()
        self.wave.set_size_request(120,100 if self.kind=="audio" else 36)
        self.wave.connect("draw",self.draw_wave)
        self.wave.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON1_MOTION_MASK |
                             Gdk.EventMask.BUTTON_RELEASE_MASK)
        self.wave.connect("button-press-event",self.scrub)
        self.wave.connect("motion-notify-event",self.scrub)
        self.wave.connect("button-release-event",self.scrub)
        self.preview = None
        self.levels = bytearray()
        self.peaks = []
        content.pack_start(self.wave,True,True,0)
        self.elapsed,self.length = Gtk.Label(),Gtk.Label()
        timing = Gtk.Box()
        timing.set_name("timing")
        timing.add(self.elapsed)
        timing.pack_end(self.length,False,False,0)
        content.add(timing)
        self.duration = self.position = 0
        self.rate = 1.0
        self.speed = Gtk.MenuButton(label="× 1.0")
        self.speed.set_name("speed")
        menu = Gtk.Menu()
        for i in range(5,21):
            option = Gtk.MenuItem(label=f"× {i/10:.1f}")
            option.connect("activate",lambda _,v=i/10:self.seek(self.position,v))
            menu.append(option)
        menu.show_all()
        self.speed.set_popup(menu)
        self.play = button("media-playback-pause","Play / Pause · Space",self.toggle)
        self.play.set_name("play")
        volume = Gtk.VolumeButton()
        volume.set_value(1)
        volume.connect("value-changed",lambda _,v:self.player.set_property("volume",v))
        end = row(volume)
        if self.kind=="video":
            end.add(button("view-fullscreen","Fullscreen · F",self.fullscreen_toggle))
        actions = Gtk.Box()
        actions.add(self.speed)
        actions.set_center_widget(row(self.skip_button(-10),self.play,self.skip_button(10)))
        actions.pack_end(end,False,False,0)
        content.add(actions)
        self.box.pack_start(content,self.kind=="audio",True,0)
        self.wave_tick = None
        self.timer = GLib.timeout_add(100,self.tick)

    def advance_wave(self, widget, clock):
        # Keep pipeline queries off the frame clock. Only repaint if the
        # playhead actually advances on screen, including during fast playback.
        elapsed = max(0, clock.get_frame_time() - self.sample_time) / 1_000_000
        pos = min(self.duration, self.position + elapsed * self.rate)
        if self.preview is None and abs(pos - self.wave_position)*widget.get_allocated_width() >= self.duration*.25:
            self.wave_position = pos
            widget.queue_draw()
        return True

    def skip_button(self,delta):
        btn = Gtk.Button(label="↶ 10" if delta<0 else "10 ↷")
        btn.set_tooltip_text("Back 10s · ←" if delta<0 else "Forward 10s · →")
        btn.connect("clicked",lambda *_:self.seek(self.position+delta))
        return btn

    def cancel_scan(self):
        if self.analysis:
            self.analysis.terminate()
            self.analysis = None
        self.preview = None
        self.peaks = []

    def scanned(self,process,levels):
        if process is self.analysis:
            self.analysis = None
            self.levels = levels
            self.wave.queue_draw()
        return False

    def scrub(self,widget,event):
        if event.type!=Gdk.EventType.MOTION_NOTIFY and event.button!=1:
            return False
        self.preview = min(1,max(0,event.x/max(1,widget.get_allocated_width())))
        if event.type==Gdk.EventType.BUTTON_RELEASE:
            self.seek(self.duration*self.preview)
            self.preview = None
        widget.queue_draw()
        return True

    def draw_wave(self,widget,ctx):
        w,h = widget.get_allocated_width(),widget.get_allocated_height()
        fraction = self.preview if self.preview is not None else getattr(self,"wave_position",self.position)/max(.001,self.duration)
        x = min(w,max(0,w*fraction))
        count = max(1,w//4)
        if self.levels and len(self.peaks)!=count:
            self.peaks = list(waveform.bars(self.levels,count))
        ctx.set_line_width(2)
        for left,right,color,alpha in [(x,w,self.ink,.48),(0,x,self.accent,1)]:
            ctx.save()
            ctx.rectangle(left,0,right-left,h)
            ctx.clip()
            rgba = Gdk.RGBA()
            rgba.parse(color)
            ctx.set_source_rgba(rgba.red,rgba.green,rgba.blue,alpha)
            if self.peaks:
                for i,peak in enumerate(self.peaks):
                    px = round((i+.5)*w/count)
                    dy = max(1,peak*h*.45)
                    ctx.move_to(px,h/2-dy)
                    ctx.line_to(px,h/2+dy)
            else:
                ctx.move_to(0,h/2)
                ctx.line_to(w,h/2)
            ctx.stroke()
            ctx.restore()
        cursor = Gdk.RGBA()
        cursor.parse(self.accent)
        Gdk.cairo_set_source_rgba(ctx,cursor)
        ctx.move_to(x,0)
        ctx.line_to(x,h)
        ctx.stroke()

    def play_error(self,bus,msg):
        self.player.set_state(Gst.State.NULL)
        self.error(msg.parse_error()[0].message)

    def seek(self,seconds,rate=None):
        if self.duration:
            target = min(self.duration,max(0,seconds))
            speed = self.rate if rate is None else rate
            if self.player.seek(speed,Gst.Format.TIME,Gst.SeekFlags.FLUSH|Gst.SeekFlags.ACCURATE,
                                Gst.SeekType.SET,int(target*Gst.SECOND),Gst.SeekType.NONE,-1):
                self.rate = speed
                self.position = self.wave_position = target
                self.sample_time = GLib.get_monotonic_time()
                self.speed.set_label(f"× {speed:.1f}")
                self.wave.queue_draw()
        return True

    def playing(self):
        return self.player.get_state(0).state==Gst.State.PLAYING

    def toggle(self):
        if self.playing():
            self.player.set_state(Gst.State.PAUSED)
        else:
            if self.duration and self.position>=self.duration-.2:
                self.seek(0)
            self.player.set_state(Gst.State.PLAYING)

    def tick(self):
        previous = self.position,self.duration
        self.duration = max(0,self.player.query_duration(Gst.Format.TIME)[1]/Gst.SECOND)
        self.position = max(0,self.player.query_position(Gst.Format.TIME)[1]/Gst.SECOND)
        self.sample_time = GLib.get_monotonic_time()
        playing = self.playing()
        if playing and self.duration and self.wave.get_mapped():
            if not self.wave_tick:
                self.wave_position = self.position
                self.wave_tick = self.wave.add_tick_callback(self.advance_wave)
        else:
            if self.wave_tick:
                self.wave.remove_tick_callback(self.wave_tick)
                self.wave_tick = None
            self.wave_position = self.position
            if previous != (self.position,self.duration):
                self.wave.queue_draw()
        self.elapsed.set_text(timestamp(self.position if self.preview is None else self.duration*self.preview))
        self.length.set_text(timestamp(self.duration))
        icon = "pause" if playing else "start"
        name = "media-playback-"+icon+"-symbolic"
        if self.play.get_child().props.icon_name != name:
            self.play.get_child().set_from_icon_name(name,Gtk.IconSize.LARGE_TOOLBAR)
        return True

    def fullscreen_toggle(self):
        self.full = not self.full
        if self.controls:
            self.controls.set_visible(not self.full)
        if self.full:
            self.fullscreen()
        else:
            self.unfullscreen()

    def key(self,_,event):
        key = Gdk.keyval_name(event.keyval)
        if key=="Escape":
            if self.full:
                self.fullscreen_toggle()
            elif self.kind=="text" and self.search.get_visible():
                self.search.hide()
                self.text.grab_focus()
            else:
                self.close()
        elif self.kind=="text":
            if key=="f" and event.state & Gdk.ModifierType.CONTROL_MASK:
                self.search.show()
                self.search.grab_focus()
            else:
                return False
        elif key=="f":
            self.fullscreen_toggle()
        elif self.player and key=="space":
            self.toggle()
        elif self.player and key in ("Left","Right"):
            self.seek(self.position+(10 if key=="Right" else -10))
        elif self.kind=="image" and key in ("plus","equal","minus","0"):
            if key=="0":
                self.offset = (0,0)
            self.magnify(1/self.zoom if key=="0" else 1/1.2 if key=="minus" else 1.2)
        else:
            return False
        return True
