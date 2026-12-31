"""국립해양조사원 고·저조 예보를 받아 앱에 담을 파일(Haeru/Resources/korea-tides.json)을 만든다.

쓰는 법: python3 tools/fetch_tides.py 20261230 20271231
인증키는 ~/.config/haeru/data-go-kr.key 에서 읽는다. 레포와 앱에는 넣지 않는다.
하루 한도(10,000번)에 걸리면 멈춘다. 다시 부르면 남은 날만 이어서 받는다.
"""
import concurrent.futures as cf, datetime as dt, json, pathlib, re, sys, threading, time
import urllib.error, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE = pathlib.Path.home() / "Library/Caches/haeru-tides"
OUT = ROOT / "Haeru/Resources/korea-tides.json"
URL = "https://apis.data.go.kr/1192136/tideFcstHghLw/GetTideFcstHghLwApiService?"
KEY = urllib.parse.unquote((pathlib.Path.home() / ".config/haeru/data-go-kr.key").read_text().strip())
MAX_CALLS = 9_700  # 한도까지 다 쓰지 않는다
stop, lock, calls = threading.Event(), threading.Lock(), 0


def fetch(job):
    global calls
    code, day = job
    path = CACHE / code / f"{day}.json"
    if path.exists():
        return True
    query = urllib.parse.urlencode({"serviceKey": KEY, "obsCode": code, "reqDate": day, "type": "json", "numOfRows": 20, "pageNo": 1})
    for attempt in range(4):
        with lock:
            if stop.is_set() or calls >= MAX_CALLS:
                stop.set()
                return False
            calls += 1
        try:
            with urllib.request.urlopen(URL + query, timeout=20) as r:
                root = json.loads(r.read())
            root = root.get("response", root)
            if root["header"]["resultCode"] != "00":
                raise ValueError(root["header"]["resultCode"])
            items = root["body"]["items"]["item"]
            items = items if isinstance(items, list) else [items]
            rows = [[i["predcDt"][:16], round(float(i["predcTdlvVl"])), int(i["extrSe"])] for i in items]
            if not rows or any(r[0][:10].replace("-", "") != day for r in rows):
                raise ValueError("날짜가 다름")
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(rows))
            return True
        except urllib.error.HTTPError as e:
            if e.code == 429 or "LIMITED" in e.read().decode(errors="replace"):
                stop.set()
                return False
        except Exception:
            pass
        time.sleep(1 + attempt * 2)
    return False


def main():
    first, last = (dt.datetime.strptime(a, "%Y%m%d").date() for a in sys.argv[1:3])
    days = [(first + dt.timedelta(n)).strftime("%Y%m%d") for n in range((last - first).days + 1)]
    codes = re.findall(r'code: "(DT_\d+)"', (ROOT / "Haeru/Models/Station.swift").read_text())
    jobs = [(c, d) for c in codes for d in days]
    done = 0
    with cf.ThreadPoolExecutor(8) as pool:
        for n, ok in enumerate(pool.map(fetch, jobs), 1):
            done += ok
            if n % 500 == 0:
                print(f"{n}/{len(jobs)} 받음 {done} 부른 횟수 {calls}", flush=True)
    print(f"끝: {done}/{len(jobs)} · 부른 횟수 {calls}", flush=True)
    if done < len(jobs):
        sys.exit("아직 다 못 받았습니다. 한도가 다시 차면 같은 명령으로 이어 받으세요.")
    # 기준항마다 [첫날 0시(KST)부터 지난 분, 조위 cm] 을 시간 순서로. 고조·저조는 앱이 앞뒤 값으로 가른다.
    start = dt.datetime.combine(first, dt.time())
    stations = {}
    for code in codes:
        rows = [r for d in days for r in json.loads((CACHE / code / f"{d}.json").read_text())]
        stations[code] = [[int((dt.datetime.strptime(t, "%Y-%m-%d %H:%M") - start).total_seconds() // 60), level] for t, level, _ in sorted(rows)]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({"first": str(first), "last": str(last), "stations": stations}, separators=(",", ":")))
    print(f"만듦: {OUT} ({OUT.stat().st_size // 1024} KB)")


main()
