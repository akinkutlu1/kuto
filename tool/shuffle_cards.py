"""Bir seviyenin kartlarını sabit bir karışık sıraya göre yeniden numaralar.

Kullanım:  python tool/shuffle_cards.py B

Her seviye bir kez çalıştırılır (A, B ve C uygulandı, sürüm 2). Tekrar
çalıştırmayın: dosyalar zaten yeni sırada; ikinci çalıştırma sırayı yeniden
karıştırır ve lib/card_order_<seviye>.dart ile uyumsuz hale getirir.

Değişenler (L = seviye harfi):
  assets/cards/L_cards.txt, content/L_cards.txt  (kartlar yeni numara sırasında)
  assets/L/L.txt          (numara. kelime; listede olmayan numaralar yine yok)
  assets/L/left/L{n}.png, assets/L/right/LL{n}.png
  lib/card_order_l.dart   (eski → yeni numara tablosu)
Sonra lib/card_order.dart içindeki part ve _newOfOld listesine eklenmeli.
"""
import os
import random
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEEDS = {"A": 20261212, "B": 20261213, "C": 20261214}


def p(*parts):
    return os.path.join(ROOT, *parts)


def make_perm(n, seed):
    rng = random.Random(seed)
    old = list(range(1, n + 1))
    while True:
        rng.shuffle(old)
        # hiçbir kart eski numarasında kalmasın, eski komşular yan yana düşmesin
        if any(o == i + 1 for i, o in enumerate(old)):
            continue
        if any(abs(old[i] - old[i + 1]) == 1 for i in range(n - 1)):
            continue
        return {o: i + 1 for i, o in enumerate(old)}  # eski → yeni


def read(path):
    with open(path, "rb") as f:
        return f.read().decode("utf-8")


def write(path, text):
    with open(path, "wb") as f:
        f.write(text.encode("utf-8"))


def main(level):
    lo = level.lower()
    table_path = p("lib", f"card_order_{lo}.dart")
    if os.path.exists(table_path):
        sys.exit(f"{level} zaten uygulanmış ({table_path} var).")

    # ── Kart dosyası ──
    src = read(p("assets", "cards", f"{level}_cards.txt"))
    nl = "\r\n" if "\r\n" in src else "\n"
    lines = src.split(nl)
    head_re = re.compile(r"^#(\d+) (.*)$")
    first = next(i for i, l in enumerate(lines) if head_re.match(l))
    header = lines[:first]
    blocks, cur = {}, None
    for l in lines[first:]:
        m = head_re.match(l)
        if m:
            cur = int(m.group(1))
            blocks[cur] = [m.group(2)]
        else:
            blocks[cur].append(l)
    n = len(blocks)
    assert sorted(blocks) == list(range(1, n + 1)), "kart numaraları 1..n değil"

    # ── Kelime listesi (eksik numaralar olabilir) ──
    wl = read(p("assets", level, f"{level}.txt"))
    wnl = "\r\n" if "\r\n" in wl else "\n"
    words = {}
    for l in wl.split(wnl):
        l = l.strip()
        if not l:
            continue
        k, w = l.split(".", 1)
        words[int(k)] = w.strip()
    assert set(words) <= set(blocks), "listede kartı olmayan numara var"

    new_of = make_perm(n, SEEDS[level])
    old_of = {v: k for k, v in new_of.items()}

    out = list(header)
    for new in range(1, n + 1):
        b = blocks[old_of[new]]
        body = b[1:]
        while body and body[-1].strip() == "":
            body.pop()
        out.append(f"#{new} {b[0]}")
        out.extend(body)
        out.append("")
    text = nl.join(out)
    write(p("assets", "cards", f"{level}_cards.txt"), text)
    write(p("content", f"{level}_cards.txt"), text)

    write(
        p("assets", level, f"{level}.txt"),
        wnl.join(
            f"{k}. {words[old_of[k]]}" for k in range(1, n + 1) if old_of[k] in words
        )
        + wnl,
    )

    # ── Resimler: önce geçici ada, sonra yeni ada ──
    for sub, pre in (("left", level), ("right", level * 2)):
        d = p("assets", level, sub)
        for o in range(1, n + 1):
            os.rename(os.path.join(d, f"{pre}{o}.png"), os.path.join(d, f"tmp_{pre}{o}.png"))
        for o in range(1, n + 1):
            os.rename(
                os.path.join(d, f"tmp_{pre}{o}.png"),
                os.path.join(d, f"{pre}{new_of[o]}.png"),
            )

    # ── Dart eşleme tablosu ──
    table = ", ".join(str(new_of[o]) for o in range(1, n + 1))
    write(
        table_path,
        f"// tool/shuffle_cards.py {level} tarafından üretildi; elle değiştirmeyin.\n"
        "part of 'card_order.dart';\n\n"
        f"/// {level} seviyesi: eski (alfabetik) numara - 1 → yeni numara.\n"
        f"const List<int> _{lo}NewOfOld = [{table}];\n",
    )
    print(f"{level}: {n} kart yeniden numaralandı, listede {len(words)} kelime")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in SEEDS:
        sys.exit("kullanım: python tool/shuffle_cards.py <A|B|C>")
    main(sys.argv[1])
