"""
Simulador sin interfaz de "Colonia: Mutacion" para comparar cepas.
Replica las formulas de Config.luau / Cliente.client.luau (sin separacion fina, sin
efectos visuales). El jugador es un bot que huye de los enemigos y recoge gemas.
Es una aproximacion: sirve para comparar cepas entre si, no para predecir tiempos absolutos.
"""
import math, random, sys, json
import numpy as np
from multiprocessing import Pool

DT = 0.05
RADIO = 190.0
DUR = 300.0
JUG = dict(vida=100, vel=24, iman=14, r=1.6)
EN = {
    "Fago": dict(hp=6, v=11, d=4, r=1.1, xp=1),
    "Capsula": dict(hp=22, v=8, d=8, r=1.7, xp=3),
    "Macrofago": dict(hp=90, v=5.5, d=16, r=3, xp=10),
    "Leucocito": dict(hp=900, v=8.5, d=27, r=6, xp=8, boss=True),
}
ARMAS = ["Esporas", "Cilios", "Toxina", "Mitosis"]
PASIVAS = ["Membrana", "Metabolismo", "Receptor", "Regeneracion", "Virulencia"]
EVO = {"Esporas": "Virulencia", "Cilios": "Membrana", "Toxina": "Regeneracion", "Mitosis": "Metabolismo"}
SIN = [("Cilios", "Toxina"), ("Esporas", "Cilios"), ("Esporas", "Mitosis"), ("Toxina", "Mitosis")]
MAXLV = 5


def xp_nec(n):
    k = n - 1
    return math.floor(6 + 6 * k + 0.3 * k * k)


def stats(niv, evo, params):
    L = lambda k: niv.get(k, 0)
    sin = {s: L(s[0]) >= 2 and L(s[1]) >= 2 for s in SIN}
    st = {}
    st["vidaMax"] = JUG["vida"] + 20 * L("Membrana")
    st["vel"] = params.get("vel", JUG["vel"]) * (1 + 0.08 * L("Metabolismo"))
    st["iman"] = JUG["iman"] * (1 + 0.3 * L("Receptor"))
    st["regen"] = 0.6 * L("Regeneracion")
    st["mult"] = 1 + 0.12 * L("Virulencia")
    e = L("Esporas")
    ev = lambda a: evo.get(a, False)
    p = params
    st["esp"] = dict(
        lv=e,
        cd=max(0.3, 1.1 - 0.14 * e) * (0.85 if sin[SIN[1]] else 1),
        n=(1 + (e - 1) // 2 if e > 0 else 0) + (2 if ev("Esporas") else 0),
        dano=(5 + 2 * e) * (1.15 if ev("Esporas") else 1),
        pierce=(2 if e >= 4 else 1) + (1 if sin[SIN[1]] else 0) + (1 if ev("Esporas") else 0),
    )
    c = L("Cilios")
    st["cil"] = dict(
        n=(c + 1 if c > 0 else 0) + (3 if ev("Cilios") else 0),
        radio=(params.get("cil_r", 6) + 0.6 * c) * (1.25 if ev("Cilios") else 1),
        dano=(params.get("cil_b", 4) + params.get("cil_k", 1.8) * c) * (1.3 if sin[SIN[0]] else 1) * (1.5 if ev("Cilios") else 1),
    )
    t = L("Toxina")
    st["tox"] = dict(
        lv=t,
        radio=(6 + 1.6 * t) * (1.2 if sin[SIN[0]] else 1) * (1.6 if ev("Toxina") else 1),
        dps=(p["tox_a"] + p["tox_b"] * t) * (1.25 if sin[SIN[3]] else 1) * (2.2 if ev("Toxina") else 1),
    )
    m = L("Mitosis")
    st["mit"] = dict(
        n=(m if m > 0 else 0) + (3 if ev("Mitosis") else 0),
        dano=(p["mit_a"] + p["mit_b"] * m) * (1.25 if sin[SIN[3]] else 1) * (2.0 if ev("Mitosis") else 1),
        cd=(p["mit_cd"] - p.get("mit_cdl", 0) * max(m - 1, 0)) * (0.72 if sin[SIN[2]] else 1),
        pierce=2 if (sin[SIN[2]] or ev("Mitosis")) else 1,
    )
    return st


DEFAULT = dict(tox_a=4, tox_b=3.6, mit_a=4, mit_b=2.5, mit_cd=1.3, mit_cdl=0.1)


def tipo(t):
    r = random.random()
    if t < 40:
        return "Fago"
    if t < 100:
        return "Fago" if r < 0.75 else "Capsula"
    if t < 180:
        return "Fago" if r < 0.55 else ("Capsula" if r < 0.9 else "Macrofago")
    return "Fago" if r < 0.4 else ("Capsula" if r < 0.75 else "Macrofago")


class Run:
    def __init__(self, cepa, seed, params, policy="random"):
        random.seed(seed)
        np.random.seed(seed)
        self.p = params
        self.policy = policy
        self.t = 0.0
        self.x = self.z = 0.0
        self.vida = JUG["vida"]
        self.niv = {cepa: 1}
        self.evo = {}
        self.tevo = None
        self.dmg = {}
        self.killer = None
        self.tboss = []
        self.ev = {"muerte": {}, "gema": {}, "disparo": {}, "impacto": {}}
        self.xp = 0.0
        self.nivel = 1
        self.kills = 0
        self.invul = 0.0
        # enemigos: arrays
        self.ex = np.zeros(0); self.ez = np.zeros(0); self.ehp = np.zeros(0)
        self.etype = []; self.ecd = np.zeros(0); self.ecc = np.zeros(0); self.ef = np.zeros(0); self.elento = np.zeros(0)
        self.gx = []; self.gz = []; self.gv = []; self.gvida = []; self.gat = []; self.gage = []
        self.proj = []
        self.acum = 0.0
        self.jefes = 0
        self.cdEsp = 0.0
        self.cdTox = 0.0
        self.rotCil = 0.0
        self.rotAli = 0.0
        self.ali_cd = []
        self.st = stats(self.niv, self.evo, params)
        self.vida = self.st["vidaMax"]
        for _ in range(6):
            self.spawn("Fago", 30, 42)

    def spawn(self, tp, dmin=55, dmax=70):
        for _ in range(10):
            a = random.random() * 2 * math.pi
            d = dmin + random.random() * (dmax - dmin)
            x = self.x + math.cos(a) * d
            z = self.z + math.sin(a) * d
            if x * x + z * z <= (RADIO - 3) ** 2:
                break
        else:
            return
        c = EN[tp]
        self.ex = np.append(self.ex, x); self.ez = np.append(self.ez, z)
        self.ehp = np.append(self.ehp, c["hp"] * (1 + self.t / 150))
        self.etype.append(tp); self.ecd = np.append(self.ecd, 0.0); self.ecc = np.append(self.ecc, 0.0); self.elento = np.append(self.elento, 0.0)
        self.ef = np.append(self.ef, random.random() * 6.28)

    def dano(self, idx, cant):
        self.ehp[idx] -= cant

    def reap(self):
        dead = np.where(self.ehp <= 0)[0]
        if len(dead) == 0:
            return
        for i in dead:
            tp = self.etype[i]
            c = EN[tp]
            self.kills += 1
            self.cuenta("muerte")
            if c.get("boss"):
                self.tboss.append(self.t - (120, 210)[min(len(self.tboss), 1)])
                for k in range(8):
                    a = k / 8 * 2 * math.pi
                    self.add_gem(self.ex[i] + math.cos(a) * 4, self.ez[i] + math.sin(a) * 4, c["xp"], False)
                self.add_gem(self.ex[i], self.ez[i], 0, True)
            else:
                self.add_gem(self.ex[i], self.ez[i], c["xp"], False)
                if random.random() < 0.02:
                    self.add_gem(self.ex[i], self.ez[i], 0, True)
        keep = self.ehp > 0
        self.ex = self.ex[keep]; self.ez = self.ez[keep]; self.ehp = self.ehp[keep]
        self.ecd = self.ecd[keep]; self.ecc = self.ecc[keep]; self.ef = self.ef[keep]; self.elento = self.elento[keep]
        self.etype = [t for t, k in zip(self.etype, keep) if k]

    def add_gem(self, x, z, v, vida):
        if not vida and len(self.gx) >= 350:
            self.xp += v
            return
        self.gx.append(x); self.gz.append(z); self.gv.append(v); self.gvida.append(vida)
        self.gat.append(False); self.gage.append(0.0)

    def nearest(self, ox, oz, excl, maxd=75):
        if len(self.ex) == 0:
            return -1
        d2 = (self.ex - ox) ** 2 + (self.ez - oz) ** 2
        for i in excl:
            d2[i] = 1e18
        i = int(np.argmin(d2))
        return i if d2[i] < maxd * maxd else -1

    def cuenta(self, tipo):
        s = int(self.t)
        self.ev[tipo][s] = self.ev[tipo].get(s, 0) + 1

    def shoot(self, ox, oz, n, dano, pierce):
        used = []
        tg = []
        for _ in range(n):
            i = self.nearest(ox, oz, used)
            if i < 0:
                break
            used.append(i); tg.append(i)
        if not tg:
            return False
        for k in range(n):
            i = tg[k] if k < len(tg) else tg[0]
            ang = math.atan2(self.ez[i] - oz, self.ex[i] - ox)
            if k >= len(tg):
                ang += 0.2 * (k - len(tg) + 1) * (1 if k % 2 == 0 else -1)
            self.proj.append([ox, oz, math.cos(ang), math.sin(ang), 1.25, dano, pierce, set()])
        self.cuenta("disparo")
        return True

    def level_up(self):
        opts = []
        for k in ARMAS + PASIVAS:
            if self.niv.get(k, 0) < MAXLV:
                opts.append(("n", k))
        evs = []
        for a, pas in EVO.items():
            if not self.evo.get(a) and self.niv.get(a, 0) >= MAXLV and self.niv.get(pas, 0) >= 1:
                evs.append(("e", a))
        if not opts and not evs:
            self.vida = self.st["vidaMax"]
            return
        random.shuffle(opts)
        if self.p.get("noevo"):
            evs = []
        pool = evs + opts
        pool = pool[:3]
        if self.policy == "random":
            ch = random.choice(pool) if not evs else evs[0]
        elif self.policy == "focus":
            # va a por una evolucion: sube su arma principal y la pasiva que pide
            armas_owned = [a for a in ARMAS if self.niv.get(a, 0) > 0]
            main = max(armas_owned, key=lambda a: self.niv[a])
            ch = None
            if evs:
                ch = evs[0]
            elif self.niv[main] < MAXLV and ("n", main) in pool:
                ch = ("n", main)
            elif self.niv.get(EVO[main], 0) < 1 and ("n", EVO[main]) in pool:
                ch = ("n", EVO[main])
            else:
                ch = pool[0]
        else:  # prioridad: evolucion > arma > pasiva util
            ch = pool[0] if evs else None
            if ch is None:
                armas = [o for o in pool if o[1] in ARMAS]
                ch = armas[0] if armas else pool[0]
        vm = self.st["vidaMax"]
        if ch[0] == "e":
            self.evo[ch[1]] = True
            if self.tevo is None:
                self.tevo = self.t
        else:
            self.niv[ch[1]] = self.niv.get(ch[1], 0) + 1
        self.st = stats(self.niv, self.evo, self.p)
        self.vida += self.st["vidaMax"] - vm

    def bot(self):
        # Recolector: va a por gemas (o hacia los enemigos si no hay) y se aparta de los que tiene encima.
        vx = vz = 0.0
        if len(self.ex):
            dx = self.x - self.ex; dz = self.z - self.ez
            d2 = dx * dx + dz * dz + 1
            m = d2 < self.p.get('fr', 12) ** 2
            if m.any():
                w = 1.0 / d2[m]
                vx += float((dx[m] * w).sum()) * self.p.get('flee', 25)
                vz += float((dz[m] * w).sum()) * self.p.get('flee', 25)
        obj = None
        if self.gx:
            gx = np.array(self.gx); gz = np.array(self.gz)
            d2 = (gx - self.x) ** 2 + (gz - self.z) ** 2
            i = int(np.argmin(d2))
            if d2[i] < 60 * 60:
                obj = (gx[i], gz[i], 1.0)
        if obj is None and len(self.ex):
            d2 = (self.ex - self.x) ** 2 + (self.ez - self.z) ** 2
            i = int(np.argmin(d2))
            obj = (self.ex[i], self.ez[i], 0.5)
        if obj:
            d = math.hypot(obj[0] - self.x, obj[1] - self.z) + 0.01
            vx += (obj[0] - self.x) / d * obj[2]
            vz += (obj[1] - self.z) / d * obj[2]
        r = math.hypot(self.x, self.z)
        if r > RADIO - 35:
            vx -= self.x / r * 1.5
            vz -= self.z / r * 1.5
        mag = math.hypot(vx, vz)
        if mag < 1e-6:
            return 0.0, 0.0
        return vx / mag, vz / mag
    def step(self):
        dt = DT
        st = self.st
        self.t += dt
        mx, mz = self.bot()
        self.x += mx * st["vel"] * dt
        self.z += mz * st["vel"] * dt
        r = math.hypot(self.x, self.z)
        if r > RADIO - 2:
            self.x = self.x / r * (RADIO - 2); self.z = self.z / r * (RADIO - 2)
        self.vida = min(st["vidaMax"], self.vida + st["regen"] * dt)
        if self.invul > 0:
            self.invul -= dt
        # spawn
        self.acum += (1.0 + self.t * 0.03) * dt
        while self.acum >= 1:
            self.acum -= 1
            if len(self.ex) < 260:
                self.spawn(tipo(self.t))
        if self.jefes < 2 and self.t >= (120, 210)[self.jefes]:
            self.jefes += 1
            self.spawn("Leucocito")
        # separacion
        n = len(self.ex)
        if n > 1:
            dx = self.ex[:, None] - self.ex[None, :]
            dz = self.ez[:, None] - self.ez[None, :]
            d2 = dx * dx + dz * dz
            rr = np.array([EN[t]["r"] for t in self.etype])
            mn = (rr[:, None] + rr[None, :]) * 0.85
            mask = (d2 < mn * mn) & (d2 > 1e-4)
            if mask.any():
                d = np.sqrt(np.where(mask, d2, 1.0))
                peso = rr[None, :] / (rr[:, None] + rr[None, :])
                emp = np.where(mask, (mn - d) * 6 * dt * peso, 0.0)
                self.ex += ((dx / d) * emp).sum(axis=1)
                self.ez += ((dz / d) * emp).sum(axis=1)
        # mover enemigos
        if len(self.ex):
            dx = self.x - self.ex; dz = self.z - self.ez
            d = np.sqrt(dx * dx + dz * dz)
            vel = np.array([EN[t]["v"] for t in self.etype]) * (1 + 0.15 * np.sin(self.t * 2 + self.ef))
            vel = vel * np.where(self.elento > 0, self.p.get("cil_slow", 0.5), 1.0)
            self.elento = np.maximum(0, self.elento - dt)
            paso = np.minimum(vel * dt, np.maximum(0, d - 0.1))
            dd = np.maximum(d, 1e-3)
            self.ex += dx / dd * paso
            self.ez += dz / dd * paso
            self.ecd = np.maximum(0, self.ecd - dt)
            self.ecc = np.maximum(0, self.ecc - dt)
            rr = np.array([EN[t]["r"] for t in self.etype])
            dm = np.array([EN[t]["d"] for t in self.etype])
            toca = (d < rr + JUG["r"]) & (self.ecd <= 0)
            if toca.any() and self.invul <= 0:
                i = int(np.argmax(toca))
                self.vida -= dm[i]
                k = (int(self.t // 60), self.etype[i])
                self.dmg[k] = self.dmg.get(k, 0) + float(dm[i])
                self.killer = self.etype[i]
                self.invul = 0.35
                self.ecd[i] = 0.8
        mult = st["mult"]
        # esporas
        if st["esp"]["lv"] > 0:
            self.cdEsp -= dt
            if self.cdEsp <= 0:
                ok = self.shoot(self.x, self.z, st["esp"]["n"], st["esp"]["dano"] * mult, st["esp"]["pierce"])
                self.cdEsp = st["esp"]["cd"] if ok else 0.1
        # proyectiles
        vivos = []
        for p in self.proj:
            p[0] += p[2] * 70 * dt; p[1] += p[3] * 70 * dt; p[4] -= dt
            if p[4] <= 0:
                continue
            if len(self.ex):
                rr = np.array([EN[t]["r"] for t in self.etype]) + 0.8
                d2 = (self.ex - p[0]) ** 2 + (self.ez - p[1]) ** 2
                hit = np.where(d2 < rr * rr)[0]
                dead = False
                for i in hit:
                    if i in p[7]:
                        continue
                    p[7].add(i)
                    self.ehp[i] -= p[5]
                    self.cuenta("impacto")
                    if not EN[self.etype[i]].get("boss"):
                        self.ex[i] += p[2] * 0.8; self.ez[i] += p[3] * 0.8
                    p[6] -= 1
                    if p[6] <= 0:
                        dead = True
                        break
                if dead:
                    continue
            vivos.append(p)
        self.proj = vivos
        # cilios
        c = st["cil"]
        if c["n"] > 0 and len(self.ex):
            self.rotCil += 2.6 * dt
            rr = np.array([EN[t]["r"] for t in self.etype]) + 1.1
            for k in range(c["n"]):
                a = self.rotCil + (k + 1) / c["n"] * 2 * math.pi
                cx = self.x + math.cos(a) * c["radio"]; cz = self.z + math.sin(a) * c["radio"]
                d2 = (self.ex - cx) ** 2 + (self.ez - cz) ** 2
                hit = np.where((d2 < rr * rr) & (self.ecc <= 0))[0]
                for i in hit:
                    self.ecc[i] = 0.3
                    self.ehp[i] -= c["dano"] * mult
                    self.cuenta("impacto")
                    if EN[self.etype[i]].get("boss"):
                        self.elento[i] = 0.4
                    if not EN[self.etype[i]].get("boss"):
                        px = self.ex[i] - self.x; pz = self.ez[i] - self.z
                        pd = max(0.1, math.hypot(px, pz))
                        self.ex[i] += px / pd * 1.5; self.ez[i] += pz / pd * 1.5
        # toxina
        tx = st["tox"]
        if tx["lv"] > 0:
            self.cdTox -= dt
            if self.cdTox <= 0:
                self.cdTox = 0.25
                if len(self.ex):
                    rr = np.array([EN[t]["r"] for t in self.etype]) + tx["radio"]
                    d2 = (self.ex - self.x) ** 2 + (self.ez - self.z) ** 2
                    self.ehp[d2 < rr * rr] -= tx["dps"] * 0.25 * mult
        # aliadas
        m = st["mit"]
        if m["n"] > 0:
            self.rotAli += 1.2 * dt
            while len(self.ali_cd) < m["n"]:
                self.ali_cd.append(random.random())
            for k in range(m["n"]):
                a = self.rotAli + (k + 1) / m["n"] * 2 * math.pi
                ax = self.x + math.cos(a) * 5.5; az = self.z + math.sin(a) * 5.5
                self.ali_cd[k] -= dt
                if self.ali_cd[k] <= 0:
                    ok = self.shoot(ax, az, 1, m["dano"] * mult, m["pierce"])
                    self.ali_cd[k] = m["cd"] if ok else 0.2
        self.reap()
        # gemas
        i = 0
        while i < len(self.gx):
            ddx = self.x - self.gx[i]; ddz = self.z - self.gz[i]
            d = math.hypot(ddx, ddz)
            if not self.gat[i] and d < st["iman"]:
                self.gat[i] = True
            if self.gat[i]:
                self.gage[i] += dt
                paso = (45 + 70 * self.gage[i]) * dt
                if paso >= d or d < 1.8:
                    if self.gvida[i]:
                        self.vida = min(st["vidaMax"], self.vida + st["vidaMax"] * 0.2)
                    else:
                        self.xp += self.gv[i]
                        self.cuenta("gema")
                    for lst in (self.gx, self.gz, self.gv, self.gvida, self.gat, self.gage):
                        lst.pop(i)
                    continue
                elif d > 1e-3:
                    self.gx[i] += ddx / d * paso; self.gz[i] += ddz / d * paso
            i += 1
        while self.xp >= xp_nec(self.nivel):
            self.xp -= xp_nec(self.nivel)
            self.nivel += 1
            self.level_up()

    def run(self):
        while True:
            self.step()
            if self.vida <= 0:
                return dict(t=self.t, win=False, kills=self.kills, nivel=self.nivel, niv=dict(self.niv), evo=dict(self.evo), tevo=self.tevo, dmg=self.dmg, killer=self.killer, tboss=list(self.tboss), ev=self.ev)
            if self.t >= DUR:
                return dict(t=DUR, win=True, kills=self.kills, nivel=self.nivel, niv=dict(self.niv), evo=dict(self.evo), tevo=self.tevo, dmg=self.dmg, killer=self.killer, tboss=list(self.tboss), ev=self.ev)


def work(args):
    cepa, seed, params, policy = args
    return cepa, Run(cepa, seed, params, policy).run()


def resumen(res):
    out = {}
    for cepa in ARMAS:
        rs = [r for c, r in res if c == cepa]
        if not rs:
            continue
        ts = sorted(r["t"] for r in rs)
        out[cepa] = dict(
            n=len(rs),
            win=sum(r["win"] for r in rs) / len(rs),
            tmed=ts[len(ts) // 2],
            tmean=sum(ts) / len(ts),
            kills=sum(r["kills"] for r in rs) / len(rs),
            nivel=sum(r["nivel"] for r in rs) / len(rs),
            tboss=(lambda v: sum(v) / len(v) if v else float("nan"))([x for r in rs for x in r["tboss"]]),
            dboss=sum(v for r in rs for (b, tp), v in r["dmg"].items() if tp == "Leucocito") / len(rs),
            conevo=sum(1 for r in rs if r["tevo"] is not None) / len(rs),
            tevo=(lambda v: sum(v) / len(v) if v else float("nan"))([r["tevo"] for r in rs if r["tevo"] is not None]),
        )
    return out


if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    policy = sys.argv[2] if len(sys.argv) > 2 else "random"
    params = dict(DEFAULT)
    if len(sys.argv) > 3:
        params.update(json.loads(sys.argv[3]))
    cepas = [params["solo"]] if "solo" in params else ARMAS
    jobs = [(c, 1000 + s, params, policy) for c in cepas for s in range(n)]
    with Pool() as p:
        res = p.map(work, jobs, chunksize=1)
    if params.get("eventos"):
        print("Eventos de sonido por segundo (solo segundos con actividad; p50 / p95 / maximo):")
        for tipo in ("muerte", "gema", "disparo", "impacto"):
            vals = sorted(v for _, r in res for v in r["ev"][tipo].values())
            if vals:
                print(f"  {tipo:8s} p50={vals[len(vals)//2]:3d}  p95={vals[int(len(vals)*0.95)]:3d}  max={vals[-1]:3d}")
    if params.get("dano"):
        tot = {}
        for _, r in res:
            for (b, tp), v in r["dmg"].items():
                tot[(b, tp)] = tot.get((b, tp), 0) + v
        total = sum(tot.values()) or 1
        print("Dano recibido por franja de 60 s y tipo (% del total, media por partida en puntos):")
        for b in range(5):
            fila = []
            for tp in EN:
                v = tot.get((b, tp), 0)
                fila.append(f"{tp}={v / len(res):6.1f}")
            print(f"  {b*60:3d}-{b*60+60:3d}s  " + "  ".join(fila))
        por_tipo = {tp: sum(v for (b, t2), v in tot.items() if t2 == tp) / total * 100 for tp in EN}
        print("  reparto total: " + "  ".join(f"{k}={v:4.1f}%" for k, v in por_tipo.items()))
        muertes = [r for _, r in res if not r["win"]]
        if muertes:
            kc = {}
            for r in muertes:
                kc[r["killer"]] = kc.get(r["killer"], 0) + 1
            print(f"  derrotas={len(muertes)} de {len(res)}; golpe final: " + "  ".join(f"{k}={v}" for k, v in sorted(kc.items(), key=lambda x: -x[1])))
            ts = sorted(r["t"] for r in muertes)
            print(f"  segundo de la muerte: min={ts[0]:.0f} p25={ts[len(ts)//4]:.0f} mediana={ts[len(ts)//2]:.0f} p75={ts[3*len(ts)//4]:.0f}")
    for c, r in resumen(res).items():
        print(f"{c:9s} n={r['n']} victorias={r['win']*100:5.1f}%  t_med={r['tmed']:6.1f}  t_medio={r['tmean']:6.1f}  kills={r['kills']:6.0f}  nivel={r['nivel']:5.1f}  t_jefe={r['tboss']:5.1f}s  dano_jefe={r['dboss']:5.1f}  con_evo={r['conevo']*100:4.0f}%  t_evo={r['tevo']:6.1f}")
