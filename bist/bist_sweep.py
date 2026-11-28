#!/usr/bin/env python3
"""bist_sweep.py -- run the on-chip self-test bitstreams on a Tang Nano 9K and collect the results.

usage: python3 bist_sweep.py --port /dev/ttyUSB1 [--bitdir out] [--glob 'dual_cc_*'] [--runs 2]
needs: openFPGALoader in PATH, pyserial (pip install pyserial)

Every bitstream is loaded into SRAM (nothing is written to flash), then the script waits for
`--runs` report lines of the form
  TB d=2 m=0 f=0186A0 r=0000 v=4546B3DB e=00000000 i=FFFFFFFF s=1 n=9 ##
and appends one CSV row per run to results/bist_silicon.csv. Board temperature is not
controlled: note the room temperature in the CSV comment line.
"""
import argparse, csv, glob, os, re, subprocess, sys, time

LINE = re.compile(r'TB d=(\w) m=(\w) f=([0-9A-F]{6}) r=([0-9A-F]{4}) v=([0-9A-F]{8}) '
                  r'e=([0-9A-F]{8}) i=([0-9A-F]{8}) s=([01])')
P3N, R9 = 19683, 9841
VECTORS = 3 ** 19

def decode_index(i):
    """first-fail index {C[31:30], A[29:15], B[14:0]} -> (a, b, c0)"""
    if i == 0xFFFFFFFF:
        return None
    return ((i >> 15) & 0x7FFF) - R9, (i & 0x7FFF) - R9, ((i >> 30) & 3) - 1

def carry_run(a, b, c0, n=9):
    """longest run of non-zero carries in the balanced-ternary ripple a + b + c0 (diagnostic)"""
    def digits(v):
        d = []
        for _ in range(n):
            r = ((v % 3) + 3) % 3
            r = -1 if r == 2 else r
            d.append(r); v = (v - r) // 3
        return d
    da, db, c, best, cur = digits(a), digits(b), c0, 0, 0
    for i in range(n):
        x = da[i] + db[i] + c
        s = ((x + 1) % 3) - 1
        c = (x - s) // 3
        cur = cur + 1 if c != 0 else 0
        best = max(best, cur)
    return best

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', default='/dev/ttyUSB1')
    ap.add_argument('--bitdir', default='out')
    ap.add_argument('--glob', default='*.fs')
    ap.add_argument('--runs', type=int, default=2)
    ap.add_argument('--csv', default='../results/bist_silicon.csv')
    ap.add_argument('--room-temp', default='', help='e.g. 22C')
    a = ap.parse_args()
    import serial
    files = sorted(glob.glob(os.path.join(a.bitdir, a.glob)))
    if not files:
        sys.exit('no bitstreams found')
    new = not os.path.exists(a.csv)
    out = open(a.csv, 'a', newline='')
    w = csv.writer(out)
    if new:
        w.writerow(['file', 'dut', 'mode', 'f_khz', 'run', 'vectors', 'errors', 'pass',
                    'first_a', 'first_b', 'first_c0', 'first_carry_run', 'room_temp', 'unix_time'])
    for fs in files:
        name = os.path.basename(fs)
        print(f'== {name}: loading', flush=True)
        r = subprocess.run(['openFPGALoader', '-b', 'tangnano9k', fs], capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stdout[-400:], r.stderr[-400:]); continue
        m = re.search(r'_f(\d+)', name)
        f_mhz = float(m.group(1)) if m else 27.0
        timeout = (a.runs + 1) * (VECTORS / (f_mhz * 1e6) + 10)
        got, t0 = 0, time.time()
        with serial.Serial(a.port, 115200, timeout=1) as ser:
            ser.reset_input_buffer()
            while got < a.runs and time.time() - t0 < timeout:
                raw = ser.readline().decode('ascii', 'replace').strip()
                mm = LINE.search(raw)
                if not mm:
                    continue
                d, mode, fk, run, vec, err, idx, ok = mm.groups()
                ff = decode_index(int(idx, 16))
                cr = carry_run(*ff) if ff else ''
                w.writerow([name, d, mode, int(fk, 16), int(run, 16), int(vec, 16), int(err, 16), ok,
                            *(ff if ff else ('', '', '')), cr, a.room_temp, int(time.time())])
                out.flush(); got += 1
                print(f'   run {int(run,16)}: vectors={int(vec,16)} errors={int(err,16)} pass={ok} first={ff} carry_run={cr}', flush=True)
        if got < a.runs:
            print(f'   timeout after {got} report(s)')
    out.close()

if __name__ == '__main__':
    main()
