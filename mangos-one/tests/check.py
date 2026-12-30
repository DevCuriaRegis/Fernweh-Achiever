"""Offline 8606 UI and protocol regression checks. Run inside the R2 folder."""
from pathlib import Path
from subprocess import run
import xml.etree.ElementTree as ET

lua = 'lua5.1'
luac = 'luac5.1'
root = Path('Achiever')
tests = Path(__file__).resolve().parent
target = (root/'Target.lua').read_text()
assert 'mode = "token"' in target and 'origin = "CHAT_MSG_ADDON"' in target and 'trace = false' in target
for line in (root/'Achiever.toc').read_text().splitlines():
    if line and not line.startswith('#'):
        assert (root/line.replace(chr(92),'/')).is_file(), line
sources = list(root.rglob('*.lua'))
run([luac,'-p',*sources],check=True)
handlers = []
xml = list(root.rglob('*.xml'))
for path in xml:
    for node in ET.parse(path).iter():
        tag = node.tag.split('}')[-1]
        if tag in ('Include','Script') and 'file' in node.attrib:
            assert (root/node.attrib['file']).is_file()
        if (tag.startswith('On') or tag=='Binding') and node.text and node.text.strip():
            handlers.append('do local function f(self,...)\n'+node.text+'\nend end\n')
run([luac,'-p','-'],input=''.join(handlers),text=True,check=True)
print('PASS',len(sources),'Lua files,',len(xml),'XML files,',len(handlers),'inline bodies',flush=True)
button = ET.parse(root/'Achiever.xml').find('{*}Button[@name="AchieverBottomButton"]')
assert button.get('parent')=='MainMenuBarArtFrame' and button.get('inherits')=='MainMenuBarMicroButton'
assert button.get('hidden')=='true' and button.find('{*}Size') is None and button.find('{*}Anchors') is None
for name,state in [('Normal','Up'),('Pushed','Down'),('Disabled','Disabled')]:
    node = button.find('{*}'+name+'Texture')
    texture = node.get('file').replace(chr(92),'/')
    assert texture=='Interface/AddOns/Achiever/textures/UI-MicroButton-Achievement-'+state
    assert node.find('{*}TexCoords') is None
    image = Path(texture.removeprefix('Interface/AddOns/')+'.blp')
    assert image.is_file()
highlight = button.find('{*}HighlightTexture')
assert highlight.get('file')==r'Interface\Buttons\UI-MicroButton-Hilight' and highlight.get('alphaMode')=='ADD'
scripts = 'local scripts={}\n'
for node in button.find('{*}Scripts'):
    scripts += 'scripts.'+node.tag.split('}')[-1]+'=function()\n'+node.text+'\nend\n'
scripts += 'assert(loadfile([=['+str(tests/"button.lua")+']=]))(scripts)\n'
run([lua,'-'],input=scripts,text=True,check=True)
run([lua,str(tests/'checks.lua')],check=True)
run(['python3','-u',str(tests/'replay.py')],check=True)
