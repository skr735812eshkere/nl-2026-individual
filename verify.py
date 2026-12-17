import argparse
import contextlib
import csv
from pathlib import Path
import shutil
import socket
import struct
import subprocess
import tempfile
import time
import wave
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent


def run(cwd, args, data=None, timeout=120):
    result = subprocess.run(args, cwd=cwd, input=data, text=True, encoding='utf-8', errors='replace',
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    if result.returncode:
        raise RuntimeError(f'{" ".join(args)} returned {result.returncode}\n{result.stdout}')
    return result.stdout


def expect(text, *values):
    for value in values:
        if value not in text:
            raise AssertionError(f'Expected {value!r}\n{text}')


def port(kind=socket.SOCK_STREAM):
    with socket.socket(socket.AF_INET, kind) as s:
        s.bind(('127.0.0.1', 0))
        return s.getsockname()[1]


@contextlib.contextmanager
def server(cwd, args):
    log = cwd / 'server.log'
    with log.open('wb') as stream:
        proc = subprocess.Popen(args, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT)
        try:
            end = time.monotonic() + 60
            while time.monotonic() < end:
                output = log.read_text(encoding='utf-8', errors='replace')
                if 'Listening on' in output:
                    break
                if proc.poll() is not None:
                    raise RuntimeError(output)
                time.sleep(0.1)
            else:
                raise TimeoutError(f'Server did not start\n{output}')
            yield
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()


def elixir(p):
    expect(run(p, ['elixir', 'main.exs', 'sample.txt']), '1 2\n', '1 4\n', 'Pairs: 2', 'Equal: true')
    (p / 'touch.txt').write_text('0 0 1 1\n1 0 2 1\n')
    expect(run(p, ['elixir', 'main.exs', 'touch.txt']), 'Pairs: 0', 'Equal: true')


def kotlin(p):
    run(p, ['kotlinc', 'Main.kt', '-include-runtime', '-d', 'sensors.jar'])
    expect(run(p, ['java', '-jar', 'sensors.jar', 'sample.txt']), 'median=20.5', '4=35.0', 'median=22.5', 'Outliers: none', 'median=18.0', '3=30.0')
    (p / 'one.txt').write_text('0\n5\n9\n')
    expect(run(p, ['java', '-jar', 'sensors.jar', 'one.txt']), 'median=5.0', 'median=9.0', 'Outliers: none')


def rust(p):
    run(p, ['rustc', '-O', 'main.rs', '-o', 'autocorr'])
    expect(run(p, ['./autocorr', 'sample.txt', '4']), '0: 19.000000', '1: 16.000000', '2: 10.000000', '3: 4.000000', '4: 1.000000', 'Equal: true')


def dlang(p):
    run(p, ['ldc2', '-O', 'main.d', '-of=maxima'])
    assert run(p, ['./maxima', 'sample.txt']).strip() == '0 1 0 0\n0 0 0 1\n1 0 0 0'
    (p / 'plateau.txt').write_text('3 3\n3 3\n')
    assert run(p, ['./maxima', 'plateau.txt']).strip() == '0 0\n0 0'


def haskell(p):
    expect(run(p, ['runghc', 'Main.hs', 'sample/left', 'sample/right']), 'First difference: docs/b.txt')
    expect(run(p, ['runghc', 'Main.hs', 'sample/left', 'sample/left']), 'Structures are equal')
    (p / 'sample/right/docs/b.txt').unlink()
    expect(run(p, ['runghc', 'Main.hs', 'sample/left', 'sample/right']), 'Structures are equal')
    (p / 'sample/right/docs/a.txt').unlink()
    (p / 'sample/right/docs/a.txt').mkdir()
    expect(run(p, ['runghc', 'Main.hs', 'sample/left', 'sample/right']), 'First difference: docs/a.txt')


def prolog(p):
    base = ['swipl', '-q', '-s', 'main.pl', '--']
    expect(run(p, base + ['5', '2', '3', '2', '1']), 'Ways: 5')
    expect(run(p, base + ['5', '6', '1']), 'Ways: 0')
    expect(run(p, base + ['5']), 'Ways: 1')


def julia(p):
    expect(run(p, ['julia', 'main.jl', 'sample.txt', '3']), 'Minimum: 4.0', '1-2:', '3-5:', '6-7:')
    expect(run(p, ['julia', 'main.jl', 'sample.txt', '7']), 'Minimum: 0.0')


def ocaml(p):
    run(p, ['ocamlc', 'main.ml', '-o', 'profile'])
    assert run(p, ['./profile', 'sample.txt']).strip() == '[0, 2): 3\n[2, 6): 5\n[6, 8): 3\n[8, 10): 0\n[10, 12): 1'


def ruby(p):
    expect(run(p, ['ruby', 'main.rb', 'sample.csv', 'report.csv'], '2026-12-17\n'), 'Overdue instruments: 2', '170 days', '109 days')
    with (p / 'report.csv').open() as f:
        rows = list(csv.DictReader(f))
    assert [(r['id'], r['overdue_days']) for r in rows] == [('M01', '170'), ('M03', '109')]
    expect(run(p, ['ruby', 'main.rb', 'sample.csv', 'report.csv'], '2026-06-30\n'), 'Overdue instruments: 0')


def lua(p):
    base = ['lua', 'main.lua', 'sample.txt', 'notes.tsv']
    expect(run(p, base, 'add 1 9\nImportant fragment\nlist\nquit\n'), 'The first', 'Saved', 'Important fragment')
    assert (p / 'notes.tsv').read_text() == '1\t9\tImportant fragment\n'
    expect(run(p, base, 'list\nquit\n'), '[1-9] The first | Important fragment')
    (p / 'unicode.txt').write_text('Привет мир\n', encoding='utf-8')
    expect(run(p, ['lua', 'main.lua', 'unicode.txt', 'unicode.tsv'], 'add 1 6\nTest\nlist\nquit\n'), 'Привет')


def perl(p):
    expect(run(p, ['perl', 'main.pl', 'sample.txt', 'report.txt'], '100\n110\n'), 'Missing numbers: 6')
    assert (p / 'report.txt').read_text() == 'Missing numbers: 6\n100\n102-103\n106-107\n109\n'
    expect(run(p, ['perl', 'main.pl', 'sample.txt', 'report.txt'], '104\n105\n'), 'Missing numbers: 0')


def swift(p):
    expect(run(p, ['swift', 'main.swift', 'sample.txt', 'replacements.tsv', 'output.txt']), 'Replacements: 4')
    assert (p / 'output.txt').read_text() == '[PERSON_1] работает в компании [COMPANY_1]. [PERSON_1] проверяет документы. [PERSON_1] подписала отчёт.\n'
    (p / 'boundary.txt').write_text('Анна Анна-Мария Аннаша', encoding='utf-8')
    expect(run(p, ['swift', 'main.swift', 'boundary.txt', 'replacements.tsv', 'output.txt']), 'Replacements: 2')


def erlang(p):
    run(p, ['erlc', 'temperature.erl'])
    n = port()
    with server(p, ['erl', '-noshell', '-eval', f'temperature:server({n}).']):
        with contextlib.ExitStack() as stack:
            clients = [stack.enter_context(socket.create_connection(('127.0.0.1', n), timeout=3)) for _ in range(3)]
            streams = [stack.enter_context(s.makefile('rb')) for s in clients]
            for i, threshold in enumerate([25, 35]):
                clients[i].sendall(f'SUB {threshold}\n'.encode())
                assert streams[i].readline().strip() == b'OK subscribed'
            clients[2].sendall(b'TEMP 30\n')
            assert streams[2].readline().strip() == b'OK temperature accepted'
            assert streams[0].readline().strip() == b'ALERT 30'
            clients[2].sendall(b'TEMP 40\n')
            assert streams[2].readline().strip() == b'OK temperature accepted'
            assert streams[0].readline().strip() == b'ALERT 40'
            assert streams[1].readline().strip() == b'ALERT 40'
        expect(run(p, ['erl', '-noshell', '-eval', f'temperature:client("127.0.0.1", {n}), halt().'], 'QUIT\n'), 'BYE')


def groovy(p):
    n = port(socket.SOCK_DGRAM)
    with server(p, ['groovy', 'Stations.groovy', 'server', str(n)]):
        base = ['groovy', 'Stations.groovy', 'client', '127.0.0.1', str(n)]
        expect(run(p, base + ['3', '2']), 'Request:', 'OK Central 1.000')
        expect(run(p, base + ['8', '1']), 'OK East 1.000')
    output = run(p, base + ['3', '2'])
    assert 'No response' in output or 'Server unavailable' in output


def scala(p):
    run(p, ['scalac', 'Books.scala'])
    n = port()
    with server(p, ['scala', 'Books', 'server', str(n)]):
        base = ['scala', 'Books', 'client', '127.0.0.1', str(n)]
        expect(run(p, base + ['author', 'Tolkien']), 'Found: 2', 'The Hobbit', 'The Lord of the Rings')
        expect(run(p, base + ['year', '1965']), 'Found: 1', 'Dune')
        expect(run(p, base + ['title', 'Unknown']), 'No books found')


def nim(p):
    run(p, ['nim', 'c', '-d:release', '-o:assembly', 'main.nim'])
    n = port()
    with server(p, ['./assembly', 'server', str(n)]):
        with socket.create_connection(('127.0.0.1', n), timeout=3) as a, socket.create_connection(('127.0.0.1', n), timeout=3) as b:
            with a.makefile('rb') as af, b.makefile('rb') as bf:
                assert af.readline().strip() == bf.readline().strip() == b'NEXT FRAME'
                a.sendall(b'MOTOR\r\n')
                assert af.readline().strip() == b'ERROR expected FRAME'
                a.sendall(b'FRAME\r\n')
                assert af.readline().strip() == b'OK NEXT MOTOR'
                b.sendall(b'MOTOR\r\n')
                assert bf.readline().strip() == b'ERROR expected FRAME'
        expect(run(p, ['./assembly', 'client', '127.0.0.1', str(n)], 'MOTOR\nFRAME\nMOTOR\nWIRING\nTEST\nQUIT\n'), 'ERROR expected FRAME', 'OK NEXT MOTOR', 'OK COMPLETE', 'BYE')


def clojure(p):
    expect(run(p, ['clojure', 'main.clj', 'sample.dimacs', 'output.graphml']), 'Vertices: 5 Edges: 3')
    ns = {'g': 'http://graphml.graphdrawing.org/xmlns'}
    tree = ET.parse(p / 'output.graphml')
    assert [n.attrib['id'] for n in tree.findall('.//g:node', ns)] == ['n1', 'n2', 'n3', 'n4', 'n5']
    assert len(tree.findall('.//g:edge', ns)) == 3


def fsharp(p):
    expect(run(p, ['dotnet', 'fsi', 'main.fsx', 'sample.org', 'output.ics']), 'Events: 3')
    data = (p / 'output.ics').read_bytes()
    assert data.count(b'BEGIN:VEVENT\r\n') == 3
    assert data.count(b'X-ORG-STATUS:TODO\r\n') == 2
    assert data.count(b'X-ORG-STATUS:DONE\r\n') == 1
    assert b'DTSTART;VALUE=DATE:20261218\r\n' in data
    assert b'DTEND;VALUE=DATE:20261219\r\n' in data
    assert b'SUMMARY:Review\\, revise\\; submit\r\n' in data


def scheme(p):
    expect(run(p, ['guile', 'main.scm', 'sample.pls', 'output.m3u']), 'Tracks: 3')
    assert (p / 'output.m3u').read_text() == '#EXTM3U\n#EXTINF:120,First track\nmusic/first.mp3\n#EXTINF:185,Second track\nmusic/second.mp3\n#EXTINF:-1,Radio\nhttps://example.com/radio\n'


def zig(p):
    version = run(p, ['zig', 'version']).strip()
    if version != '0.13.0':
        raise RuntimeError(f'Zig 0.13.0 required, found {version}')
    run(p, ['zig', 'build-exe', 'main.zig', '-O', 'ReleaseSafe', '-femit-bin=wav2au'])
    expect(run(p, ['./wav2au', 'sample.wav', 'output.au']), 'Sample rate: 8000 Hz', 'Samples: 4000')
    with wave.open(str(p / 'sample.wav'), 'rb') as f:
        samples = f.readframes(f.getnframes())
    data = (p / 'output.au').read_bytes()
    assert data[:24] == struct.pack('>4sIIIII', b'.snd', 24, len(samples), 3, 8000, 1)
    assert data[24:] == b''.join(samples[i:i+2][::-1] for i in range(0, len(samples), 2))


TASKS = [
    ('1.1', '1_threads/task_1_elixir', ['elixir'], elixir),
    ('1.2', '1_threads/task_2_kotlin', ['kotlinc', 'java'], kotlin),
    ('1.3', '1_threads/task_3_rust', ['rustc'], rust),
    ('1.4', '1_threads/task_4_d', ['ldc2'], dlang),
    ('2.1', '2_algorithms/task_1_haskell', ['runghc'], haskell),
    ('2.2', '2_algorithms/task_2_prolog', ['swipl'], prolog),
    ('2.3', '2_algorithms/task_3_julia', ['julia'], julia),
    ('2.4', '2_algorithms/task_4_ocaml', ['ocamlc'], ocaml),
    ('3.1', '3_io/task_1_ruby', ['ruby'], ruby),
    ('3.2', '3_io/task_2_lua', ['lua'], lua),
    ('3.3', '3_io/task_3_perl', ['perl'], perl),
    ('3.4', '3_io/task_4_swift', ['swift'], swift),
    ('4.1', '4_client_server/task_1_erlang', ['erl', 'erlc'], erlang),
    ('4.2', '4_client_server/task_2_groovy', ['groovy'], groovy),
    ('4.3', '4_client_server/task_3_scala', ['scala', 'scalac'], scala),
    ('4.4', '4_client_server/task_4_nim', ['nim'], nim),
    ('5.1', '5_convert/task_1_clojure', ['clojure'], clojure),
    ('5.2', '5_convert/task_2_fsharp', ['dotnet'], fsharp),
    ('5.3', '5_convert/task_3_scheme', ['guile'], scheme),
    ('5.4', '5_convert/task_4_zig', ['zig'], zig),
]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('tasks', nargs='*')
    parser.add_argument('--require-all', action='store_true')
    args = parser.parse_args()
    known = {task[0] for task in TASKS}
    if set(args.tasks) - known:
        parser.error('Unknown task number')
    selected = [task for task in TASKS if not args.tasks or task[0] in args.tasks]
    passed = failed = skipped = 0
    for number, path, commands, test in selected:
        missing = [command for command in commands if shutil.which(command) is None]
        if missing:
            print(f'{number} SKIP: missing {", ".join(missing)}', flush=True)
            skipped += 1
            continue
        try:
            with tempfile.TemporaryDirectory(prefix='nl-test-') as tmp:
                p = Path(tmp) / 'task'
                shutil.copytree(ROOT / path, p)
                test(p)
            print(f'{number} PASS', flush=True)
            passed += 1
        except Exception as error:
            print(f'{number} FAIL: {type(error).__name__}: {error}', flush=True)
            failed += 1
    print(f'PASS: {passed}, FAIL: {failed}, SKIP: {skipped}')
    return int(failed > 0 or (args.require_all and skipped > 0))


if __name__ == '__main__':
    raise SystemExit(main())
