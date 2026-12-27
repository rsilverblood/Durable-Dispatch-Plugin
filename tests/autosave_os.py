#!/usr/bin/env python3
"""autosave_os.py [--claude]: do the extra plugin Durable Dispatch Autosave, the undo and one job work on this system (Windows with Git Bash, macOS, Linux)?
It uses invented files in a new temporary folder, and deletes that folder at the end. With --claude, the real Claude Code also runs the hook. A small stand-in on this
computer takes the place of the model, so that no sign-in and no key is necessary. Exit code 1: a check failed."""
import hashlib, http.server, json, os, platform, shutil, subprocess, sys, tempfile, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); WIN = os.name == 'nt'; MAC = sys.platform == 'darwin'
def first(*p): return next((x for x in p if x and os.path.isfile(x)), None)
DDCTL = first(os.path.join(ROOT, 'plugin/skills/durable-dispatch/scripts/ddctl')); PLUG = os.path.join(ROOT, 'autosave'); HOOK = os.path.join(PLUG, 'hooks', 'save-before-edit.sh')
BASH = first(os.environ.get('CLAUDE_CODE_GIT_BASH_PATH'), r'C:\Program Files\Git\bin\bash.exe') if WIN else first('/bin/bash', '/usr/bin/bash')
sys.stdout.reconfigure(encoding='utf-8', errors='replace'); W = os.path.realpath(tempfile.mkdtemp(prefix='ddos.')); U = os.path.join(W, 'user'); R = os.path.join(U, 'Durable-Dispatch'); P = os.path.join(U, 'code', 'my shop'); N = {'ok': 0, 'FAIL': 0}
def fs(p): return p.replace('\\', '/')
def env(**k):
    e = {a: b for a, b in os.environ.items() if a not in ('HOME', 'DD_ROOT') and not a.startswith('CLAUDE')}
    if WIN: d, t = os.path.splitdrive(U); e.update(USERPROFILE=U, HOMEDRIVE=d, HOMEPATH=t)
    else: e['HOME'] = U
    if MAC: e['PATH'] = '/bin:/usr/bin:' + e['PATH']      # the bash 3.2 of macOS, and not a newer one
    e.update({a: b for a, b in k.items() if b is not None}); return e
def sh(cmd, inp=None, cwd=None, **k):
    r = subprocess.run([BASH, '-c', cmd], input=inp, capture_output=True, cwd=cwd or W, env=env(**k), timeout=120); return r.returncode, (r.stdout + r.stderr).decode('utf-8', 'replace').strip()
def dd(*a): return sh('bash "$HOME/Durable-Dispatch/bin/ddctl" ' + ' '.join('"%s"' % x for x in a))
S = '$HOME/code/my shop'      # the project as the shell shows it (on Windows /c/Users/..., because ddctl refuses C:/ for its own folder)
def check(name, ok, info=''):
    N['ok' if ok else 'FAIL'] += 1; print('  ok   ' + name if ok else '  FAIL ' + name + ' | ' + str(info)[:700], flush=True)
def put(f, b):
    p = os.path.join(P, *f.split('/')); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(b); return p
def tree():
    return {fs(os.path.relpath(os.path.join(r, f), P)): hashlib.sha256(open(os.path.join(r, f), 'rb').read()).hexdigest()[:10] for r, _, x in os.walk(P) for f in x}
ODD = "docs/it's a b\u00e4r [1].txt"
def fresh():
    shutil.rmtree(P, ignore_errors=True); shutil.rmtree(os.path.join(R, 'projects', 'my-shop'), ignore_errors=True)
    put('index.html', b'<h1>Shop</h1>\n'); put('src/app.py', b'PRICE = 4\r\nNAME = 1\r\n'); put(ODD, '\u00e4\n'.encode()); put('nb.ipynb', b'{"cells":[]}'); put('.env', b'KEY=1\n'); return tree()
def hook(f, req='r1', ses='s1', tool='Edit', proj=None, native=True):
    p = f if os.path.isabs(f) else os.path.join(P, *f.split('/')); t = {'notebook_path' if tool == 'NotebookEdit' else 'file_path': p}
    d = {'session_id': ses, 'transcript_path': os.path.join(W, 't.jsonl'), 'cwd': proj or P, 'prompt_id': req, 'permission_mode': 'default', 'hook_event_name': 'PreToolUse', 'tool_name': tool, 'tool_input': dict(t, content='a "file_path":"x" text'), 'tool_use_id': 'toolu_1'}
    c, o = sh('bash "%s"' % fs(HOOK), json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode(), cwd=P, CLAUDE_PROJECT_DIR=proj or P, CLAUDE_PLUGIN_DATA=os.path.join(W, 'data')); return c, o
def msg(o):
    try: x = json.loads(o); return x['systemMessage'] if x['systemMessage'] == x['hookSpecificOutput']['additionalContext'] else 'two texts'
    except (ValueError, KeyError): return 'NO JSON: ' + o
def part_hook():
    print('PART 1: the hook, with the data that Claude Code sends'); t0 = fresh(); r = hook('index.html'); check('an edit saves the file, and the hook is silent', r == (0, ''), r); put('index.html', b'changed\n')
    r = [hook('src/app.py'), hook(ODD), hook('nb.ipynb', tool='NotebookEdit'), hook('new/deep/n.txt', tool='Write'), hook('index.html')]; check('names with a space, a quote, an umlaut and brackets, a notebook and a new file', all(x == (0, '') for x in r), r)
    put('src/app.py', b'PRICE = 5\n'); put(ODD, b'x'); put('nb.ipynb', b'{}'); put('new/deep/n.txt', b'n'); put('index.html', b'again\n'); c, o = dd('undo', S, '--list'); check('all edits of one request are one change', o.count('UNDO_POINT') == 1 and 'files=5' in o, o)
    c, o = dd('undo', S, '--show'); check('the look before the undo counts each file', c == 0 and o.count('CHANGES') == 4 and o.count('GOES_AWAY') == 1, o); c, o = dd('undo', S); check('the undo brings back each file exactly, also with Windows line ends', c == 0 and tree() == t0, (o, tree(), t0))
    fresh(); x = os.path.join(P, 'index.html'); y = x[0].swapcase() + x[1:] if WIN else os.path.join(os.path.dirname(P), 'My Shop', 'index.html') if MAC else x; r = hook(y, req='r2'); c, o = dd('undo', S, '--list'); check('another letter case in the path (%s) is the same file' % ('the drive' if WIN else 'the folder' if MAC else 'not on Linux'), r == (0, '') and 'files=1' in o, (y, r, o))
    if WIN: fresh(); r = hook(fs(x), req='r3'); c, o = dd('undo', S, '--list'); check('a Windows path with / is read too', r == (0, '') and 'files=1' in o, (r, o))
    r = hook('.env', req='r4'); check('a protected file is named', r[0] == 0 and '.env has a protected name' in msg(r[1]), r); check('and it gets no copy', not [f for a, _, z in os.walk(R) for f in z if f == '.env'])
    z = os.path.join(W, 'other.txt'); open(z, 'w').write('o'); r = hook(z, ses='s5'); check('a file outside of the project is named', 'outside of the project folder' in msg(r[1]), r); r = hook(z, ses='s5'); check('and only one time in a session', r == (0, ''), r); r = hook('index.html', ses='s6', proj=U); check('a session in the user folder says so', 'runs in your user folder' in msg(r[1]), r)
    os.rename(R, R + '-away'); r = hook('index.html', ses='s7'); os.rename(R + '-away', R); check('with no setup, the user hears of it', 'Do the setup first' in msg(r[1]), r)
    fresh(); [put('f%d.txt' % i, b'%d' % i) for i in range(8)]; T = [threading.Thread(target=hook, args=('f%d.txt' % i, 'r8')) for i in range(8)]; [t.start() for t in T]; [t.join() for t in T]; c, o = dd('undo', S, '--list'); check('eight edits at the same moment are one change', o.count('UNDO_POINT') == 1 and 'files=8' in o, o)
def part_ddctl():
    print('PART 2: the undo of the main plugin'); t0 = fresh(); c, o = dd('keep', S, 'index.html', '--note', 'a new title'); check('keep saves a file', c == 0 and 'KEPT' in o, o); put('index.html', b'x\n'); c, o = dd('undo', S); check('undo brings it back', c == 0 and tree() == t0, o)
    c, o = dd('keep', S, '--all'); check('keep --all saves the folder', c == 0 and 'files=4' in o and 'NOT_KEPT' in o, o); put('index.html', b'y\n'); os.remove(os.path.join(P, 'src', 'app.py')); put('gen/new.txt', b'n'); c, o = dd('undo', S); check('the undo of a folder asks first', c == 5 and 'FOLDER_POINT' in o, (c, o)); c, o = dd('undo', S, '--force', '--new'); check('after the yes, the folder is as before', c == 0 and tree() == t0, (o, tree()))
    n = o.split('TO_TAKE_THIS_BACK ddctl undo PROJECT_DIR ')[-1].split()[0] if 'TO_TAKE_THIS_BACK' in o else 'x'; li = dd('undo', S, '--list')[1]; c, o = dd('undo', S, n); check('the list of changes names the undo and the way back', 'UNDONE_POINT' in li and li.splitlines()[0].split()[-1] == n, li); check('an undo can be taken back', c == 0 and open(os.path.join(P, 'index.html'), 'rb').read() == b'y\n' and not os.path.exists(os.path.join(P, 'src', 'app.py')), o)
    if WIN: fresh(); c, o = dd('keep', fs(P), 'index.html'); d, x = dd('undo', S, '--list'); check('a project given as C:/... is the same project', c == 0 and x.count('UNDO_POINT') == 1, (o, x))
    dd('prefs', 'set', 'plan', 'max5'); c, o = dd('init-root', '$HOME/Durable-Dispatch'); check('a second setup finds the first one and keeps its values', c == 0 and 'SETUP_FOUND' in o and 'The plan is max5' in o, o)
def part_job():
    print('PART 3: one job of the main plugin, from the ticket to the rollback'); t0 = fresh(); J = '20270101-1000-a'; D = os.path.join(R, 'projects', 'my-shop', 'jobs', J); h = lambda b: hashlib.sha256(b).hexdigest(); old = open(os.path.join(P, 'index.html'), 'rb').read(); new = b'<h1>Tea</h1>\r\n'; ab = b'\xc3\xa4 new\n'; gone = open(os.path.join(P, 'nb.ipynb'), 'rb').read()
    c, o = dd('init', 'my-shop', S); c2, o2 = dd('ticket', 'my-shop', J, '--goal', 'a new title', '--scope', '*', '--done', 'true', '--venue', 'desktop', '--model', 'haiku', '--issuer', 'cloud-x'); c3, o3 = dd('claim', 'my-shop', J, 'cloud-w', '30'); check('a project, a ticket and a claim', c == c2 == c3 == 0, (o, o2, o3))
    for f, b in (('index.html', new), (ODD.replace('[1]', 'two'), ab)): x = os.path.join(D, 'files', *f.split('/')); os.makedirs(os.path.dirname(x), exist_ok=True); open(x, 'wb').write(b)
    open(os.path.join(D, 'CHANGES.txt'), 'w', encoding='utf-8', newline='\n').write('MODIFY %s %s index.html\nNEW - %s %s\nDELETE %s - nb.ipynb\n' % (h(old), h(new), h(ab), ODD.replace('[1]', 'two'), h(gone))); open(os.path.join(D, 'PROPOSAL.md'), 'w', newline='\n').write('# Proposal\nA new title.\n')
    c, o = dd('seal', 'my-shop', J, '0', '--holder', 'cloud-w'); check('the seal', c == 0, o); c, o = dd('apply', 'my-shop', J, S, '--holder', 'desktop-a', '--minutes', '30'); t1 = tree(); check('the apply changes, makes and removes the right files', c == 0 and t1.get('index.html') == h(new)[:10] and t1.get(ODD.replace('[1]', 'two')) == h(ab)[:10] and 'nb.ipynb' not in t1 and len(t1) == len(t0), (o, t1))
    c, o = dd('rollback', 'my-shop', J, S, 'a test failed', '--holder', 'desktop-a'); check('the rollback brings back each file exactly', c == 0 and tree() == t0, (o, tree(), t0)); c, o = dd('index', 'my-shop'); check('the list of open work names the job', c == 0 and J in o, o)
def part_time():
    print('PART 4: time'); fresh(); [put('t%d.txt' % i, b'%d' % i) for i in range(30)]
    def med(f, n=11):
        x = []
        for i in range(n): a = time.perf_counter(); f(i); x.append((time.perf_counter() - a) * 1000)
        return sorted(x)[n // 2]
    hook('index.html', 'w'); print('  medians of 11, in ms: start of bash alone %d | first edit of a request %d | a next file %d' % (med(lambda i: sh('true')), med(lambda i: hook('t1.txt', 'a%d' % i)), med(lambda i: hook('t%d.txt' % (i + 10), 'b'))))
def part_claude():
    print('PART 5: the real Claude Code runs the hook'); exe = shutil.which('claude'); check('Claude Code is there', bool(exe));
    if not exe: return
    print('  version', subprocess.run([exe, '--version'], capture_output=True, text=True).stdout.strip()); t0 = fresh(); j = lambda f: os.path.join(P, *f.split('/')); seen = []
    steps = [('Read', {'file_path': j('index.html')}), ('Edit', {'file_path': j('index.html'), 'old_string': 'Shop', 'new_string': 'Tea'}), ('Read', {'file_path': j(ODD)}), ('Write', {'file_path': j(ODD), 'content': 'new text\n'}), ('Write', {'file_path': j('new/n.txt'), 'content': 'n\n'}), ('Read', {'file_path': j('.env')}), ('Edit', {'file_path': j('.env'), 'old_string': 'KEY=1', 'new_string': 'KEY=2'})]
    class Model(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a): pass
        def do_GET(self): self.send_response(200); self.end_headers(); self.wfile.write(b'{}')
        do_HEAD = do_GET
        def do_POST(self):
            b = json.loads(self.rfile.read(int(self.headers.get('content-length', 0))) or b'{}'); m = b.get('messages', [])
            if 'count_tokens' in self.path: self.send_response(200); self.end_headers(); self.wfile.write(b'{"input_tokens":1}'); return
            n = sum(1 for x in m if x['role'] == 'user' and isinstance(x['content'], list) for c in x['content'] if c.get('type') == 'tool_result') if b.get('tools') else 99; seen.append(json.dumps(m[-1], ensure_ascii=False)) if m else None; go = n < len(steps)
            ev = [('message_start', {'message': {'id': 'msg_%d' % n, 'type': 'message', 'role': 'assistant', 'model': b.get('model', 'x'), 'content': [], 'stop_reason': None, 'stop_sequence': None, 'usage': {'input_tokens': 1, 'output_tokens': 1}}}),
                  ('content_block_start', {'index': 0, 'content_block': {'type': 'tool_use', 'id': 'toolu_%d' % n, 'name': steps[n][0], 'input': {}} if go else {'type': 'text', 'text': ''}}), ('content_block_delta', {'index': 0, 'delta': {'type': 'input_json_delta', 'partial_json': json.dumps(steps[n][1])} if go else {'type': 'text_delta', 'text': 'done'}}),
                  ('content_block_stop', {'index': 0}), ('message_delta', {'delta': {'stop_reason': 'tool_use' if go else 'end_turn', 'stop_sequence': None}, 'usage': {'output_tokens': 1}}), ('message_stop', {})]
            self.send_response(200); self.send_header('content-type', 'text/event-stream'); self.end_headers()
            for t, x in ev: self.wfile.write(('event: %s\ndata: %s\n\n' % (t, json.dumps({'type': t, **x}))).encode())
    s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Model); threading.Thread(target=s.serve_forever, daemon=True).start()
    e = env(CLAUDE_CONFIG_DIR=os.path.join(W, 'config'), ANTHROPIC_BASE_URL='http://127.0.0.1:%d' % s.server_port, ANTHROPIC_API_KEY='stand-in', NO_PROXY='127.0.0.1', CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC='1', IS_SANDBOX='1')
    r = subprocess.run([exe, '-p', 'change the files', '--plugin-dir', PLUG, '--permission-mode', 'acceptEdits', '--allowedTools', 'Read,Edit,Write', '--output-format', 'stream-json', '--verbose', '--include-hook-events'], cwd=P, env=e, capture_output=True, timeout=240, stdin=subprocess.DEVNULL); out = r.stdout.decode('utf-8', 'replace')
    t1 = tree(); hooks = [json.loads(l) for l in out.splitlines() if l.startswith('{') and '"hook_response"' in l]; check('Claude Code changed the four files', r.returncode == 0 and 'new/n.txt' in t1 and all(t1.get(f) != t0[f] for f in ('index.html', ODD, '.env')), (r.returncode, r.stderr.decode('utf-8', 'replace')[-400:], out[-500:]))
    check('it ran the hook before each of the four edits, with no error', len([h for h in hooks if h.get('hook_event') == 'PreToolUse' and h.get('exit_code') == 0]) == 4, [(h.get('hook_name'), h.get('exit_code'), (h.get('stderr') or '')[:200], (h.get('stdout') or '')[:200]) for h in hooks]); check('the model hears that .env has no copy', any('autosave' in x and '.env' in x for x in seen))
    c, o = dd('undo', S, '--list'); check('the edits are one change', o.count('UNDO_POINT') == 1 and 'files=3' in o, o); c, o = dd('undo', S); t2 = tree(); check('the undo brings back all but .env', c == 0 and {k: v for k, v in t2.items() if k != '.env'} == {k: v for k, v in t0.items() if k != '.env'}, (o, t2))
def main():
    os.makedirs(os.path.join(R, 'bin')); shutil.copy(DDCTL, os.path.join(R, 'bin', 'ddctl')); print('SYSTEM', platform.platform(), '| python', platform.python_version(), '|', sh('echo "bash $BASH_VERSION $OSTYPE"')[1], '|', BASH); c, o = dd('init-root', '$HOME/Durable-Dispatch'); check('the setup of the records works', c == 0 and os.path.isfile(os.path.join(R, 'PREFERENCES.md')), o)
    for f in [part_hook, part_ddctl, part_job, part_time] + ([part_claude] if '--claude' in sys.argv else []):
        try: f()
        except Exception as x: check(f.__name__ + ' ran to its end', False, repr(x))
    print('RESULT: %d passed, %d failed' % (N['ok'], N['FAIL'])); return 1 if N['FAIL'] else 0
if __name__ == '__main__':
    try: rc = main()
    finally: shutil.rmtree(W, ignore_errors=True)
    sys.exit(rc)
