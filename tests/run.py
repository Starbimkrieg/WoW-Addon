"""Runs the addon's Lua under real Lua 5.1 (pip install lupa).
Usage: python3 tests/run.py [name ...]"""
import multiprocessing, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent


def run(test):
    from lupa import lua51
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ROOT = str(ROOT)
    try:
        lua.execute(test.read_text())
        return test.name, None
    except Exception as error:
        return test.name, str(error)


if __name__ == "__main__":
    tests = sorted((ROOT / "tests").glob("test_*.lua"))
    if sys.argv[1:]:
        tests = [t for t in tests if any(name in t.name for name in sys.argv[1:])]
    with multiprocessing.Pool(len(tests)) as pool:
        results = pool.map(run, tests)
    for name, error in results:
        print("FAIL " if error else "ok   ", name, "\n" + error if error else "")
    sys.exit(any(error for _, error in results))
