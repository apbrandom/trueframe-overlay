# TrueFrame Overlay - generator of RTSS OverlayEditor layouts (.ovl).
# https://github.com/apbrandom/trueframe-overlay  (MIT License)
#
# Build every preset:   python tools/make_overlay.py --all files/overlays
# Build one file:       python tools/make_overlay.py out.ovl --res=1440 [--style=panel|strip] [--lang=en|ru] [--debug] [--delay=3000] [--refresh=16]
#
# Two styles share the sensors and the math: "panel" (detailed vertical panel, English or Russian) and "strip"
# (one compact line at the top of the screen; it only uses abbreviations and units, so one file fits every language).
#
# One layout, two languages. Everything (geometry, colors, sensors, math) is defined once below; only the words
# come from the TEXT table. English is written as a ready .ovl. RTSS can only draw ASCII (+ the degree sign), so
# every Russian word is written as a [[word|size]] placeholder into a UTF-8 .template; files/TextSprites.ps1
# (called by install.ps1 on the player's PC) renders those words into a PNG sprite sheet and produces the final .ovl.
import os, sys, re
if len(sys.argv) >= 2 and sys.argv[1] == '--all':
    import subprocess
    outdir = sys.argv[2] if len(sys.argv) > 2 else 'files/overlays'
    os.makedirs(outdir, exist_ok=True)
    def build(name, res, *flags):
        subprocess.run([sys.executable, os.path.abspath(__file__), os.path.join(outdir, name), f'--res={res}', *flags], check=True)
    for res, tag in ((1080, '1080p'), (1440, '1440p'), (2160, '4k')):
        build(f'TrueFrame_{tag}.ovl', res)
        build(f'TrueFrame_{tag}_debug.ovl', res, '--debug')
        build(f'TrueFrame_{tag}_ru.template', res, '--lang=ru')
        build(f'TrueFrame_{tag}_strip.ovl', res, '--style=strip')
    sys.exit(0)
DEBUG='--debug' in sys.argv
LANG='en'
STYLE='panel'
RES=2160
DELAY=3000    # PM_DisplayDelay, ms: PresentMon reports frames in batches with 0.5-2.5 s lag; showing data 3 s late
              # (RTSS author's value) makes the graph scroll smoothly. Graph and frametime numbers are 3 s behind, FPS is live
REFRESH=16    # PM_RefreshPeriod, ms: how often the graph/PresentMon sources are refreshed (60 Hz)
for _a in list(sys.argv):
    if _a.startswith('--res='): RES=int(_a.split('=')[1])
    if _a.startswith('--lang='): LANG=_a.split('=')[1]
    if _a.startswith('--style='): STYLE=_a.split('=')[1]
    if _a.startswith('--delay='): DELAY=int(_a.split('=')[1])
    if _a.startswith('--refresh='): REFRESH=int(_a.split('=')[1])
sys.argv=[a for a in sys.argv if a!='--debug' and not a.startswith(('--res=','--lang=','--style=','--delay=','--refresh='))]
if STYLE not in ('panel','strip'): sys.exit(f'unknown --style={STYLE} (panel | strip)')
if STYLE=='strip': LANG='en'; DEBUG=False     # the strip has no words to translate and no debug variant
# effective text height = zoom * |font|: ~1.3% of the screen height on every preset (v11 was ~1.48%)
ZOOM,FONT={2160:(1,-28),1440:(1,-19),1080:(1,-14)}[RES]
SEP_PX=4 if RES==2160 else 2   # separator thickness in pixels (zoom no longer doubles it on 4K)
W=26; L=1; VX=13; VW=W-VX-1
C_LBL="C8C8CC"; C_VAL="FFFFFF"; C_OR="FF8A1E"
# text size tiers (percent of the base font): headers 110, body = default 100, small/secondary 80
S_HDR=110; S_SMALL=80
SEP_SIZE=10   # separator layers hold a single space; a tiny text size keeps their background a thin line instead of a full text row
C_GPU="5CD65C"; C_CPU="4DA6FF"; C_RAM="B67CF5"; C_SEP="3A3A40"

# ---- words (the only language-dependent part). Units are translated too (MHz -> МГц); FPS, % and °C stay as they are ----
TEXT={
 'en':dict(title='PERFORMANCE', ram='RAM', frametime='Frametime',
           usage='Usage', temp='Temp', clock='Clock', power='Power', vram='VRAM', maxcore='Max core',
           used='Used', load='Load', ft='avg %FrametimeAvg%  max %FrametimeMax% ms',
           mhz='MHz', w='W', gb='GB', base='Base', fgoff='FG off', fgwait='FG: detecting...'),
 'ru':dict(title='МОНИТОРИНГ', ram='ОЗУ', frametime='Время кадра',
           usage='Загрузка', temp='Температура', clock='Частота', power='Потребление', vram='Видеопамять', maxcore='Макс. ядро',
           used='Занято', load='Загрузка', ft='ср. %FrametimeAvg%  макс. %FrametimeMax% мс',
           mhz='МГц', w='Вт', gb='ГБ', base='Базовый', fgoff='FG выкл.', fgwait='FG: определяется...'),
}
assert set(TEXT['en'])==set(TEXT['ru']), 'EN and RU word tables must have the same keys'
if LANG not in TEXT: sys.exit(f'unknown --lang={LANG} (en | ru)')
T=TEXT[LANG]
# a run of non-ASCII characters (plus a trailing dot, e.g. "Макс.") = one word drawn as an image; the degree sign stays text
IMG_WORD=re.compile('[^\\x00-\\x7f\\u00b0]+\\.?')

def src(name, units, provider, fmt="", formula="", **extra):
    d={"Name":name,"Units":units,"Format":fmt,"Formula":formula,"Provider":provider}; d.update(extra); return d

sources=[
 src("CPU usage","%","HAL",ID="CPU usage"),
 src("CPU usage max","%","HAL",ID="CPU usage max"),
 src("CPU temperature","C","HAL",ID="CPU temperature"),
 src("CPU temperature","C","HwInfo",SensorInst="0",ReadingType="1",ReadingName="CPU Package,CPU (Tctl/Tdie)"),
 src("CPU temperature","C","AIDA",ID="TCPUPKG,TCPU"),
 src("CPU temperature","C","MSI Afterburner",SrcId="00000080",Gpu="FFFFFFFF",SrcName=""),
 src("CPU temperature","C","LHM",ID="/amdcpu/0/temperature/0,/amdcpu/0/temperature/1,/amdcpu/0/temperature/2,/amdcpu/0/temperature/3,/amdcpu/0/temperature/4,/amdcpu/0/temperature/5"),
 src("CPU clock","MHz","HAL",ID="CPU clock"),
 src("CPU clock","MHz","LHM",ID="/amdcpu/0/clock/1,/amdcpu/0/clock/2,/amdcpu/0/clock/3,/amdcpu/0/clock/0"),
 src("CPU power","W","HAL",fmt="%.1f",ID="CPU power"),
 src("CPU power","W","HwInfo",fmt="%.1f",SensorInst="0",ReadingType="5",ReadingName="CPU Package Power,CPU Package Power (SMU)"),
 src("CPU power","W","AIDA",fmt="%.1f",ID="PCPUPKG"),
 src("CPU power","W","MSI Afterburner",fmt="%.1f",SrcId="00000100",Gpu="FFFFFFFF",SrcName=""),
 src("CPU power","W","LHM",fmt="%.1f",ID="/amdcpu/0/power/0,/amdcpu/0/power/1,/amdcpu/0/power/2,/amdcpu/0/power/3"),
 src("GPU1 usage","%","HAL",ID="GPU1 usage"),
 src("GPU1 temperature","C","HAL",ID="GPU1 temperature"),
 src("GPU1 clock","MHz","HAL",ID="GPU1 clock"),
 src("GPU1 power","W","HAL",fmt="%.1f",ID="GPU1 power"),
 src("GPU1 memory usage","GB","HAL",fmt="%.1f",formula="x/1024",ID="GPU1 memory usage"),
 src("GPU1 total memory","GB","HAL",fmt="%.0f",formula="x/1024",ID="GPU1 total memory"),
 src("RAM usage","GB","HAL",fmt="%.1f",formula="x/1024",ID="RAM usage"),
 src("Total RAM","GB","HAL",fmt="%.0f",formula="x/1024",ID="Total RAM"),
 src("RAM usage percent","%","HAL",ID="RAM usage percent"),
 # PresentMon: lows (classic <FR10L>/<FR01L> only fill in benchmark mode), real fps, worst recent frametime
 src("msBetweenPresents","ms","PresentMon",ID="msBetweenPresents"),
 # what actually reaches the screen (smooth with DLSS FG + flip metering; present intervals zigzag 0/real)
 src("msBetweenDisplayChange","ms","PresentMon",ID="msBetweenDisplayChange"),
 # Frame generation detection. With FG each real frame is followed by k-1 near-zero present gaps, so the sorted
 # present intervals look like {short x (k-1)/k, long x 1/k}. Percentiles are robust against stalls (a single 1 s
 # freeze must not fake an FG detection). k = 1 + [p40 short] + [p60 short] + [p71 short], short = < 30% of p90.
 src("PMp90","ms","HAL",fmt="%.1f",formula="percentile(msBetweenPresents,90)",ID="Stub"),
 src("PMp71","ms","HAL",fmt="%.1f",formula="percentile(msBetweenPresents,71)",ID="Stub"),
 src("PMp60","ms","HAL",fmt="%.1f",formula="percentile(msBetweenPresents,60)",ID="Stub"),
 src("PMp40","ms","HAL",fmt="%.1f",formula="percentile(msBetweenPresents,40)",ID="Stub"),
 src("FGMult","x","HAL",fmt="%.0f",formula="1+(PMp40<0.3*PMp90)+(PMp60<0.3*PMp90)+(PMp71<0.3*PMp90)",ID="Stub"),
 src("FGActive","","HAL",formula="if(validate(FGMult),FGMult>1,0)",ID="Stub"),
 src("FGOff","","HAL",formula="if(validate(FGMult),FGMult<2,0)",ID="Stub"),
 src("FGWait","","HAL",formula="1-validate(FGMult)",ID="Stub"),   # no PresentMon data yet: detection has nothing to work with
 src("RealFPS","FPS","HAL",fmt="%.0f",formula="FrameratePresented/FGMult",ID="Stub"),
 src("IsPresentMonDataAvailable","","PresentMon",formula="validate(x)",ID="msBetweenPresents"),
 # 1% Low of the frames that reached the screen: matches the big FPS number and the graph, also with frame generation
 src("FrameratePresented1Dot0PLow","FPS","HAL",fmt="%.0f",formula="1000/percentile(msBetweenDisplayChange,99)",ID="Stub"),
 src("FrameratePresented","FPS","PresentMon",fmt="%.0f",ID="FrameratePresented"),
 # Some games (CS2, BF2042, Destiny 2 ...) do not allow RTSS's own hook-based frame counter, so <FR> stays empty there.
 # "Framerate" is RTSS's internal source behind <FR>: when it has no data, the big number falls back to PresentMon
 # (which then follows the foreground game, see PM_ProcessId=1 below). The fallback number is 3 s behind, like the graph.
 src("HookFPS","","HAL",formula="if(validate(Framerate),Framerate>0,0)",ID="Stub"),
 # PresentMon buffer holds per-frame samples: avg of last 60 frames (~1 s) and worst frame of last 300 (~5 s)
 src("FrametimeAvg","ms","HAL",fmt="%.1f",formula="swavg(msBetweenDisplayChange,60)",ID="Stub"),
 src("FrametimeMax","ms","HAL",fmt="%.0f",formula="swmax(msBetweenDisplayChange,300)",ID="Stub"),
]

if DEBUG:
    sources += [
     src("FramerateDisplayed","FPS","PresentMon",fmt="%.0f",ID="FramerateDisplayed"),
     src("CPUFrametime","ms","PresentMon",ID="CPUFrametime"),
     src("DbgCF","ms","HAL",fmt="%.1f",formula="swavg(CPUFrametime,120)",ID="Stub"),
     src("PMDropped","","PresentMon",ID="Dropped"),
     src("msReportingLag","ms","PresentMon",fmt="%.0f",ID="msReportingLag"),
     src("DbgLag","ms","HAL",fmt="%.0f",formula="swmax(msReportingLag,300)",ID="Stub"),
     src("DbgDrop","","HAL",fmt="%.0f",formula="100*swavg(PMDropped,120)",ID="Stub"),
    ]

if STYLE=='strip':
    sources += [
     # battery charge (laptops and handhelds) from LibreHardwareMonitor, which ships with RTSS; the installer enables its
     # battery sensors. The middle of the sensor ID differs per battery, RTSS accepts * wildcards in LHM IDs
     src("Battery","%","LHM",fmt="%.0f",ID="/battery/*/level/0,/battery/level/0"),
     src("HasBattery","","HAL",formula="validate(Battery)",ID="Stub"),
    ]

FPS_TXT="<IF HookFPS><FR><ELSE>%FrameratePresented%<IF>"   # RTSS's live counter, PresentMon where the game blocks it

layers=[]
def lay(name,text,x,y,w,h,origin=0,color=None,bg=None,size=None,fixed=True,vis=None):
    if LANG!='en': text=IMG_WORD.sub(lambda m: f'[[{m.group(0)}|{size or 100}]]', text)
    d=[("Name",name),("Text",text),("PositionX",x),("PositionY",y),("ExtentX",w),("ExtentY",h),("ExtentOrigin",origin)]
    if fixed: d.append(("FixedAlignment",1))
    if size: d.append(("Size",size))
    if color: d.append(("TextColor",color))
    if bg: d.append(("BgndColor",bg))
    if vis: d.append(("VisibilitySource",vis))
    layers.append(d)
def thr(s,warn,crit,base=C_VAL):
    return f"{base},,{warn},FFD60A,{warn},{crit},FF453A,{crit},({s},0)"
def row(y,key,val,vcolor=C_VAL):
    name=TEXT['en'][key]      # layer names are always English, so both languages share the same layer structure
    lay(name,T[key],-L,-y,-(VX-L),-1,3,C_LBL)
    lay(name+" value",val,-VX,-y,-VW,-1,5,vcolor)
def header(y,text,color,right=None,rvis=None,rsize=None):
    # thin line above the section, section title in the section color, optional small info on the right
    lay(f"sep{y}","",-L,-y,-(W-2*L),SEP_PX,0,bg="FF"+C_SEP,size=SEP_SIZE)
    lay(f"hdr{y}",text,-L,-y,-(W-2*L),-1,3,color,size=S_HDR)
    if right: lay(f"hdr{y} info",right,-L,-y,-(W-2*L),-1,5,C_LBL,size=rsize,vis=rvis)

DEG='\u00b0C'            # degree sign = byte 0xB0, the only non-ASCII character RTSS can draw as text
if STYLE=='panel':
    # Graph: RTSS graph flags (hex in tag): 1=filled, 8=bar, 10=own bgnd, 20=vertical, 40=mirrored, 80=autoscale
    G_TOP=17; G_H=4          # graph area: rows 17..20 (row 16 = FRAMETIME header)
    G_MAX=50                 # fixed 0..50 ms scale (20 fps floor)
    G_FLAGS_LINE="0"         # plain line, newest sample on the right (flag 40 "mirrored" only flips scroll direction)

    H=27+(3 if DEBUG else 0)
    lay("Background","",0,0,-W,-H,0,bg="FF1A1A1E")
    lay("Title small",T['title'],-L,0,-11,-1,3,C_VAL)
    lay("Time","%Time24%",-12,0,-13,-1,5,C_LBL,size=S_SMALL)
    # sections are titled with the hardware name itself (RTSS macros %GPU% / %CPU% are filled per PC), like most game overlays.
    # The installer replaces %CPU% with a shortened name from Windows, because RTSS's own CPU name can be too long for the panel.
    header(1,"%GPU%",C_GPU)
    row(2,'usage',"%GPU1 usage% %",C_GPU)
    row(3,'temp',f"%GPU1 temperature% {DEG}",thr("GPU1 temperature",75,85))
    row(4,'clock',f"%GPU1 clock% {T['mhz']}")
    row(5,'power',f"%GPU1 power% {T['w']}")
    row(6,'vram',f"%GPU1 memory usage% / %GPU1 total memory% {T['gb']}")
    header(7,"%CPU%",C_CPU)
    row(8,'usage',"%CPU usage% %",thr("CPU usage",85,95))
    row(9,'maxcore',"%CPU usage max% %",thr("CPU usage max",90,98))
    row(10,'temp',f"%CPU temperature% {DEG}",thr("CPU temperature",85,95))
    row(11,'clock',f"%CPU clock% {T['mhz']}")
    row(12,'power',f"%CPU power% {T['w']}")
    header(13,T['ram'],C_RAM)
    row(14,'used',f"%RAM usage% / %Total RAM% {T['gb']}")
    row(15,'load',"%RAM usage percent% %",thr("RAM usage percent",85,95))
    header(16,T['frametime'],C_OR,right=T['ft'],rvis="IsPresentMonDataAvailable",rsize=S_SMALL)
    lay("Graph bg","",-L,-G_TOP,-(W-2*L),-G_H,0,bg="FF0E0E12")
    # one graph for every case: time between frames that actually reached the screen (correct with and without frame generation)
    lay("Graph line",f"<G=msBetweenDisplayChange,0,0,1,0,{G_MAX},{G_FLAGS_LINE}>",-L,-G_TOP,-(W-2*L),-G_H,0,"FF"+C_OR)
    Y=G_TOP+G_H
    lay("FPS label","FPS",-L,-Y,-10,-2,3,C_VAL,size=S_HDR)      # the number is the point, the label stays smaller
    lay("FPS",FPS_TXT,-11,-Y,-(W-11-L),-2,5,C_OR,size=150)
    # frame generation line under the number, small and grey: base frame rate + multiplier, or the detection state
    lay("FG",f"{T['base']} %RealFPS%  FG x%FGMult%",-L,-(Y+2),-(W-2*L),-1,5,C_LBL,size=S_SMALL,vis="FGActive")
    lay("FG off",T['fgoff'],-L,-(Y+2),-(W-2*L),-1,5,C_LBL,size=S_SMALL,vis="FGOff")
    lay("FG wait",T['fgwait'],-L,-(Y+2),-(W-2*L),-1,5,C_LBL,size=S_SMALL,vis="FGWait")
    # 1% Low as a regular row (label left, value right), like every other number on the panel
    lay("Lows label","1% Low",-L,-(Y+3),-(VX-L),-1,3,C_LBL,vis="IsPresentMonDataAvailable")
    lay("Lows","%FrameratePresented1Dot0PLow% FPS",-VX,-(Y+3),-VW,-1,5,C_VAL,vis="IsPresentMonDataAvailable")
    lay("API","<API>   <RES>",-L,-(Y+4),-(W-2*L),-1,3,C_LBL,size=S_SMALL)
    if DEBUG:
        lay("dbg1","DBG mult %FGMult%  p40 %PMp40%  p90 %PMp90%",-L,-(Y+5),-(W-2*L),-1,3,C_LBL,size=70)
        lay("dbg2","pres %FrameratePresented%  disp %FramerateDisplayed%",-L,-(Y+6),-(W-2*L),-1,3,C_LBL,size=70)
        lay("dbg3","cf %DbgCF%  drop %DbgDrop% pct  lag %msReportingLag%/%DbgLag% ms",-L,-(Y+7),-(W-2*L),-1,3,C_LBL,size=70)
    lay("Cursor position placeholder",'" \b"',0,-H,0,0,0,fixed=False)

else:
    # ---- STRIP: one line, fixed slots so the numbers never push each other around ----
    # labels: small, in the section color; values: right-aligned inside their slot (1 cell ~ 1 character)
    PM="IsPresentMonDataAvailable"
    x=1
    def put(name,text,w,origin,color,size=None,vis=None,advance=True):
        global x
        lay(name,text,-x,0,-w,-1,origin,color,size=size,vis=vis)
        if advance: x+=w
    def label(text,color,w,vis=None): put(text+" label",text,w,3,color,size=S_SMALL,vis=vis)
    def value(name,text,w,color=C_VAL,vis=None,advance=True): put(name,text,w,5,color,vis=vis,advance=advance)
    def gap(n=2):
        global x
        x+=n
    label("FPS",C_OR,4)
    value("FPS",FPS_TXT,5,C_OR)
    put("FG","FG x%FGMult%",4,5,C_LBL,size=S_SMALL,vis="FGActive")   # no words in the strip: only the multiplier
    gap()
    label("1% LOW",C_LBL,6,vis=PM)
    value("Lows","%FrameratePresented1Dot0PLow%",4,vis=PM)
    gap()
    lay("Graph bg","",-x,0,-8,-1,0,bg="FF0E0E12")
    lay("Graph line",f"<G=msBetweenDisplayChange,0,0,1,0,50,0>",-x,0,-8,-1,0,"FF"+C_OR)
    x+=9
    value("Frametime","%FrametimeAvg% ms",7,vis=PM)
    gap()
    label("GPU",C_GPU,4)
    value("GPU usage","%GPU1 usage% %",5,C_GPU)
    value("GPU temp",f"%GPU1 temperature% {DEG}",6,thr("GPU1 temperature",75,85))
    value("GPU power","%GPU1 power% W",8)
    gap()
    label("CPU",C_CPU,4)
    value("CPU usage","%CPU usage% %",5,thr("CPU usage",85,95))
    value("CPU temp",f"%CPU temperature% {DEG}",6,thr("CPU temperature",85,95))
    gap()
    label("RAM",C_RAM,4)
    value("RAM used","%RAM usage% GB",8)
    x_end=x+1
    gap()
    x_bat=x-1
    label("BAT",C_LBL,4,vis="HasBattery")
    value("Battery","%Battery% %",5,f"FF453A,,20,FFD60A,20,35,{C_VAL},35,(Battery,0)",vis="HasBattery")
    H=1
    # backgrounds go under everything: the battery part only shows on PCs that have a battery
    lay("Background","",0,0,-x_end,-H,0,bg="E61A1A1E")
    lay("Background battery","",-x_end,0,-(x+1-x_end),-H,0,bg="E61A1A1E",vis="HasBattery")
    layers.insert(0,layers.pop()); layers.insert(0,layers.pop())
    lay("Cursor position placeholder",'" \b"',0,-H,0,0,0,fixed=False)

out=["[Master]","Implementation=2","FontFace=Segoe UI Semibold",f"FontHeight={FONT}","FontWeight=400",f"ZoomRatio={ZOOM}",
"[Settings]","Name=TrueFrame Overlay",f"EnvVars=PM_RefreshPeriod={REFRESH};PM_DisplayDelay={DELAY};PM_ProcessId=1","RefreshPeriod=1000","LockUserSettings=1","EmbeddedImage=","PingAddr=",
"[General]",f"Sources={len(sources)}","Tables=0",f"Layers={len(layers)}"]
keys=["Name","Units","Format","Formula","Provider","ID","SensorInst","ReadingType","ReadingName","SrcId","Gpu","SrcName"]
for i,s in enumerate(sources):
    out.append(f"[Source{i}]"); out += [f"{k}={s[k]}" for k in keys if k in s]
for i,d in enumerate(layers):
    out.append(f"[Layer{i}]"); out += [f"{k}={v}" for k,v in d]
p=sys.argv[1]
# en: finished .ovl (ASCII + 0xB0). ru: UTF-8 .template with [[word|size]] placeholders, finished on the player's PC by TextSprites.ps1
open(p,"wb").write(("\r\n".join(out)+"\r\n").encode("latin-1" if LANG=='en' else "utf-8"))
print(len(layers),"layers,",len(sources),"sources ->",p)
