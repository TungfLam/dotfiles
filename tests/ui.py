import io
import base64
import runpy
import subprocess
from unittest.mock import patch

colors = runpy.run_path('lib/palette.py')
for params in [('dark','#1e2029','#cdd6f4','#cba6f7'), ('light','#eff1f5','#4c4f69','#8839ef'),
               ('dark','#454545','#464646','#494949'),('light','#eeeeee','#dddddd','#ffffff')]:
    theme = colors['palette'](*params)
    for fg in ('pink','blue','gold','muted','ink','accent','green','red'):
        for bg in ('base','surface','bar','hover'):
            assert colors['contrast'](theme[fg], theme[bg]) >= 4.5, (fg,bg,theme)

api = runpy.run_path('lib/clipboard.py')
operate = api['operate']
preview = 'Xin chào <b> & $(false)\t123'
lines = [f'{i}\t{preview}' for i in range(1,999)]
lines += ['999\thttps://example.com/', '1000\t[[ binary data 107 KiB png 860x894 ]]']
data = '\n'.join(lines).encode()
with patch('subprocess.run') as cmd:
    cmd.return_value.stdout = data
    items = operate('list')
    assert len(items)==1000 and cmd.call_count==1
    assert items[0]['title']==preview and items[-2]['kind']=='link'
    assert items[-1]['kind']=='image' and items[-1]['key']=='1000'
    assert list(api['entries'](b'')) == []
    for content in (b'\x89PNG\x00\xff', (preview+'\nDòng hai\n').encode()):
        cmd.return_value.stdout=content
        operate('copy','999')
        assert cmd.call_args.args[0]==['wl-copy'] and cmd.call_args.kwargs['input']==content
    operate('delete','1000')
    assert cmd.call_args.args[0]==['cliphist','delete']
    assert cmd.call_args.kwargs['input'].strip()==b'1000'
    cmd.reset_mock()
    try:
        operate('delete','1\n2')
        raise AssertionError('accepted multiple IDs')
    except ValueError:
        assert not cmd.called
    cmd.side_effect=subprocess.CalledProcessError(1,'cliphist')
    try:
        operate('copy','10')
        raise AssertionError('missing clip was copied')
    except subprocess.CalledProcessError:
        assert cmd.call_count==1

try:
    from PIL import Image
except ImportError:
    print('Skipping thumbnail test until python-pillow is installed')
else:
    with patch('subprocess.run') as cmd:
        buf=io.BytesIO()
        Image.new('RGB',(860,894),'purple').save(buf,'PNG')
        cmd.return_value.stdout=buf.getvalue()
        png=base64.b64decode(operate('thumb','1000').split(',')[1])
        with Image.open(io.BytesIO(png)) as thumb:
            assert thumb.width<=144 and thumb.height<=96
