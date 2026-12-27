hl.curve("hybridQuick", { type = "bezier", points = {{0.16,0.36},{0.48,1}} })
for leaf, duration in pairs({windowsIn=1.4,windowsOut=1.1,windowsMove=1.5,fadeIn=1.3,fadeOut=1.1,fadeSwitch=1.6}) do
    local anim = {leaf=leaf,enabled=true,speed=duration,bezier="hybridQuick"}
    if leaf == "windowsIn" or leaf == "windowsOut" then anim.style = "popin 96%" end
    hl.animation(anim)
end

hl.curve("hybridSlide", {type="bezier", points={{0.25,0.30},{0.55,1}}})
hl.animation({leaf="workspaces", enabled=true, speed=1.6, bezier="hybridSlide", style="slide"})
hl.animation({leaf="border", enabled=true, speed=8, bezier="hybridSlide"})

-- HyprExpo shares the zoom curve with monitor zoom, independent of window movement.
hl.curve("hybridExpo", {type="bezier", points={{0.18,0.65},{0.32,1}}})
hl.animation({leaf="zoomFactor", enabled=true, speed=2.8, bezier="hybridExpo"})
