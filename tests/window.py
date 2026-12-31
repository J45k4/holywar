"""Send input to a real native game window in a private headless compositor."""
import os
import subprocess as sp
import tempfile
import time
from pathlib import Path
from PIL import Image, ImageStat


def test_pointer(display):
    """Attach the standard wlroots virtual pointer to this test's private seat."""
    import socket
    import struct
    client=socket.socket(socket.AF_UNIX)
    client.settimeout(3)
    client.connect(str(display))
    def request(obj,op,*words):
        packet=b''.join(w if isinstance(w,bytes) else struct.pack('I',w&0xffffffff) for w in words)
        client.sendall(struct.pack('IHH',obj,op,8+len(packet))+packet)
    request(1,1,2)  # wl_display.get_registry
    request(1,0,3)  # wl_display.sync
    interface=b'zwlr_virtual_pointer_manager_v1\0'
    name=None
    while True:
        obj,op,size=struct.unpack('IHH',client.recv(8,socket.MSG_WAITALL))
        data=client.recv(size-8,socket.MSG_WAITALL)
        if obj==3:
            break
        if obj==2 and op==0 and data[8:].startswith(interface):
            name=struct.unpack_from('I',data)[0]
    assert name
    request(2,0,name,len(interface),interface.ljust((len(interface)+3)//4*4,b'\0'),1,4)
    request(4,0,0,5)  # create_virtual_pointer
    def send(action,x,y=0):
        ms=int(time.monotonic()*1000)
        if action=='move':
            request(5,0,ms,x*256,y*256)
        elif action=='set':
            request(5,1,ms,x,y,1440,810)
        else:
            request(5,2,ms,272+(x=='button3'),int(action=='press'))
        request(5,4)  # frame
    return send



def main():
    root=Path('build').resolve()
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        runtime=Path(tmp)
        env=dict(os.environ,XDG_RUNTIME_DIR=tmp,WLR_BACKENDS='headless',WLR_RENDERER='pixman',
                 SDL_VIDEODRIVER='wayland',SDL_AUDIODRIVER='dummy',XDG_SESSION_TYPE='wayland')
        for k in ('DISPLAY','SWAYSOCK','WAYLAND_DISPLAY','I3SOCK','DBUS_SESSION_BUS_ADDRESS'):
            env.pop(k,None)
        config=runtime/'sway.conf'
        config.write_text('output * mode 1440x810\ndefault_border none\nxwayland disable\n')
        log=(root/'window.log').open('w')
        sway=sp.Popen(['sway','--unsupported-gpu','-c',str(config)],env=env,stdout=log,stderr=log)
        game=None
        def run(*cmd):
            return sp.run(cmd,env=env,timeout=4,capture_output=True,check=True).stdout
        def wait_until(predicate,timeout=10):
            limit=time.monotonic()+timeout
            while not predicate():
                if time.monotonic()>limit or sway.poll() is not None or (game and game.poll() is not None):
                    raise RuntimeError('Test window failed. See build/window.log')
                time.sleep(.04)
        def snap(name):
            path=root/('native-'+name+'.png')
            # Closing the device on pause can leave the preceding frame on
            # screen for a redraw. Wait for the requested state in the pixels.
            def presented():
                run('grim',str(path))
                with Image.open(path) as im:
                    assert im.size==(1440,810)
                    button=im.getpixel((104,473))[:3]==(255,187,126)
                    gun=min(im.getpixel((57,60))[:3])>210
                    full=min(im.getpixel((1389,785))[:3])>210
                    return (button==(name in ('title','pause')) and
                            gun==(name in ('play','shoot','reload')) and
                            (not gun or full==(name=='play')))
            # The first exterior frame compiles the full character and field
            # shaders on software GL. Keep checking the actual HUD while it loads.
            wait_until(presented,30 if name in ('play','ridge') else 10)
        try:
            wait_until(lambda: list(runtime.glob('sway-ipc*.sock')) and list(runtime.glob('wayland-?')))
            env.update(SWAYSOCK=str(next(runtime.glob('sway-ipc*.sock'))),
                       WAYLAND_DISPLAY=next(runtime.glob('wayland-?')).name)
            cursor=test_pointer(runtime/env["WAYLAND_DISPLAY"])
            # Keep a keyboard attached through pause and resume, including
            # slow software-rendered runs. The finally block releases it.
            board=sp.Popen(['wtype','-s','120000'],env=env)
            game=sp.Popen(['./run.sh'],env=env,stdout=log,stderr=log)
            wait_until(lambda:b'Rain Spire' in run('swaymsg','-t','get_tree'))
            snap('title')
            cursor('set',636,398)
            cursor('press','button1')
            cursor('release','button1')
            snap('drop')
            run('wtype','-k','Return')
            snap('play')
            cursor('press','button3')
            cursor('move',-40,6)
            cursor('press','button1')
            snap('shoot')
            cursor('release','button1')
            cursor('release','button3')
            run('wtype','-k','r','-P','w','-s','390','-p','w')
            snap('reload')
            run('wtype','-k','Escape')
            snap('pause')
            run('wtype','-k','Return','-k','h')
            snap('resume')
            assert game.poll() is None
            run('wtype','-k','Escape','-s','150','-k','Escape')
            assert game.wait(timeout=15)==0
            # Press and release in one batch. Reading global modifier
            # state after polling can turn this into an ordinary K.
            game=sp.Popen(['./run.sh','--mute'],env=env,stdout=log,stderr=log)
            wait_until(lambda:b'Rain Spire' in run('swaymsg','-t','get_tree'))
            snap('title')
            run('wtype','-M','shift','-k','k','-m','shift')
            snap('ridge')
            with Image.open(root/'native-ridge.png') as im:
                # From the 171 m start the crest crosses the top fifth
                # of the view. Sample on either side, below the HUD.
                sky=ImageStat.Stat(im.crop((594,110,865,136))).mean[1]
                hill=ImageStat.Stat(im.crop((594,231,865,257))).mean[1]
                assert sky-hill>65, 'Shift+K started on the flat instead of the ridge'
            run('wtype','-k','Escape','-s','150','-k','Escape')
            assert game.wait(timeout=15)==0
            print('Window opened and closed normally. Frames in build/native-*.png')
        finally:
            if game and game.poll() is None:
                game.terminate()
                game.wait(timeout=5)
            if "board" in locals():
                board.terminate()
                board.wait(timeout=5)
            sway.terminate()
            sway.wait(timeout=5)
            log.close()


if __name__=='__main__':
    main()
