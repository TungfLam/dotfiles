"""Small GTK viewers. Only playback windows initialize GStreamer."""
import json
from pathlib import Path
import re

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
    return f"{int(seconds)//60}:{int(seconds)%60:02}"


class Viewer(Gtk.Window):
    def __init__(self, kind):
        super().__init__()
        self.kind = kind
        self.player = self.pix = None
        self.full = False
        self.controls = None
        self.set_default_size(*((490,300) if kind=="audio" else (900,580)))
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
            self.canvas.add_events(Gdk.EventMask.SCROLL_MASK)
            self.canvas.connect("scroll-event",lambda _,e:self.magnify(1.2 if e.direction==Gdk.ScrollDirection.UP else 1/1.2))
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
        self.css.load_from_data(f"""
        * {{ color:{ink}; transition: background-color 700ms, color 700ms; }}
        window {{background:alpha({base},0.85);font: 14px Inter;}}
        textview, textview text {{background:transparent;font: 15px monospace;}}
        button, entry {{background:{surface};border:0;box-shadow:none;border-radius:9px;padding:8px;}}
        button:hover {{background:mix({surface},{accent},0.28);transition:background-color 140ms;}}
        #play, scale highlight, selection {{background:{accent};color:{base};}}
        #play image {{color:{base};}}
        #title {{font: bold 19px Inter;}}
        #art {{color:{accent};}}
        scale trough {{background:alpha({ink},0.16);}}
        """.encode())

    def shutdown(self,*_):
        if self.player:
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

    def magnify(self,factor):
        self.zoom = max(.25,min(8,self.zoom*factor))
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
            art = Gtk.Image.new_from_icon_name("audio-x-generic-symbolic",Gtk.IconSize.DIALOG)
            art.set_pixel_size(66)
            art.set_name("art")
            self.box.pack_start(art,True,True,0)
        content.add(self.title_label)
        self.elapsed,self.length = Gtk.Label(),Gtk.Label()
        self.progress = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL,0,1,.01)
        self.progress.set_draw_value(False)
        self.progress.set_hexpand(True)
        self.progress.connect("change-value",lambda _,op,v:self.seek(v*self.duration))
        self.duration = self.position = 0
        content.add(row(self.elapsed,self.progress,self.length))
        self.play = button("media-playback-pause","Play / Pause · Space",self.toggle)
        self.play.set_name("play")
        volume = Gtk.VolumeButton()
        volume.set_value(1)
        volume.connect("value-changed",lambda _,v:self.player.set_property("volume",v))
        buttons = row(button("media-seek-backward","Back 5s",lambda:self.seek(self.position-5)),
                      self.play,button("media-seek-forward","Forward 5s",lambda:self.seek(self.position+5)),volume)
        if self.kind=="video":
            buttons.add(button("view-fullscreen","Fullscreen · F",self.fullscreen_toggle))
        buttons.set_halign(Gtk.Align.CENTER)
        content.add(buttons)
        self.box.add(content)
        GLib.timeout_add(250,self.tick)

    def play_error(self,bus,msg):
        self.player.set_state(Gst.State.NULL)
        self.error(msg.parse_error()[0].message)

    def seek(self,seconds):
        if self.duration:
            self.player.seek_simple(Gst.Format.TIME,Gst.SeekFlags.FLUSH|Gst.SeekFlags.KEY_UNIT,
                                    int(min(self.duration,max(0,seconds))*Gst.SECOND))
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
        self.duration = max(0,self.player.query_duration(Gst.Format.TIME)[1]/Gst.SECOND)
        self.position = max(0,self.player.query_position(Gst.Format.TIME)[1]/Gst.SECOND)
        self.progress.set_value(self.position/self.duration if self.duration else 0)
        self.elapsed.set_text(timestamp(self.position))
        self.length.set_text(timestamp(self.duration))
        icon = "pause" if self.playing() else "start"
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
            self.seek(self.position+(5 if key=="Right" else -5))
        elif self.kind=="image" and key in ("plus","equal","minus","0"):
            self.magnify(1/self.zoom if key=="0" else 1/1.2 if key=="minus" else 1.2)
        else:
            return False
        return True
