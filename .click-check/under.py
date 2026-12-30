import lldb, os
def say(*a): print("LOOK", *a, flush=True)
CHAIN = '''
@import AppKit;
'''
def __lldb_init_module(debugger, _):
    debugger.SetAsync(False)
    t = debugger.CreateTarget(""); err = lldb.SBError()
    p = t.AttachToProcessWithID(debugger.GetListener(), int(os.environ["PID"]), err)
    if not err.Success(): say("attach error", err); return
    def ev(code):
        o = lldb.SBExpressionOptions(); o.SetLanguage(lldb.eLanguageTypeObjC_plus_plus); o.SetIgnoreBreakpoints(True); o.SetTimeoutInMicroSeconds(8000000); o.SetTrapExceptions(False)
        v = p.GetSelectedThread().GetFrameAtIndex(0).EvaluateExpression(code, o)
        return (v.GetObjectDescription() or v.GetValue() or str(v.GetError())).strip()
    p.SetSelectedThread(p.GetThreadAtIndex(0))
    px, py = os.environ["PX"], os.environ["PY"]
    def chain():
        return ev('''id $s = (id)[NSMutableString string]; typedef struct {double x; double y;} PT; typedef struct {double x,y,w,h;} RC;
          id w = (id)[(id)[(Class)objc_getClass("NSApplication") sharedApplication] keyWindow];
          id scr = (id)[(id)[(Class)objc_getClass("NSScreen") screens] objectAtIndex:0];
          double sh = ((CGRect)[scr frame]).size.height;
          CGPoint q; q.x = %s; q.y = sh - %s; q = (CGPoint)[w convertPointFromScreen:q];
          id c = (id)[w contentView]; q = (CGPoint)[(id)[c superview] convertPoint:q fromView:(id)0];
          id h = (id)[c hitTest:q]; int n = 0;
          while (h && n++ < 9) { [$s appendFormat:@"%%s < ", (const char*)object_getClassName(h)]; h = (id)[h superview]; }
          (id)$s'''.replace("$s", "$s%d" % chain.n) % (px, py))
    chain.n = 0
    def look(name):
        chain.n += 1; say(name, "|", chain() or "nothing")
    look("palette open")
    b = t.BreakpointCreateByName("-[NSWindow layoutIfNeeded]"); say("breakpoints", b.GetNumLocations())
    open("ready", "w").close()
    for i in range(400):
        p.Continue()
        th = p.GetSelectedThread()
        if p.GetState() != lldb.eStateStopped: say("not stopped", p.GetState()); return
        if th.GetFrameAtIndex(1).GetModule().GetFileSpec().GetFilename() == t.GetExecutable().GetFilename() and any("Monitor" in (f.GetFunctionName() or "") or "Observers" in (f.GetFunctionName() or "") for f in th): break
    else: say("never"); p.Detach(); return
    say("stack", " < ".join((f.GetFunctionName() or "?")[:60] for f in list(th)[:9]))
    look("closed, before layout"); th.StepOut(); look("after layout")
    ev("(void)[(Class)objc_getClass(\"CATransaction\") flush]"); look("after a transaction flush")
    for i in range(6):
        ev('(int)CFRunLoopRunInMode((CFStringRef)kCFRunLoopDefaultMode, 0.0, 0)'); look("run loop turn %d" % (i + 1))
    b.SetEnabled(False); p.Detach(); say("done")
