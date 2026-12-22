from pathlib import Path
import json, os, subprocess, tempfile, struct, math
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    (root/'เอกสาร demo').mkdir()
    (root/'เอกสาร demo.txt').touch()
    (root/'.demo-hidden').touch()
    (root/'demo ; touch sentinel').touch()
    def find(query):
        return json.loads(subprocess.check_output(['home/.local/bin/vela-find',query],env=dict(os.environ, HOME=tmp)))
    assert len(find('demo'))==3
    assert len(find('file:demo'))==2
    assert find('folder:เอกสาร')[0]['icon']=='folder'
    assert find('file:เอกสาร')[0]['name']=='เอกสาร demo.txt'
    assert find('file:; touch')[0]['localPath']==str(root/'demo ; touch sentinel')
    assert not find('file:')
    def setting(*args):
        return subprocess.check_output(['home/.local/bin/desktop-set',*args],env=dict(os.environ,HOME=tmp))
    for v in ['on','off']:
        setting('dock-screen','eDP-1','dock','launcherBlur',v)
        assert json.loads(setting('state'))['dockDisplays']['eDP-1']['launcherBlur']==(v=='on')
    exe = root/'viz'
    subprocess.run(['cc','-Wall','-Wextra','native/visualizer.c','-o',exe,'-lcava','-lpulse-simple','-lm'],check=True)
    pcm = b''.join(struct.pack('<h',int(12000*math.sin(i*2*math.pi*440/48000))) for i in range(48000))
    frames=subprocess.check_output([exe,'--stdin'],input=pcm+bytes(96000*2)).splitlines()
    levels=[list(map(int,line.split(b';'))) for line in frames]
    assert all(len(row)==64 and min(row)>=0 and max(row)<=100 for row in levels)
    assert any(max(row)>0 for row in levels[:30]) and max(levels[-1])==0
    print('File and folder search, per-display blur and 64-band audio test passed')
