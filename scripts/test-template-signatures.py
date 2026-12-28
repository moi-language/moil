#!/usr/bin/env python3
"""Compile independent consumers against the project library."""
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
compiler = Path(sys.argv[1]).resolve()
library = root / 'bootstrap/library'
env = dict(os.environ, MOIL_RUNTIME_ROOT=str(root), MOIL_LIBRARY_ROOT=str(library))
fixture = root / 'bootstrap/fixtures/projects/pathTemplate'
header = (fixture / 'Main.moi').read_text().split('class Command')[0]
command = """
class Command {
    @CompilationTime(source = "spec", target = "run", pattern = "<{key:identifier}:{value:type}>", delimiter = " ")
    public static method register(spec: string, run: func(ParameterPack) -> void): void {}
}
"""
options = """
class Options {
    @CompilationTime(source = "text", target = "run", pattern = ";@{key:identifier}={value:type}?", defaultType = "string", names = "exact")
    public static method parse(text: string, run: func(bool, ParameterPack, int32) -> void): void {}
}
"""
cases = [
    ('forward', 'let useRoute = Route.POST<User>("/:n:int32", (r,n) -> {}) useRoute(HttpRequest<User>("/1", User(1)), 1)', ''),
    ('returnedArity', 'let useRoute = Route.POST<User>("/", (r) -> {}) useRoute()', 'MOIL4006'),
    ('returnedType', 'let useRoute = Route.POST<User>("/:n:int32", (r,n) -> {}) useRoute(HttpRequest<User>("/1", User(1)), "wrong")', 'MOIL4007'),
    ('format', 'let fmt = Command.register("User {name:string} has {age:int32} years", (name, age) -> { if name == "Yuri" { return age } return 0 }) return fmt("Yuri", 42)', ''),
    ('badForwarder', '', 'MOIL4062'),
    ('middle', 'Options.parse("@a;@b=int64", (flag,a,b,end) -> { let text: string = a let x: int64 = b })', ''),
    ('names', 'Options.parse("@a", (flag,b,end) -> {})', 'MOIL4062'),
    ('mixed', 'Route.POST<User>("/:id:int32", (r,id:int32) -> { let key: int32 = r.body.id })', ''),
    ('mismatch', 'Route.POST<User>("/:id:int32", (r:HttpRequest<string>,id) -> {})', 'MOIL4007'),
    ('invalidName', 'Route.POST<User>("/:4a:int32", (r,id) -> {})', 'MOIL4062'),
    ('invalidGeneric', 'Route.POST<User>("/:a:HttpRequest", (r,id) -> {})', 'MOIL4062'),
    ('excess', 'Route.POST<User>("' + ''.join(f'/:n{i}:int32' for i in range(129)) + '", (r) -> {})', 'MOIL4062'),
    ('escape', r'Route.POST<User>("/\\:literal", (r) -> {})', ''),
    ('empty', 'Route.POST<User>("/users", (r) -> {})', ''),
    ('ambiguous', '', 'MOIL4062'),
    ('unknownSource', '', 'MOIL4062'),
    ('boolean', 'Command.register("flag <on:true>", (on) -> { let enabled: bool = on })', ''),
    ('integer', 'Command.register("size <n:-2>", (n) -> { let value: int64 = n })', ''),
    ('string', 'Command.register("key <name:text>", (s) -> { let value: string = s })', ''),
    ('badInteger', 'Command.register("size <n:x>", (n) -> {})', 'MOIL4062'),
    ('arity', 'Route.POST<User>("/:id:int64", (request) -> {})', 'MOIL4006'),
    ('extra', 'Route.POST<User>("/", (request,x) -> {})', 'MOIL4006'),
    ('wrong', 'Route.POST<User>("/:id:int64", (request,id:string) -> {})', 'MOIL4007'),
    ('generic', 'Route.POST("/", (request) -> {})', 'MOIL4031'),
    ('unknown', 'Route.POST<User>("/:id:Missing", (r,x) -> {})', 'MOIL4062'),
    ('duplicate', 'Route.POST<User>("/:id:int32/:id:int64", (r,x,y) -> {})', 'MOIL4062'),
    ('invalid', 'Route.POST<User>("/:bad", (r,x) -> {})', 'MOIL4062'),
    ('dynamic', 'var path = "/users"\n Route.POST<User>(path, (r) -> {})', 'MOIL4062'),
    ('let', 'let path = "/users/:id:int64"\n Route.POST<User>(path, (r,x) -> {})', ''),
    ('concat', 'Route.POST<User>("/users" + "/:id:int64", (r,x) -> {})', ''),
    ('user', 'Route.POST<User>("/:item:User", (r,x) -> { let id: int32 = x.id })', ''),
    ('nested', 'Route.POST<User>("/:item:HttpRequest<User>", (r,x) -> { let id: int32 = x.body.id })', ''),
    ('cli', 'Command.register("create <name:string> <age:int32>", (name, age) -> { let s: string = name let a: int32 = age })', ''),
]
verbs = 'GET POST PUT DELETE PATCH CONNECT HEAD OPTIONS TRACE'.split()
for verb in verbs:
    cases.append((verb, f'HttpRoute.{verb}<User>("/:id:int32?/:next:int64", (req, id: int32, next: Option<int64>) -> {{}})', ''))
cases.extend([
    ('missingOptional', 'HttpRoute.GET<User>("/?:id:int32", (req) -> {})', 'MOIL4006'),
    ('requiredAfterBoundary', 'HttpRoute.GET<User>("/?:id:int32", (req,id:int32) -> {})', 'MOIL4007'),
    ('optionalBeforeBoundary', 'HttpRoute.PUT<User>("/:id:int32", (req,id:Option<int32>) -> {})', 'MOIL4007'),
    ('duplicateBoundary', 'HttpRoute.POST<User>("/?:a:int32?/:b:int32", (req,a,b) -> {})', 'MOIL4062'),
    ('danglingBoundary', 'HttpRoute.GET<User>("/users?", (req) -> {})', 'MOIL4062'),
    ('duplicateOptional', 'HttpRoute.GET<User>("/:id:int32?/:id:string", (req,a,b) -> {})', 'MOIL4062'),
    ('optionalOnly', 'HttpRoute.GET<User>("/users?:page:int32", (req,page) -> { let p: int32 = page.valueOr(1) })', ''),
])
failed = []
with TemporaryDirectory() as tmp:
    folder = Path(tmp)
    source = folder / 'Main.moi'
    props = (fixture / 'moilang.properties').read_text().replace('../../../library', str(library))
    (folder / 'moilang.properties').write_text(props)
    for label, body, expected in cases:
        declaration = command
        if label in ('format', 'badForwarder'):
            declaration = command.replace('<{key:identifier}:{value:type}>', '{{key:identifier}:{value:type}}')
            declaration = declaration.replace('-> void): void {}', '-> int32): func(ParameterPack) -> int32 { return run }')
            if label == 'badForwarder':
                declaration = declaration.replace('return run', 'return (v: ParameterPack) -> { return 0 }')
        if label == 'ambiguous':
            declaration = command.replace('}:{', '}{')
        if label == 'unknownSource':
            declaration = command.replace('"spec"', '"missing"')
        if label in ('integer', 'boolean', 'string', 'badInteger'):
            kind = 'integer' if label == 'badInteger' else label
            declaration = command.replace('value:type', 'value:' + kind)
        tail = '' if label == 'format' else 'return 42'
        imports = ''
        if 'HttpRoute.' in body:
            imports = 'import moilang.library.net.routing.HttpRoute\nimport moilang.library.core.Option\n'
        source.write_text(header.replace('class User', imports + 'class User') + declaration + options + 'func main(): int32 {\n    ' + body + '\n    ' + tail + '\n}\n')
        out = folder / 'test.mlbc'
        out.unlink(missing_ok=True)
        result = subprocess.run([compiler,'build',source,'-o',out],env=env,capture_output=True,text=True,timeout=30)
        log = result.stdout + result.stderr
        ok = result.returncode > 0 and expected in log if expected else result.returncode == 0
        if ok and not expected:
            ok = subprocess.run([compiler,out,'run'],env=env,timeout=30).returncode == 42
        if not ok:
            failed.append(label)
            print(label, result.returncode, log[-440:])
print(len(cases)-len(failed), 'passed of', len(cases), failed)
if failed:
    sys.exit(1)

# Compare the same CLI callback with and without the splice. Keep imports
# identical so unrelated library inclusion cannot mask lowering differences.
with TemporaryDirectory() as tmp:
    folder = Path(tmp)
    (folder / 'moilang.properties').write_text(props)
    entry = folder / 'Main.moi'
    main = (fixture / 'Main.moi').read_text()
    inferred = main[:main.index('func main()')] + 'func main(): int32 {\n' + main[main.index('    let run ='):]
    inferred = '\n'.join(line for line in inferred.splitlines() if 'import moilang.library.net.routing.' not in line)
    explicit = '\n'.join(line for line in inferred.splitlines() if '@CompilationTime' not in line)
    explicit = explicit.replace('func(ParameterPack)', 'func(string, int32)').replace(
        '(name, age) ->', '(name: string, age: int32) ->')
    for name, program in [('inferred', inferred), ('explicit', explicit)]:
        entry.write_text(program + '\n')
        image = folder / (name + '.mlbc')
        subprocess.run([compiler, 'build', entry, '-O2', '-o', image], env=env, check=True, timeout=30)
        if subprocess.run([compiler, image, 'run'], env=env, timeout=30).returncode != 42:
            sys.exit(name + ' callback returned an unexpected result')
    if (folder / 'inferred.mlbc').read_bytes() != (folder / 'explicit.mlbc').read_bytes():
        sys.exit('callback bytecode differs from explicit signature')
    print('CLI callback bytecode identical at -O2')


for project in ['pathTemplate', 'httpRoute']:
    with TemporaryDirectory() as tmp:
        entry = fixture.parent / project / 'Main.moi'
        image = Path(tmp) / 'fixture.mlbc'
        subprocess.run([compiler, 'build', entry, '-O2', '-o', image], env=env, check=True, timeout=30)
        if subprocess.run([compiler, image, 'run'], env=env, timeout=30).returncode != 42:
            sys.exit(project + ' fixture failed')
        print(project, 'VM passed')
