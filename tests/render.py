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
    from PIL import Image
    sys.path.insert(0,"lib")
    from lockscreen import veil
    from palette import average, palette
    image=next(Path("assets/wallpapers").glob("gargantua*")).resolve()
    accent=palette("dark","#171821","#ffffff","#cba6f7",average(image))["accent"]
    veil(image).save(folder/"veil.jpg")
    Image.new("RGB",(64,64),"#808080").save(folder/"flat.png")
    offsets=[int(v) for v in re.findall(r"position = 0, (-?\d+)",Path("config/hypr/hyprlock.conf").read_text())]
    lock=dict(imagePath=(folder/"veil.jpg").as_uri(),offsets=offsets)
    greeter=Path("sddm/Main.qml").read_text().replace("file:///var/lib/hybrid-sddm/background.jpg",lock["imagePath"])
    greeter=greeter.replace('config.stringValue("Accent")',json.dumps(accent[1:])).replace("target:sddm","target:null;ignoreUnknownSignals:true")
    greeter=greeter.replace('config.stringValue("Mean")',json.dumps(average(image)[1:]))
    for model,label in [("userModel","core"),("sessionModel","Hyprland")]:
        greeter=greeter.replace(model+".lastIndex","0").replace("model:"+model,'model:[{name:"'+label+'"}]')
    greeter=greeter.replace('id: root', """id: root
    function checkMenu(){
        if (account!=="core" || sessions.currentIndex!==0) {Qt.exit(38);return}
        options.clicked()
        if (!settings.visible) {Qt.exit(39);return}
        settings.close()
    }""")
    (folder/"Sddm.qml").write_text(greeter.replace("sddm.canReboot","true").replace("sddm.canPowerOff","true"))
    shutil.copy("config/quickshell/drag/Layout.js",folder)
    shutil.copy("config/quickshell/services/Links.js",folder)
    (folder/"qmldir").write_text("singleton ThemeReader 1.0 ThemeReader.qml\n")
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
        src=src.replace('import "../overview"', '')
        if path.name in ("Switcher.qml","PowerMenu.qml","DragPreview.qml"):
            src=src.replace("id: panel","id: panel; property var sent: []").replace("id: menu","id: menu; property var sent: []")
            src=src.replace("Quickshell.execDetached(","sent.push(")
        if path.name=="Overview.qml":
            src=src.replace("id: panel","id: panel; property var sent: []; readonly property var command: moving.command; function complete(code) { moving.running=false; moving.exited(code,0) }")
            src=src.replace("Quickshell.execDetached(","sent.push(")
        if path.name=="Clipboard.qml":
            src=src.replace("id: popup","id: popup; readonly property int cursor: list.currentIndex")
        if path.name=="ThemeReader.qml":
            src=src.split("    FileView {")[0].replace("Singleton {","Item {")+"}\n"
        if path.name in ("DragPreview.qml", "PopupFrame.qml", "Overview.qml"):
            src=re.sub(r"^    mask:.*|^        screen = .*","",src,flags=re.M)
        if path.name=="Capture.qml":
            src=src.replace("Scope {","Item { anchors.fill:parent").replace("Variants {","Repeater {").replace("Quickshell.screens","[{x:0,y:0}]")
            src=re.sub(r"^ +(?:screen:|WlrLayershell|exclusionMode:|onBackingWindowVisibleChanged:).*","",src,flags=re.M)
            src=re.sub(r"            anchors \{[^}]*\}","",src)
            src=src.replace("id: overlay","id: overlay; readonly property bool backingWindowVisible: visible")
            src=src.replace("asynchronous: true","asynchronous: false")
        (folder/path.name).write_text(src)
    (folder/"Process.qml").write_text("""import QtQuick
QtObject { property var command;property bool running;property QtObject stdout;signal exited(int code,int status) }""")
    (folder/"StdioCollector.qml").write_text("""import QtQuick
QtObject { signal streamFinished(); property string text }""")
    (folder/"ScreencopyView.qml").write_text("""import QtQuick
Item { property var captureSource;property bool live;property bool hasContent:false }""")
    (folder/"Test.qml").write_text('''import QtQuick
import "Links.js" as Links
import QtTest
Window {
    TestCase {id:driver;when:false}
    Component.onCompleted:{
        const data={wifi:true,bt:true,ssid:{name:"A&B<123456"},connectedNames:["Old","Headphones"]}
        const wifi=JSON.parse(Links.format("wifi",data,1920))
        if (!wifi.text.endsWith("A&amp;B&lt;123..") || !wifi.tooltip.endsWith("456")) Qt.exit(31)
        if (!JSON.parse(Links.format("bt",data,1920)).text.endsWith("Headpho..")) Qt.exit(32)
        if (JSON.parse(Links.format("bt",data,1366)).text.includes("Head")) Qt.exit(33)
        if (JSON.parse(Links.format("bt",{hasBluetooth:false},1920)).text) Qt.exit(51)
        if (JSON.parse(Links.format("wifi",{hasWifi:false},1920)).text) Qt.exit(52)
        if (!JSON.parse(Links.format("wifi",{hasWifi:false,wired:true,online:true,connectedNames:[]},1920)).tooltip.includes("Ethernet")) Qt.exit(53)
        data.connectedNames=[]
        data.ssid.name="Nha 38 5G"
        if (!JSON.parse(Links.format("wifi",data,1920)).text.endsWith("Nha 38..")) Qt.exit(36)
        if (!JSON.parse(Links.format("bt",data,1920)).text.endsWith("</span>")) Qt.exit(37)
    }
    id:win
    property var args: Qt.application.arguments.slice(-3)
    width:Number(args[1]);height:Number(args[2]);visible:true
    color:"#161621"
    property var frame
    property var fixture:({
        stats:{caffeine:true,host:"Vostro",profile:"balanced",dark:true,level:84,dynamic:true},profileNames:{balanced:"Balanced"},
        volume:42, muted:false,bt:true,wifi:true,ssid:{name:"Studio 5G"},battery:{isPresent:true,percentage:.89},
        message:"",passwordNetwork:args[0]==="Password"?{}:null,networks:[{name:"Studio 5G",active:true},{name:"Home"},{name:"Guest"},{name:"Workshop"},{name:"Studio"}],
        paired:[{name:"Headphones"}],outputs:[{name:"Speakers"}],profiles:[{name:"Balanced"}],resetNetwork:()=>{}
    })
    Timer {
        id:captureCheck
        interval:160
        onTriggered:{
            const item=ld.item,tool=item.owner
            if(!tool || item.state!=="ready") {Qt.exit(14);return}
            tool.mode(2)
            if(tool.box.width!==win.width) Qt.exit(28)
            tool.mode(0)
            tool.bounds(400,400,-10,100)
            if(tool.box.x!==0 || tool.box.height!==300) Qt.exit(29)
            tool.mode(1)
            tool.windowAt(100,100)
            tool.fixed=true
            if(tool.box.width!==750) {console.warn(tool.box,tool.width,tool.height,JSON.stringify(tool.display),JSON.stringify(tool.session.snapshot));Qt.exit(30)}
        }
    }
    Loader {
        id:ld
        anchors.fill:parent
        Component.onCompleted:{
            if (args[0]==="LockPreview") setSource("LockPreview.qml",LOCK_FIXTURE)
            else if (args[0]==="Capture") setSource("Capture.qml")
            else if (args[0]==="Sddm") setSource("Sddm.qml")
            else if (args[0]==="Wallpapers") setSource("Wallpapers.qml",{items:WALL_FIXTURE})
            else if (["DragPreview","PowerMenu","Switcher"].includes(args[0])) setSource(args[0]+".qml")
            else if (args[0]==="Overview") setSource("Overview.qml")
            else if (args[0]==="Clipboard") setSource("Clipboard.qml")
            else if (args[0]==="Desktop") {
                const pc=Object.assign({},win.fixture,{stats:{host:"Desktop",dark:true},wifi:false,bt:false,
                    hasWifi:false,hasBluetooth:false,wired:true,online:true,profiles:[],volume:null,battery:null})
                setSource("Control.qml",{system:pc})
            }
            else setSource("Control.qml",{system:win.fixture})
        }
        onLoaded:{
            if (args[0]==="Capture") {
                const fixture={screens:[{x:0,y:0,image:win.width===1920?"flat.png":PHOTO}],windows:[[85,90,750,450]]}
                for(let i=0;i<50;i++){
                    item.open(String(Date.now()+1200),fixture)
                    if(!item.active) {Qt.exit(35);return}
                    item.cancel()
                }
                item.open(String(Date.now()+1200),fixture)
                captureCheck.start()
                win.frame=item
            } else if (["Sddm","LockPreview"].includes(args[0])) win.frame=item
            else if (args[0]==="PowerMenu") {
                item.open(true)
                item.choose(4)
                if (item.armed!==4 || !item.shown) Qt.exit(16)
                item.choose(4)
                if (item.shown || item.sent.length!==1 || item.sent[0][2]!=="Power off") Qt.exit(24)
                item.open(false)
                item.selected=1
                if (item.armed!==-1) Qt.exit(17)
                win.frame=item.body
            } else if (args[0]==="Switcher") {
                const windows=["Alacritty","Firefox","Thunar","Alacritty","Code","Thunar"].map((app,i)=>({
                    app:app,title:["Terminal","Firefox","Home","Server","Editor","Photos"][i],id:"0x"+i,ws:1,hidden:i===3
                }))
                item.cached={windows:windows,current:1,active:"0x0"}
                item.step(1)
                if(!item.shown || item.body.opacity!==1) {console.warn(item.shown,item.body.opacity); Qt.exit(34)}
                item.cancel()
                item.step(1)
                item.commit()
                item.acceptSnapshot({windows:windows,current:1,active:"0x0"})
                item.commit()
                if (item.shown || item.mapped || item.sent.length!==1 || item.sent[0][2]!=="0x1") Qt.exit(25)
                item.step(-1)
                item.acceptSnapshot({windows:windows,current:1,active:"0x0"})
                if (item.selected!==5) Qt.exit(18)
                item.step(1)
                item.step(1)
                if (item.selected!==1) Qt.exit(19)
                win.frame=item.body
            } else if (args[0]==="DragPreview") {
                const w=win.width/2,h=win.height/2
                const windows=["Alacritty","Firefox","Thunar"].map((app,i)=>({
                    app:app,title:app,id:"0x"+i,ws:1,hidden:false,monitor:1,
                    at:[i===0?12:w+7,i===2?h+7:12],size:[w-19,i===0?h*2-24:h-19]
                }))
                item.begin(40,40)
                item.updatePoint(w*1.5,h*.5)
                item.finish()
                item.acceptSnapshot({windows:windows,current:1,monitors:[{id:1,x:0,y:0}]})
                if (item.active || item.sent.length!==1 || item.sent[0][4]!=="swap") Qt.exit(26)
                item.begin(40,40)
                item.acceptSnapshot({windows:windows,current:1,monitors:[{id:1,x:0,y:0}]})
                item.updatePoint(w*1.5,h*.5)
                if (item.plan.zone!=="swap") Qt.exit(20)
                item.updatePoint(w+15,h*1.5)
                if (item.plan.zone!=="left" || item.plan.boxes["0x1"].w!==2*w-24) Qt.exit(21)
                win.frame=item
            } else if (args[0]==="Overview") {
                item.toggle()
                const windows=["Alacritty","Firefox","Thunar","Alacritty","Code","Firefox","Thunar"].map((app,i)=>({
                    app:app,title:"Test",id:"0x"+i,ws:i<4?1:i===4?2:3,hidden:i===3,
                    at:[[12,12],[773,12],[773,463],[12,12],[12,12],[80,60],[630,300]][i],
                    size:[[747,888],[735,437],[735,437],[750,440],[1496,888],[950,650],[810,540]][i],monitor:1
                }))
                item.acceptSnapshot({windows:windows,current:1,workspaces:[1,2,3,4,5,6,7,8,9],nextId:10,wallpaper:PHOTO,
                    monitors:[{id:1,x:0,y:0,width:1520,height:912,scale:1}]})
                item.navigate(1,0)
                if (item.selected!==2 || item.clients.length!==1) Qt.exit(3)
                item.navigate(0,1)
                if (item.selected!==5 || item.columns!==3) Qt.exit(41)
                item.navigate(-1,0)
                item.navigate(0,-1)
                if (item.selected!==1 || item.clients.length!==4) Qt.exit(4)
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
                    {title:"https://quickshell.org/docs/",detail:"Link",current:true,key:"p1",pinned:true,kind:"link"},
                    {title:"./tests/check.sh && ./install.sh --apply",detail:"Text",key:"3",pinned:false,kind:"text"},
                    {title:"hyprctl monitors",detail:"Text",key:"1",pinned:false,kind:"text"}]
                if (popup.cursor!==1) {Qt.exit(40);return}
                popup.initial=false
                const original=popup.entries
                popup.entries=[Object.assign({},original[2],{key:"p3",origin:"3",pinned:true}),original[0],original[1]]
                popup.entries=original
                popup.act("clear","all")
                if(popup.confirmKey!=="all") {Qt.exit(15);return}
                popup.confirmKey=""
                win.frame=popup.body
            } else {
                item.toggle()

                if (args[0]==="Desktop" && item.tiles.length!==6) Qt.exit(54)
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
                    const panel=ld.item, source=panel.clients[3]
                    function center(i) {
                        const t=panel.targetAt(i)
                        return t.mapToItem(panel.stageItem,t.width/2,t.height/2)
                    }
                    panel.dragTo(source,Qt.point(1,1))
                    if (panel.destination!==0) {Qt.exit(8);return}
                    panel.drop()
                    if (panel.busy) Qt.exit(42)
                    panel.dragTo(source,center(9))
                    if (panel.destination!==10) Qt.exit(43)
                    panel.cancelDrag()
                    const first=panel.targetAt(0), target=panel.targetAt(2)
                    driver.mouseMove(first,first.width-26,20)
                    driver.mousePress(first,first.width-26,20)
                    if(!panel.pressedClient || panel.pressedClient.id!==source.id) {Qt.exit(60);return}
                    driver.mouseMove(target,target.width/2,target.height/2,20,Qt.LeftButton)
                    if (panel.destination!==3) {Qt.exit(6);return}
                    driver.mouseRelease(target,target.width/2,target.height/2)
                    if (panel.command.slice(1).join(" ")!=="move-to 0x3 3") Qt.exit(44)
                    panel.complete(0)
                    if (panel.selected!==3 || !panel.shown || panel.sent.length) Qt.exit(22)
                    panel.dragTo(source,center(1))
                    panel.drop()
                    panel.complete(1)
                    if (panel.selected!==3 || !panel.message || panel.sent.length) Qt.exit(45)
                    panel.acceptSnapshot({current:1,workspaces:[1,2,3,4,8],nextId:9,windows:[],
                        monitors:[{id:3,x:-1280,y:120,width:1080,height:1920,transform:1,scale:1.5}]})
                    const box=panel.geometry({monitor:3,at:[-640,120],size:[640,720]},640,360)
                    if (box.x!==320 || box.y!==0 || box.width!==320 || box.height!==360) Qt.exit(46)
                    panel.navigate(0,1)
                    if (panel.selected!==8) Qt.exit(47)
                    panel.navigate(0,1)
                    if (panel.selected!==9) Qt.exit(48)
                    panel.navigate(0,-1)
                    panel.toggle()
                    if (panel.shown || panel.sent.length!==1 || panel.sent[0].slice(1).join(" ")!=="workspace 8") Qt.exit(49)
                } else if (args[0]==="DragPreview" || args[0]==="Switcher") {
                    ld.item.cancel()
                    if (ld.item.active) Qt.exit(23)
                } else if (args[0]==="Sddm") {
                    ld.item.checkMenu()
                } else if (args[0]!=="Capture" && args[0]!=="Clipboard" && args[0]!=="LockPreview") {
                    ld.item.toggle()
                    if (ld.item.shown) {Qt.exit(7);return}
                }
                Qt.quit()
            })
        }
    }
}'''.replace('LOCK_FIXTURE',json.dumps(lock)).replace('PHOTO',json.dumps(image.as_uri())).replace('WALL_FIXTURE',json.dumps(fixtures['items'])))
    env=dict(os.environ,QT_FORCE_STDERR_LOGGING="1",QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
             QT_LOGGING_RULES="*.warning=true;*.critical=true")
    for width,height in [(1366,768),(1920,1080),(2560,1440)]:
        for name in ["Switcher","PowerMenu","DragPreview","LockPreview","Sddm","Capture","Wallpapers","Control","Desktop","Wifi","Password","Clipboard","Overview"]:
            proc = subprocess.run([qml,"Test.qml","--",name,str(width),str(height)],env=env,
                                  cwd=temp,timeout=5,capture_output=True,text=True)
            if proc.returncode or ".qml:" in proc.stderr:
                sys.exit(f"{name} {width} ({proc.returncode}) {proc.stdout[:700]} {proc.stderr[:1500]}")
            if width==1920 and name=="Capture":
                with Image.open(folder/"Capture1920.png") as shot:
                    assert shot.getpixel((400,250))[:3]==(128,)*3
                    for point in [(40,250),(950,250),(400,40),(400,650)]:
                        assert all(62<=n<=65 for n in shot.getpixel(point)[:3]), point
            if width==1366 and name!="Password":
                shutil.copy(folder/f"{name}{width}.png",out/f"{name}.png")
            print(name,width,"OK")
