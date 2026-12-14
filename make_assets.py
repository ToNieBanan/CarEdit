"""Generuje proceduralne tekstury i ikonę CarEdit (PIL). Uruchom raz lokalnie."""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ASSETS = Path(__file__).parent / "assets"
ASSETS.mkdir(exist_ok=True)
random.seed(7)


def font(size):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "C:/Windows/Fonts/arialbd.ttf"):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def noise(img, amount=14):
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b = px[x, y][:3]
            n = random.randint(-amount, amount)
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)),
                        max(0, min(255, b + n)))
    return img


def asphalt():
    img = Image.new("RGB", (512, 512), (52, 54, 58))
    noise(img, 10)
    d = ImageDraw.Draw(img)
    d.rectangle([248, 0, 264, 512], fill=(240, 240, 235))  # linia środkowa
    for y in range(0, 512, 128):
        d.rectangle([248, y, 264, y + 64], fill=(52, 54, 58))
    d.rectangle([10, 0, 18, 512], fill=(230, 230, 225))
    d.rectangle([494, 0, 502, 512], fill=(230, 230, 225))
    img.save(ASSETS / "asphalt.png")


def concrete(name="concrete.png", base=(150, 150, 148)):
    img = Image.new("RGB", (512, 512), base)
    noise(img, 8)
    d = ImageDraw.Draw(img)
    for i in range(0, 513, 128):
        d.line([i, 0, i, 512], fill=(110, 110, 108), width=3)
        d.line([0, i, 512, i], fill=(110, 110, 108), width=3)
    img.save(ASSETS / name)


def grass():
    img = Image.new("RGB", (512, 512), (74, 128, 62))
    noise(img, 18)
    img.save(ASSETS / "grass.png")


def snow():
    img = Image.new("RGB", (512, 512), (232, 238, 245))
    noise(img, 6)
    img.save(ASSETS / "snow.png")


def mud():
    img = Image.new("RGB", (512, 512), (92, 68, 44))
    noise(img, 16)
    d = ImageDraw.Draw(img)
    for _ in range(26):  # kałuże błota
        x, y = random.randint(0, 440), random.randint(0, 440)
        r = random.randint(24, 70)
        d.ellipse([x, y, x + r * 2, y + r], fill=(70, 52, 36))
        d.ellipse([x + 8, y + 5, x + r, y + r // 2], fill=(112, 92, 66))
    img.save(ASSETS / "mud.png")


def facade(name, wall, lit_ratio=0.35):
    img = Image.new("RGB", (512, 512), wall)
    noise(img, 6)
    d = ImageDraw.Draw(img)
    for row in range(6):
        for col in range(5):
            x, y = 28 + col * 96, 26 + row * 82
            lit = random.random() < lit_ratio
            fill = (255, 214, 130) if lit else (38, 54, 74)
            d.rectangle([x, y, x + 64, y + 52], fill=fill, outline=(20, 24, 30), width=4)
            d.line([x + 32, y, x + 32, y + 52], fill=(20, 24, 30), width=3)
    img.save(ASSETS / name)


def garage_wall():
    img = Image.new("RGB", (512, 512), (176, 172, 164))
    noise(img, 7)
    d = ImageDraw.Draw(img)
    for y in range(0, 512, 64):  # cegły/pustaki
        d.line([0, y, 512, y], fill=(140, 136, 128), width=3)
        offset = 64 if (y // 64) % 2 else 0
        for x in range(offset, 512, 128):
            d.line([x, y, x, y + 64], fill=(140, 136, 128), width=3)
    img.save(ASSETS / "garage_wall.png")


def sign(name, text, bg, fg=(255, 255, 255)):
    img = Image.new("RGB", (1024, 256), bg)
    d = ImageDraw.Draw(img)
    d.rectangle([8, 8, 1016, 248], outline=fg, width=8)
    f = font(110)
    box = d.textbbox((0, 0), text, font=f)
    d.text(((1024 - box[2]) / 2, (256 - box[3]) / 2 - 8), text, font=f, fill=fg)
    img.save(ASSETS / name)


def poster_loan():
    """Plakat pożyczki na ścianie banku."""
    img = Image.new("RGB", (512, 768), (18, 70, 52))
    d = ImageDraw.Draw(img)
    d.rectangle([14, 14, 498, 754], outline=(255, 215, 90), width=10)
    for text, y, size, fill in (
            ("POŻYCZKA", 70, 84, (255, 215, 90)),
            ("1000 - 5000 zł", 210, 62, (255, 255, 255)),
            ("rata co dzień", 340, 52, (220, 245, 230)),
            ("termin 7 dni", 430, 52, (220, 245, 230)),
            ("oprocentowanie", 540, 46, (220, 245, 230)),
            ("tylko 10%", 610, 64, (255, 215, 90))):
        f = font(size)
        box = d.textbbox((0, 0), text, font=f)
        d.text(((512 - box[2]) / 2, y), text, font=f, fill=fill)
    img.save(ASSETS / "poster_loan.png")


def dial(name, title, labels, unit, red_from=None):
    """Tarcza zegara kokpitu elektryka (prędkościomierz / moc baterii)."""
    import math
    img = Image.new("RGB", (512, 512), (16, 18, 24))
    d = ImageDraw.Draw(img)
    d.ellipse([18, 18, 494, 494], fill=(28, 32, 42), outline=(150, 160, 175), width=8)
    d.ellipse([52, 52, 460, 460], fill=(12, 14, 20), outline=(70, 80, 96), width=4)
    n = len(labels) - 1
    for i in range(n * 5 + 1):                    # kreski co 1/5 podziałki
        frac = i / (n * 5)
        ang = math.radians(225 - frac * 270)      # 0 na dole-lewo, max dole-prawo
        major = i % 5 == 0
        r1, r2 = (176 if major else 192), 212
        col = (255, 70, 60) if red_from is not None and frac >= red_from \
            else (240, 244, 250)
        d.line([256 + r1 * math.cos(ang), 256 - r1 * math.sin(ang),
                256 + r2 * math.cos(ang), 256 - r2 * math.sin(ang)],
               fill=col, width=7 if major else 3)
    f = font(52)
    for i, label in enumerate(labels):
        frac = i / n
        ang = math.radians(225 - frac * 270)
        x, y = 256 + 138 * math.cos(ang), 256 - 138 * math.sin(ang)
        box = d.textbbox((0, 0), label, font=f)
        d.text((x - box[2] / 2, y - box[3] / 2), label, font=f,
               fill=(255, 90, 80) if red_from is not None and frac >= red_from
               else (245, 248, 252))
    f = font(44)
    box = d.textbbox((0, 0), title, font=f)
    d.text(((512 - box[2]) / 2, 322), title, font=f, fill=(120, 220, 160))
    f = font(40)
    box = d.textbbox((0, 0), unit, font=f)
    d.text(((512 - box[2]) / 2, 378), unit, font=f, fill=(170, 185, 205))
    img.save(ASSETS / name)


def screen_map():
    """Ekran środkowy elektryka: mapa miasta, trasa i bateria."""
    img = Image.new("RGB", (640, 420), (18, 34, 48))
    d = ImageDraw.Draw(img)
    for x in range(0, 641, 80):
        d.line([x, 0, x, 420], fill=(34, 58, 78), width=3)
    for y in range(0, 421, 70):
        d.line([0, y, 640, y], fill=(34, 58, 78), width=3)
    d.rectangle([0, 188, 640, 238], fill=(52, 58, 66))          # główna droga
    d.rectangle([430, 0, 472, 420], fill=(52, 58, 66))
    for x in range(10, 640, 64):
        d.rectangle([x, 208, x + 34, 216], fill=(245, 245, 240))
    d.line([(60, 360), (220, 213), (451, 213), (560, 90)],
           fill=(60, 220, 140), width=12)                       # trasa
    d.polygon([(300, 250), (336, 196), (372, 250), (336, 232)],
              fill=(255, 215, 90), outline=(20, 24, 30))        # strzałka auta
    d.ellipse([536, 62, 586, 112], fill=(255, 80, 70), outline=(255, 255, 255), width=5)
    f = font(44)
    d.text((24, 18), "MAPA", font=f, fill=(255, 255, 255))
    d.rectangle([24, 344, 250, 398], outline=(90, 220, 150), width=5)
    d.rectangle([32, 352, 196, 390], fill=(70, 210, 120))       # pasek baterii
    d.text((262, 344), "BATERIA", font=font(38), fill=(160, 240, 190))
    img.save(ASSETS / "screen_map.png")


def mirror():
    img = Image.new("RGB", (512, 256), (150, 195, 225))
    d = ImageDraw.Draw(img)
    for i in range(256):
        shade = int(120 + i * 0.45)
        d.line([0, i, 512, i], fill=(shade - 30, shade + 25, min(255, shade + 70)))
    d.polygon([(0, 256), (190, 130), (330, 130), (512, 256)], fill=(70, 78, 88))
    d.line([(256, 130), (256, 256)], fill=(245, 245, 240), width=8)
    d.rectangle([196, 92, 316, 150], fill=(40, 90, 170))        # auto z tyłu
    img.save(ASSETS / "mirror.png")


def gear_gate():
    img = Image.new("RGB", (256, 640), (24, 26, 32))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([88, 30, 168, 610], 40, outline=(120, 130, 145), width=8)
    f = font(92)
    for i, letter in enumerate("PRND"):
        y = 52 + i * 148
        d.ellipse([92, y, 164, y + 72], outline=(90, 100, 115), width=5)
        box = d.textbbox((0, 0), letter, font=f)
        d.text((128 - box[2] / 2, y - 8), letter, font=f,
               fill=(255, 90, 80) if letter == "R" else (245, 248, 252))
    img.save(ASSETS / "gear_gate.png")


def icon():
    img = Image.new("RGB", (512, 512), (18, 24, 38))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([16, 16, 496, 496], 70, fill=(24, 34, 56), outline=(255, 193, 7), width=10)
    # auto z boku
    d.rounded_rectangle([66, 268, 446, 348], 36, fill=(200, 30, 40))
    d.polygon([(140, 272), (196, 196), (330, 196), (392, 272)], fill=(200, 30, 40))
    d.polygon([(205, 258), (232, 212), (318, 212), (358, 258)], fill=(30, 48, 70))
    d.rectangle([66, 300, 446, 316], fill=(255, 214, 90))
    for cx in (140, 372):
        d.ellipse([cx - 46, 316, cx + 46, 408], fill=(18, 18, 20), outline=(200, 200, 205), width=8)
        d.ellipse([cx - 18, 344, cx + 18, 380], fill=(170, 175, 185))
    # klucz
    d.line([356, 96, 440, 180], fill=(255, 193, 7), width=26)
    d.ellipse([322, 62, 398, 138], outline=(255, 193, 7), width=24)
    f = font(64)
    d.text((150, 420), "CarEdit", font=f, fill=(255, 255, 255))
    img.save(ASSETS / "icon.png")
    img.save(Path(__file__).parent / "icon.ico",
             sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])


def sounds():
    """Proste dźwięki: pukanie do drzwi / uderzenie młotka i piknięcie karty."""
    import math, struct, wave
    rate = 22050
    def write_wav(name, samples):
        with wave.open(str(ASSETS / name), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
            w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 30000))
                                   for s in samples))
    knock = []
    for start in (0.0, 0.28, 0.56):          # puk, puk, puk
        for i in range(int(rate * 0.16)):
            tt = i / rate
            knock.append(math.sin(2 * math.pi * 140 * tt) * math.exp(-tt * 45)
                         + 0.5 * math.sin(2 * math.pi * 320 * tt) * math.exp(-tt * 70))
        knock.extend([0.0] * int(rate * 0.12))
    write_wav("knock.wav", knock)
    beep = [0.55 * math.sin(2 * math.pi * 1560 * i / rate)
            for i in range(int(rate * 0.14))]
    beep.extend([0.0] * int(rate * 0.06))
    beep.extend(0.55 * math.sin(2 * math.pi * 2090 * i / rate)
                for i in range(int(rate * 0.18)))
    write_wav("beep.wav", beep)


if __name__ == "__main__":
    asphalt(); concrete(); grass(); snow(); mud(); garage_wall()
    facade("facade1.png", (150, 128, 110))
    facade("facade2.png", (112, 122, 140))
    facade("facade3.png", (168, 156, 140))
    sign("sign_shop.png", "SKLEP AUTO-CZĘŚCI", (16, 92, 52))
    sign("sign_garage.png", "GARAŻ CarEdit", (24, 34, 56), (255, 193, 7))
    sign("sign_police.png", "POLICJA", (18, 52, 140))
    sign("sign_bank.png", "BANK", (18, 70, 52), (255, 215, 90))
    for i, name in enumerate(("Pan Marek", "Pani Zosia", "Pan Tomek", "Pani Ania")):
        sign(f"name_{i}.png", name, (90, 70, 50))
    sign("sign_wash.png", "MYJNIA", (10, 110, 170))
    sign("sign_bank.png", "BANK", (18, 70, 52), (255, 215, 90))
    sign("sign_okienko.png", "OKIENKO 1", (18, 70, 52), (255, 215, 90))
    sign("sign_fuel.png", "STACJA BENZYNOWA", (170, 40, 30))
    sign("sign_charger.png", "ŁADOWARKA EV", (16, 90, 60), (160, 255, 200))
    sign("sign_kasa.png", "KASA", (16, 92, 52), (255, 240, 160))
    for i, dept in enumerate(["SILNIKI", "KOŁA I OPONY", "HAMULCE", "WNĘTRZE",
                              "NARZĘDZIA", "LAKIERY", "ELEKTRYKA", "KAROSERIE"]):
        sign(f"sign_dept_{i}.png", dept, (24, 62, 110), (255, 230, 140))
    poster_loan()
    dial("dial_speed.png", "PRĘDKOŚĆ",
         ["0", "50", "100", "150", "200"], "km/h", red_from=0.82)
    dial("dial_rpm.png", "OBROTY",
         ["0", "1", "2", "3", "4", "5", "6"], "x1000 obr/min", red_from=0.78)
    dial("dial_power.png", "MOC / REKUPERACJA",
         ["-50", "0", "50", "100", "150"], "kW")
    dial("dial_battery.png", "BATERIA",
         ["0", "25", "50", "75", "100"], "%")
    dial("dial_fuel.png", "PALIWO",
         ["0", "1/4", "1/2", "3/4", "1"], "benzyna")
    screen_map(); mirror(); gear_gate()
    icon(); sounds()
    print("assets:", sorted(p.name for p in ASSETS.iterdir()))
