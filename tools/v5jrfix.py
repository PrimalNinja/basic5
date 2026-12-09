# turns the jr instructions sjasmplus says are out of range into jp (run from src/v5)
import re,subprocess,sys,os
for it in range(6):
    p=subprocess.run([os.environ.get('SJASMPLUS','/home/claude/tools/sjasmplus/sjasmplus'),'--dirbol','--nologo','--msg=err','v5.asm'],capture_output=True,text=True,encoding='latin1')
    errs=re.findall(r'^(\S+)\((\d+)\): error: \[JR\] Target out of range',p.stdout+p.stderr,re.M)
    if not errs: break
    files={}
    for f,l in errs: files.setdefault(f,set()).add(int(l))
    for f,ls in files.items():
        path=None
        for d in ['a','b','c','d','z','common','inc','.']:
            if os.path.exists(os.path.join(d,f)): path=os.path.join(d,f); break
        L=open(path,encoding='latin1').read().split('\n')
        for n in ls:
            L[n-1]=re.sub(r'\bjr(\s+)',lambda m:'jp'+m.group(1),L[n-1],count=1)
        open(path,'w',encoding='latin1').write('\n'.join(L))
    print('fixed',len(errs))
