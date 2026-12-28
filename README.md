# Kill Zombie

Juego para Android hecho con Godot 4.3: sobrevive a hordas de zombis vistos desde arriba, sube de nivel,
elige poderes y vence jefes. Estilo caricatura.

## Contenido
- **Héroe** con 4 trajes según la rareza de la armadura, arma visible en la mano (espada, martillo o lanza).
- **Zombis**: normal, corredor, bruto, escupidor (ataca a distancia) y bomba (explota).
- **Jefes** a los 2, 4 y 6 minutos (luego se repiten más fuertes): Rey Zombi (golpe de onda), Nigromante (invoca y dispara), Abominación (embestida).
- **8 armas/poderes** (nivel 1 a 5): golpe del arma, kunais, espadas de fuego, rayo, nova de hielo, meteoros, bumerán y aura sagrada.
- **7 pasivas**: corazón, botas, imán, furia, escudo, reloj y trébol.
- **Equipo permanente**: 6 espacios (arma, casco, armadura, guantes, botas, anillo), 4 rarezas, mejora con oro, cofres, vender.
- Gana a los 10 minutos.

## Controles
Arrastra el dedo en cualquier parte de la pantalla para moverte (joystick). Atacas solo.

## APK
Cada cambio subido a GitHub genera el APK en la pestaña **Actions** → la última ejecución → **Artifacts** → `KillZombie-apk`.
La misma ejecución genera `capturas` con imágenes del juego.

## Arte y sonido
Todo el arte y los sonidos se generan con los scripts de `tools/` (Python + Pillow):
`python3 tools/gen_chars.py && python3 tools/gen_items.py && python3 tools/gen_sfx.py`
