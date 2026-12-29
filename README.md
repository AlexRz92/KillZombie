# Kill Zombie

Juego 3D para Android hecho con Godot 4.3 (renderizador Mobile/Vulkan, con respaldo OpenGL).
Sobrevive a hordas de zombis y esqueletos vistos desde arriba, sube de nivel, elige poderes y vence jefes.

## Contenido
- **Un héroe con ascenso**: empieza como Aventurero y elige una rama: Guerrero (espada y escudo), Bárbaro (hacha giratoria), Dagas, Mago (orbes mágicos) o Arquero (flechas que atraviesan). Cada rama tiene sus estadísticas, una habilidad única (botón en la partida) y sube hasta rango 5. Para ganar una rama hace falta nivel 8, puntos en sus estadísticas clave, oro y vencer a su guardián.
- **Cofres x1 o x5**: comprando 5 sube un poco la probabilidad de épico y legendario.
- **Enemigos**: zombis (4 aspectos), corredores, esqueletos, guerreros esqueleto, magos esqueleto y zombis bomba.
- **Jefes** a los 2, 4 y 6 minutos: Rey Zombi (golpe de onda), Nigromante (invoca esqueletos y dispara), Gólem de Huesos (embestida).
- **8 poderes** y **7 pasivas**, equipo permanente con 4 rarezas, cofres, mejora y venta.
- Mundo infinito con bosques, cementerios, rocas y pasto; luces, sombras, brillo y partículas.

## Arte
- Personajes, armas y escenario: paquetes **KayKit** de Kay Lousberg (www.kaylousberg.com), licencia CC0.
- Zombis: texturas de KayKit recoloreadas con `tools/gen_zombie_tex.py`.
- Efectos, suelo, íconos, interfaz y sonidos: creados por código (`scripts/fx.gd`, `scripts/world.gd`, `tools/gen_items.py`, `tools/gen_sfx.py`).

## APK
Cada cambio subido a GitHub genera el APK en **Actions** → última ejecución → **Artifacts** → `KillZombie-apk`.
