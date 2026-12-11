#!/usr/bin/env python3
"""
nodemcu_bridge.py - brug tussen de ESP32 (USB-serieel) en Scilab (TCP).

Scilab kan zelf geen seriële poort openen, maar wel een TCP-verbinding (via
Java). Deze brug opent de COM-poort van het board en zet alles door naar een
TCP-poort op deze pc (standaard 127.0.0.1:47270):

    ESP32 <--USB-serieel--> nodemcu_bridge.py <--TCP--> Scilab (nodemcu_live)

Richting Scilab worden de scope-regels van het board (">p1_1:tijd_ms:waarde")
per tijdstip samengevoegd tot:
    H p1_1 p1_2 p2_1          namen van de signalen (bij verandering en elke seconde)
    D 1.234 0.5 0.2 -1.0      tijd [s] en de waarden in dezelfde volgorde
Alle andere regels van het board (#param, #end, #error, > ...) gaan
ongewijzigd door. Regels van Scilab (set/get/list/s/p/q) gaan naar het board.

Gebruik (met de Python van PlatformIO, daar zit pyserial al in):
    Linux/macOS:  ~/.platformio/penv/bin/python nodemcu_bridge.py
    Windows:      %USERPROFILE%\\.platformio\\penv\\Scripts\\python.exe nodemcu_bridge.py

Opties:
    --port /dev/ttyUSB0 | COM5   seriële poort (standaard: automatisch zoeken)
    --baud 115200                baudrate
    --tcp 47270                  TCP-poort voor Scilab
    --demo                       geen board nodig: een nagebootst board met
                                 testsignalen en de parameters A en f

Sluit de seriële monitor van PlatformIO en Teleplot: de COM-poort kan maar
door één programma tegelijk geopend zijn. Stoppen met Ctrl+C.

Revision: V0.1
Modified: 11-12-2026
"""

import argparse
import math
import queue
import socket
import sys
import threading
import time

TCP_HOST = "127.0.0.1"

# bekende USB-serieel-chips op ESP32-boards (vendor id)
KNOWN_VIDS = {0x10C4: "CP210x", 0x1A86: "CH340", 0x0403: "FTDI", 0x303A: "Espressif"}


# ---------------------------------------------------------------------------
# verbinding met het board (echt of nagebootst)

class SerialBoard:
    def __init__(self, port, baud):
        import serial  # pyserial
        self.ser = serial.Serial(port, baud, timeout=0.1)

    def readline(self):
        raw = self.ser.readline()
        return raw.decode("utf-8", errors="replace").rstrip("\r\n") if raw else None

    def write(self, line):
        self.ser.write((line + "\n").encode())

    def close(self):
        self.ser.close()


class DemoBoard:
    """Bootst het protocol van de firmware na, voor testen zonder hardware."""

    def __init__(self):
        self.params = {"A": [5.0, 0.0, 10.0], "f": [1.0, 0.1, 20.0]}
        self.out = queue.Queue()
        self.streaming = True
        self.t0 = time.time()
        self.k = 0
        self.out.put("> NodeMCU HIL runtime (demo, geen board)")
        threading.Thread(target=self._run, daemon=True).start()

    def _run(self):
        T, decim = 0.001, 10
        phase = 0.0
        while True:
            time.sleep(T * decim)
            self.k += decim
            A, f = self.params["A"][0], self.params["f"][0]
            phase = (phase + f * T * decim) % 1.0
            if not self.streaming:
                continue
            tms = int(self.k * T * 1000)
            s = A * math.sin(2 * math.pi * phase)
            sq = A if phase < 0.5 else -A
            tri = (-A + 4 * A * phase) if phase < 0.5 else (3 * A - 4 * A * phase)
            for name, v in (("p1_1", s), ("p1_2", sq), ("p2_1", tri)):
                self.out.put(">%s:%d:%.4f" % (name, tms, v))

    def readline(self):
        try:
            return self.out.get(timeout=0.1)
        except queue.Empty:
            return None

    def _param(self, name):
        v = self.params[name]
        return "#param %s %.6g %.6g %.6g" % (name, v[0], v[1], v[2])

    def write(self, line):
        parts = line.split()
        if not parts:
            return
        cmd = parts[0]
        if cmd == "list":
            for n in self.params:
                self.out.put(self._param(n))
            self.out.put("#end")
        elif cmd in ("get", "set") and len(parts) >= 2:
            n = parts[1]
            if n not in self.params:
                self.out.put("#error onbekende parameter %s" % n)
                return
            if cmd == "set" and len(parts) >= 3:
                v = self.params[n]
                v[0] = min(max(float(parts[2]), v[1]), v[2])
            self.out.put(self._param(n))
        elif cmd == "p":
            self.streaming = not self.streaming
        elif cmd == "s":
            self.out.put("> HIL: demo, stappen %d" % self.k)
        elif cmd == "q":
            self.out.put("> model gestopt (demo)")
            self.streaming = False
        else:
            self.out.put("#error onbekend commando %s" % cmd)

    def close(self):
        pass


def find_port():
    from serial.tools import list_ports
    ports = list(list_ports.comports())
    cand = [p for p in ports if p.vid in KNOWN_VIDS]
    if len(cand) == 1:
        return cand[0].device
    names = ", ".join("%s (%s)" % (p.device, p.description) for p in ports) or "geen"
    if not cand:
        sys.exit("Geen ESP32 gevonden. Beschikbare poorten: %s. Geef --port op." % names)
    sys.exit("Meerdere mogelijke poorten: %s. Geef --port op." % names)


# ---------------------------------------------------------------------------
# samenvoegen van scope-regels per tijdstip

class Aggregator:
    def __init__(self, send):
        self.send = send
        self.header = []
        self.t = None
        self.vals = {}
        self.order = []
        self.last_header = 0.0

    def flush(self):
        if self.t is None:
            return
        # kopregel bij een wijziging, en elke seconde opnieuw zodat een
        # programma dat later begint te lezen de namen ook krijgt
        if self.order != self.header or time.time() - self.last_header > 1.0:
            self.header = list(self.order)
            self.last_header = time.time()
            self.send("H " + " ".join(self.header))
        self.send("D %.6f %s" % (self.t / 1000.0, " ".join("%.6g" % self.vals[n] for n in self.header)))
        self.t, self.vals, self.order = None, {}, []

    def stream_line(self, line):
        # >naam:tijd_ms:waarde  (of >naam:waarde)
        try:
            name, rest = line[1:].split(":", 1)
            if ":" in rest:
                t, v = rest.split(":", 1)
                t = float(t)
            else:
                t, v = (self.t if self.t is not None else 0.0), rest
            v = float(v)
        except ValueError:
            self.flush()
            self.send(line)
            return
        if self.t is not None and (t != self.t or name in self.vals):
            self.flush()
        self.t = t
        if name not in self.vals:
            self.order.append(name)
        self.vals[name] = v

    def other_line(self, line):
        self.flush()
        self.send(line)


# ---------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description="Brug ESP32 (serieel) <-> Scilab (TCP)")
    ap.add_argument("--port", help="seriële poort, bijv. /dev/ttyUSB0 of COM5")
    ap.add_argument("--baud", type=int, default=115200)
    ap.add_argument("--tcp", type=int, default=47270)
    ap.add_argument("--demo", action="store_true", help="nagebootst board, geen hardware")
    args = ap.parse_args()

    if args.demo:
        board = DemoBoard()
        print("Demo-modus: nagebootst board met parameters A en f.")
    else:
        port = args.port or find_port()
        board = SerialBoard(port, args.baud)
        print("Board op %s, %d baud." % (port, args.baud))

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((TCP_HOST, args.tcp))
    srv.listen(1)
    srv.settimeout(0.2)
    print("Wacht op Scilab op %s:%d (Ctrl+C om te stoppen) ..." % (TCP_HOST, args.tcp))

    client = {"sock": None}
    lock = threading.Lock()

    def send(line):
        with lock:
            c = client["sock"]
            if c is None:
                return
            try:
                c.sendall((line + "\n").encode())
            except OSError:
                client["sock"] = None
                print("Scilab losgekoppeld.")

    agg = Aggregator(send)

    def board_reader():
        while True:
            line = board.readline()
            if line is None:
                agg.flush()
                continue
            if line.startswith(">p") and ":" in line:
                agg.stream_line(line)
            else:
                if line:
                    print("board:", line)
                agg.other_line(line)

    def client_reader(sock):
        buf = b""
        while True:
            try:
                data = sock.recv(1024)
            except OSError:
                break
            if not data:
                break
            buf += data
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                line = line.decode(errors="replace").strip()
                if line:
                    print("scilab:", line)
                    board.write(line)
        with lock:
            if client["sock"] is sock:
                client["sock"] = None
        print("Scilab losgekoppeld.")

    threading.Thread(target=board_reader, daemon=True).start()
    try:
        while True:
            try:
                sock, addr = srv.accept()
            except socket.timeout:
                continue
            sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            with lock:
                if client["sock"] is not None:
                    client["sock"].close()
                client["sock"] = sock
            agg.header = []      # nieuwe client krijgt opnieuw een H-regel
            print("Scilab verbonden.")
            threading.Thread(target=client_reader, args=(sock,), daemon=True).start()
    except KeyboardInterrupt:
        print("\nGestopt.")
    finally:
        board.close()
        srv.close()


if __name__ == "__main__":
    main()
