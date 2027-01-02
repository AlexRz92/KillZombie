# KillZone

Juego 3D para Android hecho con Godot 4.3 (renderizador Mobile/Vulkan, con respaldo OpenGL).
Sobrevive a hordas de zombis, esqueletos, bestias y espectros vistos desde arriba, sube de nivel, elige poderes y vence jefes.

## Contenido
- **Un héroe con ascenso**: empieza como Aventurero y elige una rama. Cada rama tiene sus estadísticas, una habilidad de botón y **5 rangos**; cada rango suma un poder nuevo que se lanza solo.
- Para ganar la rama o subir de rango hace falta nivel de cuenta (8, 12, 16, 21, 26), puntos en las estadísticas clave, oro y vencer al guardián.

| Rama | I | II | III | IV | V |
|---|---|---|---|---|---|
| Mago | Hechicero I (un rayo) | Hechicero II (cadena y orbe) | Elementalista (nova ígnea) | Archimago (ventisca) | Archimago Supremo (tempestad) |
| Guerrero | Escudero (espada) | Soldado (onda cortante) | Caballero (escudo que rebota) | Paladín (luz sagrada) | Señor de la Guerra (espadas del cielo) |
| Bárbaro | Bruto (hacha giratoria) | Saqueador (grito de guerra) | Berserker (torbellino de hachas) | Caudillo (géiseres de lava) | Titán Primordial (ira del titán) |
| Dagas | Ratero (doble daga) | Acechador (abanico) | Asesino (bomba tóxica) | Sombra (clones) | Segador Nocturno (danza de la muerte) |
| Pistolero | Forajido (pistola, dos pistolas, escopeta o rifle según la rareza del arma) | Pistolero (ráfaga en abanico) | Granadero (granada) | Maestro Artillero (torreta) | Señor de la Pólvora (cañonazo y bombardeo) |
- **6 espacios de personaje**: cada uno con su rama definitiva, oro, inventario y dificultad.
- **Ropa visible**: casco, armadura, guantes y botas cambian el aspecto según rama y rareza.
- **Fusión**: 3 piezas iguales hacen una de la rareza siguiente; las legendarias repetidas dan hasta 5 estrellas (+6 % cada una).
- **Árbol de clases**: pantalla con el Aventurero arriba y las cinco ramas con sus cinco rangos; cada nodo muestra su poder, lo que pide y cómo cambian las estadísticas.
- **Venta múltiple**: filtro de la mochila por rareza, marcar varias piezas (o todas las del filtro) y venderlas de una vez con confirmación.
- **Armas por rama**: cada rama solo usa su arma (espada o lanza el Guerrero, hacha o martillo el Bárbaro, dagas el Pícaro, bastón el Mago, armas de fuego el Pistolero). Cada arma cambia de modelo con la rareza (4 formas por tipo). Al ascender, el arma equipada se cambia por una compatible con la misma rareza y nivel.
- **Afinidad**: cada rama saca un 25 % más de sus dos estadísticas propias (marcadas con ★).
- **Solo táctil**: joystick virtual arrastrando el dedo y botón de habilidad que funciona con un segundo dedo.
- **Cofres x1 o x5**: comprando 5 sube un poco la probabilidad de épico y legendario.
- **Enemigos**: zombis (4 aspectos), corredores, esqueletos, guerreros, magos y bombas, y cada oleada sortea una mezcla distinta entre: arañas y ranas (saltan), avispas, ratas, serpientes (escupen veneno), hongos (se parten en dos), esqueletos pistoleros, fantasmas (atraviesan obstáculos) y chamanes (curan a los demás).
- **Jefes** en orden distinto cada partida. Al bajar de la mitad de la vida se transforman y pasan a su **segunda fase** (`scripts/phase.gd`).
- **Ataques de jefe**: cada jefe combina varios (golpes, embestidas, saltos, anillos y espirales de proyectiles, lluvia, cruces, charcos, gancho, barrido, teletransporte, invocación). Nunca repite ninguno de sus dos últimos, todos avisan en el suelo antes de pegar y con menos de la mitad de la vida se enfurece y suma ataques nuevos.
- **8 poderes** y **7 pasivas**, equipo permanente con 4 rarezas, cofres, mejora y venta.
- Mundo infinito con bosques, cementerios, rocas y pasto; luces, sombras, brillo y partículas.

- **Mascotas** con tres formas (niveles 1, 10 y 20) y **trajes** que se ganan con logros.
- **Misiones** en cada mapa (rescate, defensa, caza), **reto del día y de la semana** con reglas especiales, ríos, puentes y una cámara secreta por partida.
- **Gráficos** automáticos, bajos, medios o altos (`scripts/gfx.gd`).
- **Pasar partida**: en Ajustes, copia toda la partida como texto para llevarla a otro teléfono.

## Arte
- Personajes, jefes, armas y escenario: paquetes **KayKit** de Kay Lousberg (www.kaylousberg.com), licencia CC0: Adventurers, Skeletons, Fantasy Weapons Bits, Prototype Bits (armas de fuego, repintadas) y Mystery Monthly series 4, 5 y 6 (Caballero Negro, Gólem de Hielo, Señor Vampiro, Autómata, Engendro y Orco; y como enemigos el lobo, el oso animatrónico, el ninja, el orco, la diablesa, la bruja y el paladín). Se tomaron de copias públicas en GitHub; para apoyar al autor: kaylousberg.itch.io.
- Monstruos: **Ultimate Monsters** y **Easy Animated Enemies** de Quaternius (quaternius.com), licencia CC0.
- Ruinas, barriles, cajas y castillo: **KayKit Dungeon Remastered** y **Halloween Bits** (Kay Lousberg, CC0). Las guadañas y báculos del Nigromante se generan con `tools/gen_reaper.py` sobre las paletas de KayKit.
- Mascotas nuevas: **Animated Dinosaurs** y **Animated Animals** (toro) de Quaternius (CC0), recoloreadas en `scripts/minis.gd`; Sepulcro y Escarcha son de KayKit.
- Zombis: texturas de KayKit recoloreadas con `tools/gen_zombie_tex.py`.
- Efectos, suelo, íconos, interfaz y sonidos: creados por código (`scripts/fx.gd`, `scripts/world.gd`, `tools/gen_items.py`, `tools/gen_sfx.py`).

## APK
Cada cambio subido a GitHub genera el APK en **Actions** → última ejecución → **Artifacts** → `KillZone-apk`.

## Google Play
Todo lo de la tienda está en `tienda/` (empieza por `tienda/LEEME.md`). El paquete `.aab` lo construye el flujo **Paquete para Google Play** con una versión más nueva de Godot, porque Google exige Android 16 y páginas de memoria de 16 KB.
