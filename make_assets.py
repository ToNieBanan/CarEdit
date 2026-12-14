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
    icon(); sounds()
    print("assets:", sorted(p.name for p in ASSETS.iterdir()))
