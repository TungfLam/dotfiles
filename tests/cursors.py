"""Check both cursor formats without opening an X display."""
from pathlib import Path
import ctypes
import struct
import zipfile

theme = Path.home()/".local/share/icons/HybridMist"
xc = theme/"cursors"
assert (xc/"default").resolve()==xc.resolve()/"left_ptr"
assert len(list((theme/"hyprcursors").glob("*.hlc"))) >= 20
lib = ctypes.CDLL("libXcursor.so.1")
lib.XcursorFilenameLoadImages.argtypes = [ctypes.c_char_p,ctypes.c_int]
lib.XcursorFilenameLoadImages.restype = ctypes.c_void_p
lib.XcursorImagesDestroy.argtypes = [ctypes.c_void_p]
for item in xc.iterdir():
    data=item.read_bytes()
    assert data[:4]==b"Xcur"
    frames=struct.unpack_from("<I",data,12)[0]
    assert frames in (5,60)
    images = lib.XcursorFilenameLoadImages(bytes(item),24)
    assert images
    lib.XcursorImagesDestroy(images)
    with zipfile.ZipFile(theme/"hyprcursors"/(item.resolve().name+".hlc")) as archive:
        meta=archive.read("meta.hl").decode()
        assert meta.count("define_size") == frames//5
        assert archive.testzip() is None
        if item.is_symlink():
            assert "define_override = "+item.name+"\n" in meta
