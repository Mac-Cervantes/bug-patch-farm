import os,glob
src='src/'
def q(s):
    n=3
    while (']'+'='*n+']') in s: n+=1
    return '['+'='*n+'['+'\n'+s+']'+'='*n+']'
out=[open('tools/boottest/stubs.luau').read()]
out.append('local SOURCES={shared={},services={},client={}}')
for f in sorted(glob.glob(src+'shared/*.lua')):
    out.append('SOURCES.shared[%r]=%s'%(os.path.basename(f)[:-4], q(open(f).read())))
for f in sorted(glob.glob(src+'server/Services/*.lua')):
    out.append('SOURCES.services[%r]=%s'%(os.path.basename(f)[:-4], q(open(f).read())))
out.append('local MAINSRC=%s'%q(open(src+'server/Main.server.lua').read()))
out.append(open('tools/boottest/driver.luau').read())
open('tools/boottest/t.luau','w').write('\n'.join(out))
