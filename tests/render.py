"""Exercise the real Qt Quick layouts with a synthetic compositor and devices."""
from pathlib import Path
import os
import json
import re
import shutil
import subprocess
import sys
import tempfile

out = Path(sys.argv[1] if len(sys.argv)>1 else "previews").resolve()
out.mkdir(parents=True, exist_ok=True)
qml = shutil.which("qml6") or "/usr/lib/qt6/bin/qml"
with tempfile.TemporaryDirectory() as temp:
    folder = Path(temp)
    fixtures = json.loads(subprocess.check_output(["scripts/desk","walls","list"],env=dict(os.environ,HOME=temp)))
    shutil.copy("tests/LockPreview.qml",folder)
    from types import SimpleNamespace
    import runpy
    # Sample 23:58:08 in the same 80x24 PTY cell grid as tty-clock.
    faces = {"2":"71747","3":"71717","5":"74717","8":"75757","0":"75557"}
    rows=[]
    for y in range(5):
        line=" ".join("".join(("██" if int(faces[ch][y]) & bit else "  ") for bit in (4,2,1))
                      if ch!=":" else (" ██ " if y in (1,3) else "    ") for ch in "23:58:08")
        rows.append([SimpleNamespace(bg="magenta" if ch=="█" else "default") for ch in line.ljust(80)])
    screen=SimpleNamespace(buffer=rows+[[SimpleNamespace(bg="default")]*80]*19)
    cfg=Path("config/hypr/hyprlock.conf").read_text()
    sys.path.insert(0,"lib")
    from palette import average, palette
    image=next(Path("assets/wallpapers").glob("gargantua*")).resolve()
    accent=palette("dark","#171821","#ffffff","#cba6f7",average(image))["accent"]
    clock=runpy.run_path("lib/clock.py")
    clock["paint"](clock["digits"](screen),folder/"clock.png",accent)
    lock=dict(imagePath=image.as_uri(),clockPath=(folder/"clock.png").as_uri(),accent=accent)
    greeter=Path("sddm/Main.qml").read_text().replace("file:///var/lib/hybrid-sddm/background.jpg",lock["imagePath"])
    greeter=greeter.replace('config.stringValue("Accent")',json.dumps(accent[1:])).replace("target:sddm","target:null;ignoreUnknownSignals:true")
    greeter=greeter.replace('config.stringValue("Mean")',json.dumps(average(image)[1:]))
    for model,label in [("userModel","core"),("sessionModel","Hyprland")]:
        greeter=greeter.replace(model+".lastIndex","0").replace("model:"+model,'model:[{name:"'+label+'"}]')
    (folder/"Sddm.qml").write_text(greeter.replace("sddm.canReboot","true").replace("sddm.canPowerOff","true"))
    for path in Path("config/quickshell").glob("*/*.qml"):
        if path.parent.name == "services":
            continue
        src = re.sub(r'^import (Quickshell.*|"../components")|^    (anchors \{[^}]*\}|(exclusionMode:|WlrLayershell).*)',
                     '',path.read_text(),flags=re.M)
        src = (src.replace('PanelWindow {','Rectangle { anchors.fill:parent')
               .replace('ShellRoot {','Item { anchors.fill:parent')
               .replace('PopupFrame {','PopupFrame { anchors.fill:parent')
               .replace('Quickshell.env("HOME")','"home"')
               .replace('target: Hyprland','target:null;ignoreUnknownSignals:true')
               .replace('ToplevelManager.toplevels.values','[]')
               .replace('Quickshell.iconPath(client.app, true) || Quickshell.iconPath(client.app.toLowerCase(), true)',
                        'client.app ? "file:///usr/share/icons/Papirus/48x48/apps/"+(client.app==="Alacritty"?client.app:client.app.toLowerCase())+".svg" : ""' if Path("/usr/share/icons/Papirus/48x48/apps/Alacritty.svg").exists() else '""'))
        if path.name=="Capture.qml":
            src=src.replace("Scope {","Item { anchors.fill:parent").replace("Variants {","Repeater {").replace("Quickshell.screens","[{x:0,y:0}]")
            src=re.sub(r"^ +(?:screen:|WlrLayershell|exclusionMode:|onBackingWindowVisibleChanged:).*","",src,flags=re.M)
            src=re.sub(r"            anchors \{[^}]*\}","",src)
            src=src.replace("id: overlay","id: overlay; readonly property bool backingWindowVisible: visible; onBackingWindowVisibleChanged: controller.mappedChangedBy(visible?1:-1)")
        (folder/path.name).write_text(src)
    (folder/"Process.qml").write_text("""import QtQuick
QtObject { property var command;property bool running;property QtObject stdout;signal exited(int code,int status) }""")
    (folder/"StdioCollector.qml").write_text("""import QtQuick
QtObject { signal streamFinished(); property string text }""")
    (folder/"ScreencopyView.qml").write_text("""import QtQuick
Item { property var captureSource;property bool live;property bool hasContent:false }""")
    (folder/"Test.qml").write_text('''import QtQuick
Window {
    id:win
    property var args: Qt.application.arguments.slice(-3)
    width:Number(args[1]);height:Number(args[2]);visible:true
    color:"#161621"
    property var frame
    property var fixture:({
        stats:{host:"Vostro",profile:"balanced",dark:true,level:84,dynamic:true},profileNames:{balanced:"Balanced"},
        volume:42, muted:false,bt:true,wifi:true,ssid:{name:"Studio 5G"},battery:{isPresent:true,percentage:.89},
        message:"",passwordNetwork:args[0]==="Password"?{}:null,networks:[{name:"Studio 5G",active:true},{name:"Home"},{name:"Guest"},{name:"Workshop"},{name:"Studio"}],
        paired:[{name:"Headphones"}],outputs:[{name:"Speakers"}],profiles:[{name:"Balanced"}],resetNetwork:()=>{}
    })
    Loader {
        id:ld
        anchors.fill:parent
        Component.onCompleted:{
            if (args[0]==="LockPreview") setSource("LockPreview.qml",LOCK_FIXTURE)
            else if (args[0]==="Capture") setSource("Capture.qml")
            else if (args[0]==="Sddm") setSource("Sddm.qml")
            else if (args[0]==="Wallpapers") setSource("Wallpapers.qml",{items:WALL_FIXTURE})
            else if (args[0]==="Overview") setSource("Overview.qml")
            else if (args[0]==="Clipboard") setSource("Clipboard.qml")
            else setSource("Control.qml",{system:win.fixture})
        }
        onLoaded:{
            if (args[0]==="Capture") {
                for(let i=0;i<50;i++){
                    item.open(String(Date.now()+1200))
                    if(item.state!=="ready") {Qt.exit(14);return}
                    item.cancel()
                }
                item.open(String(Date.now()+1200))
                win.frame=item
            } else if (["Sddm","LockPreview"].includes(args[0])) win.frame=item
            else if (args[0]==="Overview") {
                item.toggle()
                const windows=["Alacritty","Firefox","Thunar","Alacritty","Code"].map((app,i)=>({
                    app:app,title:"Test",id:"0x"+i,ws:i===4?2:1,hidden:i===3,
                    at:[(i%2)*760,Math.floor(i/2)*456],size:[750,440],monitor:1
                }))
                item.acceptSnapshot({windows:windows,current:1,workspaces:[1,2,3,4],nextId:5,
                    monitors:[{id:1,x:0,y:0,width:1520,height:912,scale:1}]})
                item.step(1)
                if (item.selected!==2 || item.clients.length!==1) Qt.exit(3)
                item.step(-1)
                if (item.clients.length!==4) Qt.exit(4)
                win.frame=item
            } else if (args[0]==="Clipboard") {
                const popup=item
                for(let i=0;i<30;i++){
                    popup.toggle()
                    if(popup.shown!==(i%2===0)) {Qt.exit(10);return}
                }
                popup.toggle()
                popup.entries=[
                    {title:"hyprctl configerrors",detail:"Text",key:"p2",pinned:true,kind:"text"},
                    {title:"https://quickshell.org/docs/",detail:"Link",key:"p1",pinned:true,kind:"link"},
                    {title:"./tests/check.sh && ./install.sh --apply",detail:"Text",key:"3",pinned:false,kind:"text"},
                    {title:"hyprctl monitors",detail:"Text",key:"1",pinned:false,kind:"text"}]
                const original=popup.entries
                popup.entries=[Object.assign({},original[2],{key:"p3",origin:"3",pinned:true}),original[0],original[1]]
                popup.entries=original
                popup.act("clear","all")
                if(popup.confirmKey!=="all") {Qt.exit(15);return}
                popup.confirmKey=""
                win.frame=popup.body
            } else {
                item.toggle()

                if (args[0]==="Wifi" || args[0]==="Password") item.expand("wifi")
                win.frame=item.body
            }
        }
    }
    Timer {
        interval:470;running:true
        onTriggered: {
            if (!frame || frame.y<0 || frame.y+frame.height>win.height || frame.width>win.width) {Qt.exit(2);return}
            if(args[0]==="LockPreview" && !frame.fits()){Qt.exit(9);return}
            frame.grabToImage(function(r){
                if (!r.saveToFile(args[0]+args[1]+".png")) { Qt.exit(5);return }
                if (args[0]==="Overview") {
                    ld.item.dragTo(ld.item.clients[3],Qt.point(1,1))
                    if (ld.item.destination!==0) {Qt.exit(8);return}
                    ld.item.drop()
                    ld.item.dragTo(ld.item.clients[3],Qt.point(win.width/2,win.height*.12))
                    if (ld.item.destination!==3) {Qt.exit(6);return}
                    ld.item.drop()
                    ld.item.closeView()
                } else if (args[0]!=="Capture" && args[0]!=="Sddm" && args[0]!=="Clipboard" && args[0]!=="LockPreview") {
                    ld.item.toggle()
                    if (ld.item.shown) {Qt.exit(7);return}
                }
                Qt.quit()
            })
        }
    }
}'''.replace('LOCK_FIXTURE',json.dumps(lock)).replace('WALL_FIXTURE',json.dumps(fixtures['items'])))
    env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
             QT_LOGGING_RULES="*.warning=true;*.critical=true")
    for width,height in [(1366,768),(1920,1080),(2560,1440)]:
        for name in ["LockPreview","Sddm","Capture","Wallpapers","Control","Wifi","Password","Clipboard","Overview"]:
            proc = subprocess.run([qml,"Test.qml","--",name,str(width),str(height)],env=env,
                                  cwd=temp,timeout=5,capture_output=True,text=True)
            if proc.returncode or ".qml:" in proc.stderr:
                sys.exit(f"{name} {width} ({proc.returncode}) {proc.stderr[:1500]}")
            if width==1366 and name!="Password":
                shutil.copy(folder/f"{name}{width}.png",out/f"{name}.png")
            print(name,width,"OK")
