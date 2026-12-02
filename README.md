# Feliratfordító

Saját iPhone-app: a PS5 képét Remote Play-en fogadja, felismeri a játék feliratait, és magyarra fordítja őket.

- A Remote Play kapcsolat a nyílt forrású chiaki könyvtárra épül (csak a `lib/` rész, saját hídkóddal: `native/rpbridge.c`).
- A PSN-bejelentkezés a Sony oldalán történik; az app csak a fiókazonosítót és a párosítás kulcsait tárolja a telefonon.

Állapot: 1–3. lépés (párosítás, kapcsolat, kép). Következik: feliratfelismerés, fordítás, felolvasás.
