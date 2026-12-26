#!/usr/bin/env python3
# order.py DDCTL [--write]: put the functions of ddctl in the order in which commands need them, so that bash reads only a part of the file.
# Tier 1 has all functions that the most frequent commands can reach, then an early exit for these commands. Tier 2 is the same for the next ones.
# "Can reach" is counted by names: each function whose name is anywhere in the text of a function that is reached. That is never too few.
# --check: only verify that each early exit comes after all functions that its commands can reach (exit 1 when not).
import re,sys,subprocess
T1='log timer step task claim progress wait checkpoint ticket route'.split(); T2='keep begin ran undo index team seal snapshot yield pause release state accept workers prefs model'.split()
p=sys.argv[1]; s=open(p).read(); L=s.split('\n')
def ends(t):
    if subprocess.run(['bash','-n'],input=t,capture_output=True,text=True).returncode: return False
    m=re.search(r"<<'?([A-Z]+)'?",t); return not m or ('\n'+m.group(1)+'\n') in t+'\n'
fns={}; order=[]; other=[]; i=0; pend=[]
while i<len(L):
    m=re.match(r'^([A-Za-z_0-9]+)\(\)',L[i])
    if m and L[i].find('(){')>0 or (m and '(){' in L[i]):
        j=i
        while not ends('\n'.join(L[i:j+1])): j+=1
        fns[m.group(1)]=(i,j); order.append(('fn',m.group(1),i,j)); i=j+1
    else: order.append(('ln',L[i],i,i)); i+=1
text={n:'\n'.join(L[a:b+1]) for n,(a,b) in fns.items()}
def code(t): return '\n'.join(re.sub(r'(^|\s)#\s.*','',x) for x in t.split('\n'))
tok={n:set(re.findall(r'[A-Za-z_0-9]+',code(t))) for n,t in text.items()}
def reach(roots):
    seen=set(); st=[r for r in roots]
    while st:
        x=st.pop()
        if x in seen: continue
        seen.add(x); st+=[y for y in tok[x]&set(fns) if y not in seen]
    return seen
names=set(fns)|{'PREFS_AWK'}
def cmds(t): return ['cmd_'+c.replace('-','_') for c in t]
def base(): return [x for x in tok.get('run_cmd',set())&set(fns) if not x.startswith('cmd_') and x!='run_cmd'] if 'run_cmd' in fns else ['die','find_root','need_marker','pin','prefs_load','args_ok','calls_bump']
if '--fix' in sys.argv:   # move each function that an early exit needs, and that stands after it, to the place just before that exit
    k=next(i for i,l in enumerate(L) if l=='# early exit 1: bash reads no further for these commands'); k2=next(i for i,l in enumerate(L) if l=='# early exit 2')
    r1=reach(base()+cmds(T1))-{'run_cmd'}; r2=reach(base()+cmds(T1+T2))-{'run_cmd'}; mv1=[n for n in fns if n in r1 and fns[n][0]>k]; mv2=[n for n in fns if n in r2 and n not in mv1 and fns[n][0]>k2]
    r0=fns['run_cmd'][0]; gone=set(); out=[]
    for n in mv1+mv2: gone|=set(range(fns[n][0],fns[n][1]+1))
    for i,l in enumerate(L):
        if i==r0:
            for n in mv1: out+=L[fns[n][0]:fns[n][1]+1]
        if i==k2:
            for n in mv2: out+=L[fns[n][0]:fns[n][1]+1]
        if i not in gone: out.append(re.sub(r'^case "\$CMD" in [a-z|-]+\) run_cmd "\$@"; exit;; esac',lambda m:'case "$CMD" in '+('|'.join(T1) if i<k2 else '|'.join(T2))+') run_cmd "$@"; exit;; esac',l))
    open(p,'w').write('\n'.join(out)); print('moved:',mv1+mv2); sys.exit()
if '--check' in sys.argv:
    bad=0; pos={n:a for n,(a,b) in fns.items()}; seen=0
    if 'PREFS_AWK' not in pos:
        for k,l in enumerate(L):
            if l.startswith("PREFS_AWK='"): pos['PREFS_AWK']=k
    for k,l in enumerate(L):
        m=re.match(r'^case "\$CMD" in ([a-z|-]+)\) run_cmd "\$@"; exit;; esac',l)
        if not m: continue
        seen+=1; r=reach(base()+cmds(m.group(1).split('|')))-{'run_cmd'}
        for n in sorted(r):
            if pos.get(n,0)>k: print('%s is defined after the early exit of line %d, which needs it' % (n,k+1)); bad+=1
        if any('PREFS_AWK' in text[n] for n in r if n in text) and pos.get('PREFS_AWK',0)>k: print('PREFS_AWK comes after the early exit of line %d' % (k+1)); bad+=1
    if not seen: print('there is no early exit'); bad+=1
    sys.exit(1 if bad else 0)
if '--write' in sys.argv:
    assert 'run_cmd' not in fns
    # items: a function with the comment lines right above it, a loose statement with its comments, the long awk text, and the dispatcher at the end
    cut=next(k for k,l in enumerate(L) if l.startswith('CMD="${1:-help}"')); items=[]; pend=[]; k=0; head=[]
    while L[k].startswith('#') : head.append(L[k]); k+=1
    byline={a:n for n,(a,b) in fns.items()}
    while k<cut:
        l=L[k]
        if k in byline: n=byline[k]; b=fns[n][1]; items.append(('fn',n,pend+L[k:b+1])); pend=[]; k=b+1; continue
        if l.startswith("PREFS_AWK='"):
            e=k
            while not L[e].endswith("}'"): e+=1
            items.append(('fn','PREFS_AWK',pend+L[k:e+1])); pend=[]; k=e+1; continue
        if l.startswith('# ----------'): pend=[]; k+=1; continue      # the old section lines
        if l.startswith('#') : pend.append(l); k+=1; continue
        if not l.strip(): 
            if pend: items.append(('st',None,pend)); pend=[]
            k+=1; continue
        items.append(('st',None,pend+[l])); pend=[]; k+=1
    if pend: items.append(('st',None,pend))
    r1=reach(base()+cmds(T1)); r2=reach(base()+cmds(T1+T2))-r1; r3=set(fns)-r1-r2
    aw=2 if any('PREFS_AWK' in text[n] for n in r2) else 3
    if any('PREFS_AWK' in text[n] for n in r1): aw=1
    def tier(n): return aw if n=='PREFS_AWK' else 1 if n in r1 else 2 if n in r2 else 3
    st=[x for x in items if x[0]=='st' and any(not y.startswith('#') for y in x[2])]; notes=[x for x in items if x[0]=='st' and all(y.startswith('#') for y in x[2])]
    out=head+['# The functions stand in the order in which commands need them (order.py). bash reads the file from the top, so the most frequent commands run and end',
      '# before bash reads the rest: see "early exit". selfcheck.sh proves that no command ends before a function that it can reach.']
    k0=[x for x in st if x[2][-1].startswith(('DDCTL_VERSION','set -u','export LC_ALL','unset CDPATH'))]; st=[x for x in st if x not in k0]
    for x in k0: out+=x[2]
    out+=['CMD="${1:-help}"; [ $# -gt 0 ] && shift','case "$CMD" in version) echo "ddctl $DDCTL_VERSION"; exit;; esac','','# ---------- values that the functions share ----------']
    for x in st: out+=x[2]
    out+=['','# ---------- part 1: all that '+', '.join(T1)+' can reach ----------']
    for x in notes: out+=x[2]
    for x in items:
        if x[0]=='fn' and tier(x[1])==1: out+=x[2]
    D=L[cut:]; b0=next(i for i,l in enumerate(D) if l.startswith('case "$CMD" in')); boot=D[1:b0]; h0=next(i for i,l in enumerate(D) if l.startswith('  help|')); g=next(i for i,l in enumerate(D) if l.startswith('  *) find_root')); end=max(i for i,l in enumerate(D) if l=='esac')
    body=D[g:end]; body[0]=body[0].replace('  *) find_root','     find_root',1); assert body[-1].endswith('esac;;'),body[-1]; body[-1]=body[-1][:-2]
    out+=['run_cmd(){ # run_cmd ARGS...: find the folder, check the words, and run the command in CMD']+body+['}']+boot
    out+=['# early exit 1: bash reads no further for these commands','case "$CMD" in '+'|'.join(T1)+') run_cmd "$@"; exit;; esac','','# ---------- part 2: all that '+', '.join(T2)+' can reach ----------']
    for x in items:
        if x[0]=='fn' and tier(x[1])==2: out+=x[2]
    out+=['# early exit 2','case "$CMD" in '+'|'.join(T2)+') run_cmd "$@"; exit;; esac','','# ---------- part 3: the rest ----------']
    for x in items:
        if x[0]=='fn' and tier(x[1])==3: out+=x[2]
    out+=['case "$CMD" in']+D[h0:g]+['  *) run_cmd "$@";;','esac','']
    # nothing may get lost: the same functions with the same text, and each other line
    t='\n'.join(out); open(p,'w').write(t); print('part 1: %d functions, part 2: %d, part 3: %d, %d bytes'%(len(r1),len(r2),len(r3),len(t))); sys.exit()
print(__doc__)
